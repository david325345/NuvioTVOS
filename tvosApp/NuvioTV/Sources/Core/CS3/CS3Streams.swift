import Foundation

/// Streams from a CloudStream extension, one group like a plugin's:
///
/// - for its own titles (`cs3:` ids, from its catalogs): `load`, the episode, `loadLinks`;
/// - for any other title, as Nuvio on Android does (`ExternalExtensionRunner`): a TmdbProvider
///   (StreamPlay and its kind) loads the title from its TMDB id; any other extension is searched
///   by the title's name (in the extension's language, the original one and TMDB's alternative
///   titles), the best match by name, year and type is loaded, then its episode, then
///   `loadLinks`.
enum CS3Streams {
    /// Android's per-extension cap for links; what came before it is kept.
    static let linksTimeoutMs = 60_000
    static let minTitleSimilarity = 0.5
    static let maxAlternativeTitles = 8

    static func fetchGroup(
        target: PluginStreamDiscovery.Target,
        type: String,
        videoID: String
    ) async -> AddonStreamGroup {
        let scraper = target.scraper
        func group(_ streams: [NuvioStream], error: String?) -> AddonStreamGroup {
            AddonStreamGroup(addonId: target.groupID, displayName: target.displayName, streams: streams, isLoading: false, error: error)
        }
        do {
            let result: Links
            if videoID.hasPrefix("cs3:") {
                result = try await ownTitle(scraper, videoID: videoID)
            } else {
                result = try await anyTitle(scraper, type: type, videoID: videoID)
            }
            let streams = await DebridStreamPresentation.present(streams: self.streams(result, scraper: scraper))
            CS3Log.shared.add("\(scraper.name): \(streams.count) stream(s) for \(videoID)", scraperID: scraper.id)
            return group(streams, error: nil)
        } catch is CancellationError {
            return group([], error: nil)
        } catch let miss as Miss {
            CS3Log.shared.add("\(scraper.name): \(miss.message) (\(videoID))", scraperID: scraper.id)
            return group([], error: nil)
        } catch {
            CS3Log.shared.add("\(scraper.name): streams failed: \(error.localizedDescription)", scraperID: scraper.id, level: .error)
            return group([], error: error.localizedDescription)
        }
    }

    /// Nothing to show, without it being an error (no match, no such episode).
    struct Miss: Error {
        let message: String
    }

    struct Links {
        var links: [[String: Any]] = []
        var subtitles: [[String: Any]] = []
        /// Labels for links of several dubs of one episode.
        var labels: [String?] = []
    }

    // MARK: - Its own titles

    static func ownTitle(_ scraper: PluginScraperRecord, videoID: String) async throws -> Links {
        guard let parsed = CS3IDs.parse(videoID) else { throw Miss(message: "not one of its titles") }
        let details = try await CS3Addon.load(scraper, url: parsed.url)
        let data: [(data: String, label: String?)]
        if let season = parsed.season, let episode = parsed.episode {
            let list = CS3Addon.episodeList(details)
            let matches = list.enumerated().filter { index, entry in
                let number = CS3Addon.episodeNumbers(entry, index: index)
                return number.season == season && number.episode == episode
            }
            data = matches.prefix(3).compactMap { match -> (data: String, label: String?)? in
                guard let value = match.element["data"] as? String else { return nil }
                return (data: value, label: match.element["dub"] as? String)
            }
            guard !data.isEmpty else { throw Miss(message: "no episode S\(season)E\(episode)") }
        } else if let dataURL = details["dataUrl"] as? String {
            data = [(data: dataURL, label: nil)]
        } else if let episode = CS3Addon.episodeList(details).first?["data"] as? String {
            // A title Nuvio took for a film turned out to have episodes: its first.
            data = [(data: episode, label: nil)]
        } else {
            throw Miss(message: "nothing to play in \(parsed.url)")
        }
        return try await loadLinks(scraper, data: data)
    }

    // MARK: - Any title

    static func anyTitle(_ scraper: PluginScraperRecord, type: String, videoID: String) async throws -> Links {
        let request = PluginStreamDiscovery.request(type: type, videoID: videoID, resolvedTMDBID: nil)
        var tmdbID = request.tmdbID
        let isMovie = request.mediaType == "movie"
        if tmdbID == nil, let imdb = request.imdbID {
            tmdbID = await TmdbDetailsService.pluginTmdbId(forImdb: imdb, mediaType: isMovie ? "movie" : "tv").map(String.init)
        }
        let (season, episode) = seasonEpisode(videoID: videoID, request: request)
        if !isMovie, episode == nil { throw Miss(message: "no episode in \(videoID)") }

        let plugin = try await CS3Plugins.shared.ensureLoaded(scraper)
        guard let provider = plugin.main else { throw Miss(message: "no provider") }

        // StreamPlay and its kind: straight from the TMDB id, as CloudStream does.
        if provider.tmdb, let tmdbID, let numeric = Int(tmdbID) {
            let json = "{\"id\":\(numeric),\"type\":\"\(isMovie ? "movie" : "tv")\"}"
            let fallback = "https://www.themoviedb.org/\(isMovie ? "movie" : "tv")/\(numeric)"
            for url in [json, fallback] {
                guard let details = try? await CS3Addon.load(scraper, url: url) else { continue }
                if let data = linkData(details, isMovie: isMovie, season: season, episode: episode) {
                    return try await loadLinks(scraper, data: data)
                }
            }
            throw Miss(message: "the TMDB title \(numeric) gave nothing to play")
        }

        let cacheKey = "\(scraper.id)|\(tmdbID ?? request.imdbID ?? videoID)|\(isMovie)"
        let url: String
        if let known = await CS3MatchCache.shared.get(cacheKey) {
            url = known
        } else {
            guard let titles = await CS3Titles.lookup(
                tmdbID: tmdbID,
                imdbID: request.imdbID,
                isMovie: isMovie,
                language: provider.lang
            ) else {
                throw Miss(message: "the title's name is unknown (no TMDB or Cinemeta answer)")
            }
            guard let match = try await findTitle(scraper, titles: titles, isMovie: isMovie) else {
                throw Miss(message: "no match for “\(titles.names.first ?? "")” (\(titles.year.map(String.init) ?? "?"))")
            }
            CS3Log.shared.add("\(scraper.name): “\(titles.names.first ?? "")” → “\(match.name)” \(match.url)", scraperID: scraper.id)
            url = match.url
            await CS3MatchCache.shared.set(cacheKey, url)
        }
        let details = try await CS3Addon.load(scraper, url: url)
        guard let data = linkData(details, isMovie: isMovie, season: season, episode: episode) else {
            throw Miss(message: isMovie ? "nothing to play" : "no episode S\(season ?? 0)E\(episode ?? 0)")
        }
        return try await loadLinks(scraper, data: data)
    }

    /// Season and episode as Android hands them to extensions: an anime tracker's id
    /// (`kitsu:…:68`, `mal:…`, `anilist:…`, `anidb:…`) holds an absolute episode, with no season.
    static func seasonEpisode(videoID: String, request: PluginStreamDiscovery.Request) -> (Int?, Int?) {
        let parts = videoID.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 3, ["kitsu", "mal", "anilist", "anidb"].contains(parts[0].lowercased()),
           !parts[1].isEmpty, Int64(parts[1]) != nil, let absolute = Int(parts[2]) {
            return (nil, absolute)
        }
        if request.mediaType == "movie" { return (nil, nil) }
        if let season = request.season, let episode = request.episode { return (season, episode) }
        let numbers = StreamsRepository.seasonEpisode(fromVideoId: videoID)
        return (numbers.season, numbers.episode)
    }

    /// What `loadLinks` takes for the film, or for the episode (Android's matching: an exact
    /// season and episode, or for an absolute number the episode without a season first).
    static func linkData(_ details: [String: Any], isMovie: Bool, season: Int?, episode: Int?) -> [(data: String, label: String?)]? {
        if isMovie || details["episodes"] == nil {
            if let data = details["dataUrl"] as? String { return [(data: data, label: nil)] }
            if isMovie { return nil }
        }
        guard let episode else { return nil }
        let list = CS3Addon.episodeList(details)
        let entries = list.map { entry -> (Int?, Int?) in
            ((entry["season"] as? NSNumber)?.intValue, (entry["episode"] as? NSNumber)?.intValue)
        }
        var matches: [Int] = []
        if let season {
            matches = entries.indices.filter { entries[$0].0 == season && entries[$0].1 == episode }
        } else {
            matches = entries.indices.filter { entries[$0].1 == episode && entries[$0].0 == nil }
            if matches.isEmpty { matches = entries.indices.filter { entries[$0].1 == episode } }
        }
        let data = matches.prefix(3).compactMap { index -> (data: String, label: String?)? in
            guard let value = list[index]["data"] as? String else { return nil }
            return (data: value, label: list[index]["dub"] as? String)
        }
        return data.isEmpty ? nil : data
    }

    static func loadLinks(_ scraper: PluginScraperRecord, data: [(data: String, label: String?)]) async throws -> Links {
        var result = Links()
        var failure: Error?
        let labelled = data.count > 1
        for item in data {
            do {
                let answer = try await CS3Plugins.shared.call(
                    scraper,
                    "loadLinks",
                    ["data": item.data, "timeoutMs": linksTimeoutMs],
                    timeout: Double(linksTimeoutMs) / 1000 + 90
                )
                let links = (answer["links"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
                result.links += links
                result.labels += Array(repeating: labelled ? item.label : nil, count: links.count)
                result.subtitles += (answer["subtitles"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
            } catch {
                failure = error
            }
        }
        if result.links.isEmpty, let failure { throw failure }
        return result
    }

    // MARK: - Search and match

    struct Match {
        let name: String
        let url: String
    }

    /// Searches by the title's names (the first, its simpler form, then the others at once)
    /// and picks the best result, as Android does.
    static func findTitle(_ scraper: PluginScraperRecord, titles: CS3Titles, isMovie: Bool) async throws -> Match? {
        guard let primary = titles.names.first else { return nil }
        var outcome = await trySearch(scraper, primary)
        if outcome.items.isEmpty, !outcome.stop, primary.range(of: "[:\\-–—]", options: .regularExpression) != nil {
            let simplified = primary
                .replacingOccurrences(of: "[:\\-–—]", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            outcome = await trySearch(scraper, simplified)
        }
        if outcome.items.isEmpty, !outcome.stop {
            let others = Array(titles.names.dropFirst())
            if !others.isEmpty {
                let results = await withTaskGroup(of: (Int, SearchOutcome).self, returning: [(Int, SearchOutcome)].self) { group in
                    for (index, name) in others.enumerated() {
                        group.addTask { (index, await CS3Streams.trySearch(scraper, name)) }
                    }
                    var collected: [(Int, SearchOutcome)] = []
                    for await item in group { collected.append(item) }
                    return collected.sorted { $0.0 < $1.0 }
                }
                if let found = results.first(where: { !$0.1.items.isEmpty }) { outcome = found.1 }
            }
        }
        if outcome.items.isEmpty {
            if let error = outcome.error, outcome.stop { throw CS3Error(error) }
            return nil
        }
        return bestMatch(outcome.items, titles: titles.names, year: titles.year, isMovie: isMovie)
    }

    struct SearchOutcome: Sendable {
        var items: [CS3SearchItem] = []
        /// The site is unreachable or the extension has no search: other names won't help.
        var stop = false
        var error: String?
    }

    static func trySearch(_ scraper: PluginScraperRecord, _ query: String) async -> SearchOutcome {
        do {
            let items = try await CS3Addon.search(scraper, query: query)
            return SearchOutcome(items: items.compactMap(CS3SearchItem.init))
        } catch {
            let text = error.localizedDescription
            let stop = text.contains("UnknownHost") || text.contains("NotImplementedError") || text.contains("not implemented")
            return SearchOutcome(items: [], stop: stop, error: text)
        }
    }

    static let movieTypes: Set<String> = ["movie", "animemovie", "documentary"]
    static let tvTypes: Set<String> = ["tvseries", "anime", "ova", "cartoon", "asiandrama"]
    /// Anime, dorama and donghua sites list everything as these: a near-exact name is needed.
    static let catchAllTvTypes: Set<String> = ["anime", "ova", "asiandrama"]

    static func bestMatch(_ items: [CS3SearchItem], titles: [String], year: Int?, isMovie: Bool) -> Match? {
        var best: (match: Match, score: Double)?
        for item in items {
            let similarity = titles.map { similarity(item.name, $0) }.max() ?? 0
            let exact = similarity >= 0.95
            let type = item.type?.lowercased()
            if let type, !exact {
                let fits = isMovie ? movieTypes.contains(type) : tvTypes.contains(type)
                if !fits { continue }
            }
            if !isMovie, let type, catchAllTvTypes.contains(type), similarity < 0.9 { continue }
            if let year, let itemYear = item.year, abs(year - itemYear) > 1 { continue }
            var score = similarity
            if let year, item.year == year { score += 0.15 }
            if let type, isMovie ? movieTypes.contains(type) : tvTypes.contains(type) { score += 0.05 }
            guard score >= minTitleSimilarity else { continue }
            if best == nil || score > best!.score {
                best = (Match(name: item.name, url: item.url), score)
            }
        }
        return best?.match
    }

    static func similarity(_ first: String, _ second: String) -> Double {
        let a = first.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let b = second.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if a == b { return 1 }
        if a.isEmpty || b.isEmpty { return 0 }
        let left = normalized(a)
        let right = normalized(b)
        if left == right { return 0.95 }
        if left.isEmpty || right.isEmpty { return 0 }
        if left.contains(right) || right.contains(left) {
            let shorter = Double(min(left.count, right.count))
            let longer = Double(max(left.count, right.count))
            if shorter / longer >= 0.8 { return 0.85 }
        }
        let distance = levenshtein(Array(left), Array(right))
        return 1 - Double(distance) / Double(max(left.count, right.count))
    }

    /// What sites add to names: a year, season or part markers, dub and language tags.
    static func normalized(_ lowered: String) -> String {
        var text = lowered
        let patterns = [
            "\\(\\d{4}\\)",
            "\\b\\d{4}\\b",
            "\\b(temporada|season)\\s*\\d+\\b",
            "\\b[st]\\d{1,2}\\b",
            "\\b(part|parte)\\s*\\d+\\b",
            "\\b(latino|castellano|subtitulado|sub\\s*espa(ñ|n)ol|espa(ñ|n)ol|dual|vose|vostfr|subbed|dubbed)\\b",
            "[:\\-–—]"
        ]
        for pattern in patterns {
            text = text.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        return text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = Array(repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    // MARK: - Streams

    /// The extension's links as streams (through the plugins' stream decoder): name, source,
    /// quality, the headers (Referer included) the player sends, the subtitles. Only http(s)
    /// links, and none with DRM, as on Android.
    static func streams(_ result: Links, scraper: PluginScraperRecord) -> [NuvioStream] {
        var objects: [[String: Any]] = []
        for (index, link) in result.links.enumerated() {
            guard let url = (link["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  url.hasPrefix("http://") || url.hasPrefix("https://"),
                  link["drm"] == nil else { continue }
            var object: [String: Any] = ["url": url]
            let name = (link["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let source = (link["source"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            var label = name ?? source ?? scraper.name
            if index < result.labels.count, let dub = result.labels[index], !dub.isEmpty {
                label += " [\(dub)]"
            }
            object["name"] = label
            if let source, source != name { object["title"] = source }
            if let quality = qualityLabel((link["quality"] as? NSNumber)?.intValue) { object["quality"] = quality }
            var headers: [String: Any] = (link["headers"] as? [String: Any]) ?? [:]
            if let referer = link["referer"] as? String, !referer.isEmpty, headers["Referer"] == nil {
                headers["Referer"] = referer
            }
            if !headers.isEmpty { object["headers"] = headers }
            let subtitles: [[String: Any]] = result.subtitles.compactMap { subtitle in
                guard let url = subtitle["url"] as? String, !url.isEmpty else { return nil }
                return ["url": url, "lang": (subtitle["lang"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Unknown"]
            }
            if !subtitles.isEmpty { object["subtitles"] = subtitles }
            objects.append(object)
        }
        return PluginStreamDiscovery.streams(from: objects, providerName: scraper.name, scraperID: scraper.id, logo: scraper.logo)
    }

    /// CloudStream's quality number as text (`Qualities.getStringByInt`): 2160 is 4K, its
    /// "unknown" (400) and "auto" (0) say nothing.
    static func qualityLabel(_ value: Int?) -> String? {
        guard let value, value > 0, value != 400 else { return nil }
        if value == 2160 { return "4K" }
        if value == 1440 { return "1440p" }
        return "\(value)p"
    }
}

/// A search or main-page item.
struct CS3SearchItem: Sendable {
    let name: String
    let url: String
    let type: String?
    let year: Int?

    init?(_ object: [String: Any]) {
        guard let name = object["name"] as? String, let url = object["url"] as? String, !url.isEmpty else { return nil }
        self.name = name
        self.url = url
        type = object["type"] as? String
        year = (object["year"] as? NSNumber)?.intValue
    }
}

/// Which page an extension's search found for a title, for a day: the next episode doesn't
/// search again.
actor CS3MatchCache {
    static let shared = CS3MatchCache()
    private var entries: [String: (expires: Date, url: String)] = [:]

    func get(_ key: String) -> String? {
        guard let entry = entries[key], entry.expires > Date() else { return nil }
        return entry.url
    }

    func set(_ key: String, _ url: String) {
        if entries.count > 500 { entries = entries.filter { $0.value.expires > Date() } }
        entries[key] = (Date().addingTimeInterval(24 * 3600), url)
    }
}

/// A title's names to search for and its year: TMDB's (in the extension's language, English,
/// the original, the alternative Latin-script titles), or Cinemeta's name without a TMDB key.
struct CS3Titles: Sendable {
    var names: [String]
    var year: Int?

    static func lookup(tmdbID: String?, imdbID: String?, isMovie: Bool, language: String?) async -> CS3Titles? {
        if let tmdbID, let key = TmdbDetailsService.currentApiKey, !key.isEmpty,
           let titles = await tmdb(id: tmdbID, isMovie: isMovie, language: language, key: key) {
            return titles
        }
        if let imdbID { return await cinemeta(imdbID: imdbID, isMovie: isMovie) }
        return nil
    }

    private static func tmdb(id: String, isMovie: Bool, language: String?, key: String) async -> CS3Titles? {
        let media = isMovie ? "movie" : "tv"
        var components = URLComponents(string: "https://api.themoviedb.org/3/\(media)/\(id)")
        components?.queryItems = [
            URLQueryItem(name: "api_key", value: key),
            URLQueryItem(name: "language", value: "en-US"),
            URLQueryItem(name: "append_to_response", value: "alternative_titles,translations")
        ]
        guard let url = components?.url, let json = await fetchJSON(url) else { return nil }
        let english = (json[isMovie ? "title" : "name"] as? String) ?? ""
        let original = (json[isMovie ? "original_title" : "original_name"] as? String) ?? ""
        let date = (json[isMovie ? "release_date" : "first_air_date"] as? String) ?? ""
        var localized: String?
        let code = language?.lowercased().split(separator: "-").first.map(String.init)
        if let code, code != "en",
           let translations = (json["translations"] as? [String: Any])?["translations"] as? [Any] {
            for raw in translations {
                guard let entry = raw as? [String: Any], (entry["iso_639_1"] as? String)?.lowercased() == code,
                      let data = entry["data"] as? [String: Any],
                      let title = (data[isMovie ? "title" : "name"] as? String), !title.isEmpty else { continue }
                localized = title
                break
            }
        }
        let alternativeRoot = json["alternative_titles"] as? [String: Any]
        let alternatives = ((alternativeRoot?["titles"] ?? alternativeRoot?["results"]) as? [Any] ?? [])
            .compactMap { ($0 as? [String: Any])?["title"] as? String }
            .filter(isLatinScript)
        var names: [String] = []
        func add(_ name: String?) {
            guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty,
                  !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return }
            names.append(name)
        }
        add(localized)
        add(english)
        add(original)
        for alternative in alternatives.prefix(CS3Streams.maxAlternativeTitles) { add(alternative) }
        guard !names.isEmpty else { return nil }
        return CS3Titles(names: names, year: Int(date.prefix(4)))
    }

    private static func cinemeta(imdbID: String, isMovie: Bool) async -> CS3Titles? {
        guard let url = URL(string: "https://v3-cinemeta.strem.io/meta/\(isMovie ? "movie" : "series")/\(imdbID).json"),
              let json = await fetchJSON(url),
              let meta = json["meta"] as? [String: Any],
              let name = meta["name"] as? String, !name.isEmpty else { return nil }
        let yearText = (meta["year"] as? String) ?? (meta["releaseInfo"] as? String) ?? ""
        return CS3Titles(names: [name], year: Int(yearText.prefix(4)))
    }

    private static func fetchJSON(_ url: URL) async -> [String: Any]? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    /// Mostly Latin letters: other scripts waste searches on the sites most extensions read.
    static func isLatinScript(_ text: String) -> Bool {
        let letters = text.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        guard !letters.isEmpty else { return true }
        let latin = letters.filter { $0.value < 0x0250 || (0x1E00...0x1EFF).contains($0.value) }
        return Double(latin.count) / Double(letters.count) >= 0.7
    }
}
