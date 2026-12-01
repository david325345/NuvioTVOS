import SwiftUI

/// Starts the engine in the embedded JVM, checks the browser it gets on tvOS (WebKit), and runs
/// CloudStream extensions through it (Tests.json): download → loadPlugin → search → load →
/// loadLinks, one line per extension on the screen. Every step also goes to stdout (prefixed
/// "CS3TEST"), so the simulator run in CI can read it, and to a page a computer on the same
/// network can open (LogServer: the address is on the screen).
@main
struct CS3BridgeTestApp: App {
    @StateObject private var run = TestRun()

    var body: some Scene {
        WindowGroup {
            LogView(run: run)
                .task { await run.start() }
        }
    }
}

struct LogView: View {
    @ObservedObject var run: TestRun

    /// The screen's lines: one fewer while a conversion's bar shows.
    private var conversionLines: Int { run.conversion == nil ? 46 : 44 }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text("CS3 Bridge Test")
                    .font(.system(size: 32, weight: .bold))
                Text(run.address)
                    .font(.system(size: 18, design: .monospaced))
                    .foregroundColor(.cyan)
                    .lineLimit(1)
                Spacer()
                Text(run.status)
                    .font(.system(size: 18, design: .monospaced))
                    .foregroundColor(.yellow)
                    .lineLimit(1)
            }
            .padding(.bottom, 6)
            if let conversion = run.conversion {
                HStack(spacing: 16) {
                    Text("Converting \(conversion.name)")
                        .font(.system(size: 18, weight: .semibold))
                    ProgressView(value: Double(conversion.done), total: Double(max(conversion.total, 1)))
                        .tint(.cyan)
                        .frame(width: 600)
                    Text("\(conversion.done) / \(conversion.total) classes · \(conversion.elapsed)")
                        .font(.system(size: 18, design: .monospaced))
                }
                .foregroundColor(.cyan)
                .padding(.bottom, 6)
            }
            ForEach(Array(run.screen.suffix(conversionLines).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 15, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundColor(line.hasPrefix("✗") ? Color(red: 1, green: 0.55, blue: 0.5) : .white)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 60)
        .padding(.vertical, 36)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black)
        .foregroundColor(.white)
    }
}

struct EngineError: Error, CustomStringConvertible {
    let description: String
}

/// True for the first caller only.
final class Once {
    private var done = false
    func claim() -> Bool {
        if done { return false }
        done = true
        return true
    }
}

/// A DEX conversion under way, as the engine reports it (convertProgress).
struct Conversion {
    let name: String
    let done: Int
    let total: Int
    let seconds: Double

    var elapsed: String { String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
}

/// One extension to run (Tests.json).
struct PluginTest: Decodable {
    let name: String
    let url: String
    let query: String
    let group: String
    let language: String?
    let flags: [String]?
}

/// What one extension's run came to.
struct PluginResult {
    let test: PluginTest
    var ok = false
    var stage = "download"
    var problem: String?
    var category: String?
    var results = 0
    var links = 0
    var subtitles = 0
    var seconds = 0.0
    var memoryMB = 0
    var web: [String] = []
    /// The DEX conversion's time, and whether the engine had it already.
    var convertSeconds: Double?
    var cached = false
    var file: URL?
    /// Which search result gave the links: the first, or the second when the first gave none.
    var usedResult = 1
}

@MainActor
final class TestRun: ObservableObject {
    /// What the screen shows: the checks, then one line per extension.
    @Published var screen: [String] = []
    @Published var status = "starting"
    /// Where a computer on the same network finds the log.
    @Published var address = ""
    /// The conversion under way, for its bar.
    @Published var conversion: Conversion?
    private var lastProgressLog = 0.0

    private var engine: CS3Engine?
    private var web: CS3WebHost?
    private var nextId = 0
    private var started = false
    private var finished = false
    private let clock = ContinuousClock()
    private var server: LogServer?
    /// One row per extension, for /results.json.
    private var rows: [[String: Any]] = []

    /// Also kept in Library/Caches/cs3-test.log, and in the system log (NSLog): stdout reaches CI
    /// only while simctl stays attached.
    private let logFile: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("cs3-test.log")

    func log(_ line: String) {
        print("CS3TEST \(line)")
        fflush(stdout)
        NSLog("CS3TEST %@", line)
        let entry = Data("CS3TEST \(line)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: logFile) {
            handle.seekToEndOfFile()
            handle.write(entry)
            try? handle.close()
        } else {
            try? entry.write(to: logFile)
        }
    }

    /// A line for the screen, and the log.
    func show(_ line: String) {
        screen.append(line)
        log(line)
    }

    func start() async {
        guard !started else { return }
        started = true
        try? FileManager.default.removeItem(at: logFile)
        startServer()
        let begin = clock.now
        do {
            let verdict = try await everything()
            log("DONE \(verdict) in \(seconds(clock.now - begin))")
        } catch {
            show("✗ \(error)")
            log("DONE failed: \(error)")
        }
        status = "done"
        finished = true
        if ProcessInfo.processInfo.environment["CS3_EXIT_WHEN_DONE"] == "1" {
            exit(0)
        }
    }

    /// "ok" when the VM, the browser and the baseline extension work; the rest is the report.
    private func everything() async throws -> String {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dataDir = caches.appendingPathComponent("cs3", isDirectory: true)
        // From scratch each run: the downloads and the engine's conversions, so the times are first times.
        try? FileManager.default.removeItem(at: dataDir)
        guard let engineDir = Bundle.main.resourceURL?.appendingPathComponent("Engine").path else {
            throw EngineError(description: "no Engine folder in the app")
        }
        guard let testsURL = Bundle.main.url(forResource: "Tests", withExtension: "json") else {
            throw EngineError(description: "no Tests.json in the app")
        }
        let tests = try JSONDecoder().decode([PluginTest].self, from: Data(contentsOf: testsURL))

        let engine = CS3Engine(engineDir: engineDir, dataDir: dataDir.path)
        let web = CS3WebHost(engine: engine)
        web.log = { [weak self] line in self?.log(line) }
        engine.onEvent = { [weak self] event in
            Task { @MainActor in self?.event(event) }
        }
        self.engine = engine
        self.web = web

        status = "starting the VM"
        let helloStart = clock.now
        let hello = try await call("hello", timeout: 120)
        show("✓ VM and engine in \(seconds(clock.now - helloStart)): \(hello["vm"] ?? "?"), engine \(hello["engine"] ?? "?")")

        status = "the browser"
        let (lines, browserPassed) = await withCheckedContinuation { continuation in
            web.selfTest { lines, passed in continuation.resume(returning: (lines, passed)) }
        }
        lines.forEach(show)
        let webKitLoaded = web.loadWebKit() == nil

        screen.append("")
        var results: [PluginResult] = []
        for (index, test) in tests.enumerated() {
            let result = await runPlugin(test, number: index + 1, of: tests.count, dataDir: dataDir)
            results.append(result)
            show(line(for: result))
            report(result)
        }

        // The engine keeps its conversions: a second load of the slow ones shows what a later start costs.
        let slow = results.filter { ($0.convertSeconds ?? 0) >= 10 && $0.file != nil }
        if !slow.isEmpty { screen.append("") }
        for result in slow {
            guard let file = result.file else { continue }
            status = "again: \(result.test.name)"
            let start = clock.now
            do {
                let again = try await call("loadPlugin", ["path": file.path, "url": result.test.url], timeout: 300)
                let cached = (again["notes"] as? [String: Any])?["cached"] as? Bool ?? false
                show(String(format: "↻ %@ loaded again in %.1f s%@ (converted first in %.1f s)", result.test.name,
                            elapsed(start), cached ? ", from the engine's cache" : "", result.convertSeconds ?? 0))
                _ = try? await call("unloadPlugin", ["path": file.path], timeout: 30)
            } catch {
                show("✗ \(result.test.name) loaded again: \(shortProblem("\(error)"))")
            }
        }

        screen.append("")
        summary(results).forEach(show)
        let peak = results.map(\.memoryMB).max() ?? 0
        show("memory: up to \(peak) MB used\(availableText())")

        let baseline = results.first { $0.test.group == "baseline" }
        if !webKitLoaded { return "failed: no WebKit" }
        if baseline?.ok != true { return "failed: the baseline extension didn't work" }
        return browserPassed ? "ok" : "ok (a browser check failed)"
    }

    // MARK: - Events

    private func event(_ raw: String) {
        guard let event = (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [String: Any] else {
            log("event \(raw.prefix(200))")
            return
        }
        if event["event"] as? String == "convertProgress" {
            converting(event)
            return
        }
        if web?.handleEvent(event) == true {
            log("event webRequest \(event["op"] ?? "?") \(String(describing: event["url"] ?? "").prefix(120))")
            return
        }
        log("event \(raw.prefix(200))")
    }

    /// The engine's report on a conversion: the bar, the status line and, every 10 s, the log.
    private func converting(_ event: [String: Any]) {
        let done = event["done"] as? Int ?? 0
        let total = event["total"] as? Int ?? 0
        let seconds = (event["ms"] as? Double ?? 0) / 1000
        let stage = event["stage"] as? String ?? ""
        let name = URL(fileURLWithPath: event["file"] as? String ?? "?").deletingPathExtension().lastPathComponent
        if stage == "done" {
            conversion = nil
            log(String(format: "%@: converted %ld classes in %.1f s", name, total, seconds))
            return
        }
        if stage == "read" { lastProgressLog = 0 }
        let now = Conversion(name: name, done: done, total: total, seconds: seconds)
        conversion = now
        status = "\(name): converting \(done) / \(total) classes · \(now.elapsed)"
        if stage == "read" || seconds - lastProgressLog >= 10 {
            lastProgressLog = seconds
            log("\(name): converting, \(done) / \(total) classes after \(now.elapsed)")
        }
    }

    // MARK: - One extension

    private func runPlugin(_ test: PluginTest, number: Int, of total: Int, dataDir: URL) async -> PluginResult {
        var result = PluginResult(test: test)
        let begin = clock.now
        _ = web?.takeReport()
        log("── \(number)/\(total) \(test.name) (\(test.group); \(test.flags?.joined(separator: ", ") ?? "-"))")
        var pluginFile: URL?
        func step(_ name: String) {
            result.stage = name
            status = "\(number)/\(total) \(test.name): \(name)…"
            log("\(test.name): \(name)…")
        }
        do {
            step("download")
            let file = try await download(test.url, into: dataDir)
            pluginFile = file
            result.file = file

            step("loadPlugin")
            // Converting a big extension's DEX takes the interpreter minutes the first time: one at a
            // time, as long as it takes (the bar shows how far it is); half an hour is a hang.
            let loaded = try await call("loadPlugin", ["path": file.path, "url": test.url], timeout: 1800)
            conversion = nil
            log("\(test.name): loadPlugin \(compact(loaded))")
            if let notes = loaded["notes"] as? [String: Any] {
                if let ms = notes["convertMs"] as? Double { result.convertSeconds = ms / 1000 }
                result.cached = notes["cached"] as? Bool ?? false
                let failed = notes["failedMethods"] as? Int ?? 0
                let stubbed = notes["stubbedMethods"] as? [String] ?? []
                for method in stubbed { log("\(test.name): left out \(method)") }
                if !stubbed.isEmpty {
                    result.web.append("conversion: \(stubbed.count) methods left out")
                } else if failed > 0 || notes["incomplete"] as? Bool == true || notes["outOfMemory"] as? Bool == true {
                    result.web.append("conversion: \(failed) methods failed\(notes["outOfMemory"] as? Bool == true ? ", out of memory" : "")")
                }
            }
            let providers = loaded["providers"] as? [[String: Any]] ?? []
            guard let provider = pickProvider(providers, for: test.name) else {
                throw EngineError(description: "the extension registered no provider")
            }

            // A title the site has: the first of its main page's first section, as the bulk test takes it;
            // a search when there's no main page or it gives nothing.
            var items: [[String: Any]] = []
            let described = providers.first { $0["name"] as? String == provider }
            if described?["hasMainPage"] as? Bool == true, let section = (described?["sections"] as? [String])?.first {
                step("mainPage")
                do {
                    let page = try await call("mainPage", ["provider": provider, "section": section, "plugin": file.path], timeout: 75)
                    for list in page["sections"] as? [[String: Any]] ?? [] {
                        items += (list["items"] as? [[String: Any]] ?? []).filter { $0["url"] is String }
                        if let error = list["error"] { log("\(test.name): mainPage \(section): \(error)") }
                    }
                } catch {
                    log("\(test.name): mainPage failed: \(String(describing: error).prefix(400))")
                }
            }
            if items.isEmpty {
                step("search")
                let found = try await call("search", ["provider": provider, "query": test.query, "plugin": file.path], timeout: 75)
                items = (found["items"] as? [[String: Any]] ?? []).filter { $0["url"] is String }
            }
            result.results = items.count
            for item in items.prefix(3) {
                log("\(test.name):   \(item["name"] ?? "?") · \(item["url"] ?? "?")")
            }
            if items.isEmpty {
                throw EngineError(description: "no results for \"\(test.query)\"")
            }

            // The first result, and the second when the first gives nothing to play (an empty item):
            // not after a timeout or an error, which the next one would meet too.
            var lastError: Error?
            for (index, item) in items.prefix(2).enumerated() {
                guard let url = item["url"] as? String else { continue }
                if index > 0 { log("\(test.name): the next result: \(item["name"] ?? "?")") }
                do {
                    step("load")
                    let details = try await call("load", ["provider": provider, "url": url, "plugin": file.path], timeout: 75)
                    log("\(test.name): load \(details["name"] ?? "?") (\(details["type"] ?? "?")), keys \(details.keys.sorted().joined(separator: ","))")
                    guard let data = linkData(details) else {
                        throw EngineError(description: "load gave nothing for loadLinks")
                    }

                    step("loadLinks")
                    let links = try await call("loadLinks", ["provider": provider, "data": data, "timeoutMs": 60000, "plugin": file.path], timeout: 180)
                    let found2 = links["links"] as? [[String: Any]] ?? []
                    result.links = found2.count
                    result.subtitles = (links["subtitles"] as? [Any])?.count ?? 0
                    for link in found2.prefix(4) {
                        log("\(test.name):   \(link["name"] ?? "?") · \(link["type"] ?? "?") · \(String(describing: link["url"] ?? "?").prefix(110))")
                    }
                    if let error = links["error"] { log("\(test.name): loadLinks error \(error)") }
                    if found2.isEmpty { throw EngineError(description: "no links") }
                    result.ok = true
                    result.usedResult = index + 1
                    lastError = nil
                    break
                } catch {
                    lastError = error
                    let text = "\(error)"
                    if !(text.contains("no links") || text.contains("gave nothing") || text.contains("returned nothing")) { break }
                }
            }
            if let lastError { throw lastError }
        } catch {
            result.problem = "\(error)"
            result.category = category(of: "\(error)")
            log("\(test.name): \(result.stage) failed: \(String(describing: error).prefix(1500))")
        }
        result.seconds = elapsed(begin)
        if let file = pluginFile {
            _ = try? await call("unloadPlugin", ["path": file.path], timeout: 30)
        }
        result.memoryMB = CS3MemoryUsedMB()
        result.web += web?.takeReport() ?? []
        return result
    }

    private func pickProvider(_ providers: [[String: Any]], for plugin: String) -> String? {
        let names = providers.compactMap { $0["name"] as? String }
        let simple = plugin.lowercased().replacingOccurrences(of: "provider", with: "")
        return names.first { $0.lowercased().replacingOccurrences(of: " ", with: "") == simple }
            ?? names.first { $0.lowercased().contains(simple) || simple.contains($0.lowercased()) }
            ?? names.first
    }

    /// What loadLinks takes: a film's dataUrl, or a show's first episode.
    private func linkData(_ details: [String: Any]) -> String? {
        if let data = details["dataUrl"] as? String, !data.isEmpty { return data }
        if let episodes = details["episodes"] as? [[String: Any]] {
            return episodes.compactMap { $0["data"] as? String }.first
        }
        if let groups = details["episodes"] as? [String: Any] {  // an anime's, by dub status
            for value in groups.values {
                if let list = value as? [[String: Any]], let data = list.compactMap({ $0["data"] as? String }).first { return data }
            }
        }
        return nil
    }

    // MARK: - The report

    private func line(for result: PluginResult) -> String {
        var parts = ["\(result.ok ? "✓" : "✗") \(result.test.name)"]
        if result.ok {
            parts.append("\(result.results) results · \(result.links) links" + (result.subtitles > 0 ? " · \(result.subtitles) subs" : "")
                + (result.usedResult > 1 ? " (2nd result)" : ""))
        } else {
            parts.append("\(result.stage): \(result.category ?? "error")")
        }
        parts.append(String(format: "%.1f s", result.seconds))
        if let convert = result.convertSeconds, convert >= 3 { parts.append(String(format: "converted in %.1f s", convert)) }
        if !result.web.isEmpty { parts.append("web: " + webSummary(result.web)) }
        if !result.ok, let problem = result.problem { parts.append(shortProblem(problem)) }
        return parts.joined(separator: " · ")
    }

    private func report(_ result: PluginResult) {
        let fields = [
            result.test.name, result.test.group, result.ok ? "ok" : "failed", result.stage,
            result.category ?? "", "\(result.results)", "\(result.links)", "\(result.subtitles)",
            String(format: "%.1f", result.seconds), "\(result.memoryMB)",
            result.web.joined(separator: " / "), String((result.problem ?? "").prefix(300)).replacingOccurrences(of: "\n", with: " "),
        ]
        log("RESULT|" + fields.joined(separator: "|"))
        var row: [String: Any] = [
            "name": result.test.name, "group": result.test.group, "ok": result.ok, "stage": result.stage,
            "results": result.results, "links": result.links, "subtitles": result.subtitles,
            "seconds": (result.seconds * 10).rounded() / 10, "memoryMB": result.memoryMB, "web": result.web,
        ]
        if let category = result.category { row["category"] = category }
        if let problem = result.problem { row["problem"] = String(problem.prefix(2000)) }
        if let convert = result.convertSeconds { row["convertSeconds"] = (convert * 10).rounded() / 10 }
        if result.usedResult > 1 { row["usedResult"] = result.usedResult }
        rows.append(row)
    }

    // MARK: - The page for a computer

    private func startServer() {
        let server = LogServer { [weak self] path in
            MainActor.assumeIsolated { self?.page(path) }
        }
        do {
            try server.start(port: 8080)
            self.server = server
            if let ip = LogServer.localAddress() {
                address = "log: http://\(ip):8080"
                log("the log page: http://\(ip):8080")
            } else {
                address = "log: no network address"
            }
        } catch {
            address = "log page: \(error.localizedDescription)"
        }
    }

    /// The answer for a path of the log page.
    private func page(_ path: String) -> (String, Data)? {
        let log = (try? String(contentsOf: logFile, encoding: .utf8)) ?? ""
        switch path {
        case "/log.txt":
            return ("text/plain; charset=utf-8", Data(log.utf8))
        case "/results.json":
            let data = (try? JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])) ?? Data("[]".utf8)
            return ("application/json; charset=utf-8", data)
        case "/":
            let lines = screen.map { line in
                line.hasPrefix("✗") ? "<span class=bad>\(htmlEscaped(line))</span>" : htmlEscaped(line)
            }.joined(separator: "\n")
            let refresh = finished ? "" : "<meta http-equiv=refresh content=5>"
            let html = """
            <!doctype html><html><head><meta charset=utf-8>\(refresh)<title>CS3 Bridge Test</title>
            <style>body{font:13px ui-monospace,Menlo,Consolas,monospace;margin:16px;background:#111;color:#ddd}
            h1{font:600 20px system-ui,sans-serif;margin:0 0 4px}a{color:#7cf}.bad{color:#f98}
            pre{white-space:pre-wrap;word-break:break-all}.status{color:#fd6}</style></head><body>
            <h1>CS3 Bridge Test</h1>
            <p><span class=status>\(htmlEscaped(status))</span> · <a href=/log.txt download=cs3-test.log>log.txt</a>
            · <a href=/results.json download=cs3-results.json>results.json</a></p>
            <pre>\(lines)</pre><h1>The whole log</h1><pre>\(htmlEscaped(log))</pre></body></html>
            """
            return ("text/html; charset=utf-8", Data(html.utf8))
        default:
            return nil
        }
    }

    /// The browser's work for one extension, counted: "solve 1✓ resolve 2✗".
    private func webSummary(_ lines: [String]) -> String {
        var counts: [(String, Int, Int)] = []
        for line in lines {
            let kind = String(line.prefix { $0 != " " && $0 != ":" })
            let failed = line.contains("not cleared") || line.contains("nothing matched") || line.contains("failed")
                || line.contains("no browser") || line.contains("not shown")
            if let index = counts.firstIndex(where: { $0.0 == kind }) {
                counts[index].1 += failed ? 0 : 1
                counts[index].2 += failed ? 1 : 0
            } else {
                counts.append((kind, failed ? 0 : 1, failed ? 1 : 0))
            }
        }
        var parts: [String] = []
        for (kind, good, bad) in counts {
            var marks = [kind]
            if good > 0 { marks.append("\(good)✓") }
            if bad > 0 { marks.append("\(bad)✗") }
            parts.append(marks.joined(separator: " "))
        }
        return parts.joined(separator: ", ")
    }

    private func summary(_ results: [PluginResult]) -> [String] {
        let ok = results.filter(\.ok).count
        var lines = ["Summary: \(ok) of \(results.count) extensions gave links"]
        var groups: [String] = []
        var order: [String] = []
        for result in results where !order.contains(result.test.group) { order.append(result.test.group) }
        for group in order {
            let members = results.filter { $0.test.group == group }
            if members.isEmpty { continue }
            groups.append("\(group) \(members.filter(\.ok).count)/\(members.count)")
        }
        lines.append("by group: " + groups.joined(separator: " · "))
        var problems: [String: Int] = [:]
        for result in results where !result.ok {
            problems["\(result.stage): \(result.category ?? "error")", default: 0] += 1
        }
        if !problems.isEmpty {
            lines.append("failures: " + problems.sorted { $0.value > $1.value }.map { "\($0.key) ×\($0.value)" }.joined(separator: " · "))
        }
        let web = results.flatMap(\.web)
        if !web.isEmpty { lines.append("browser, all: " + webSummary(web)) }
        return lines
    }

    private func category(of problem: String) -> String {
        let text = problem.lowercased()
        if text.contains("no answer in ") { return "timeout" }
        if text.contains("no results") { return "no results" }
        if text.contains("no links") { return "no links" }
        if text.contains("cloudflare") || text.contains("challenge") || text.contains("cf-mitigated") { return "bot check" }
        if text.contains("noclassdeffound") || text.contains("classnotfound") || text.contains("nosuchmethod")
            || text.contains("nosuchfield") || text.contains("verifyerror") || text.contains("abstractmethod")
            || text.contains("unsatisfiedlink") || text.contains("linkageerror") { return "engine: missing class or method" }
        if text.contains("outofmemory") { return "out of memory" }
        if text.contains("unknownhost") || text.contains("unable to resolve") || text.contains("nodename") { return "network: unknown host" }
        if text.contains("ssl") || text.contains("certificate") || text.contains("handshake") { return "network: TLS" }
        if text.contains("sockettimeout") || text.contains("timed out") || text.contains("timeout") { return "network: timeout" }
        if text.contains("connect") || text.contains("eof") || text.contains("reset") { return "network" }
        if text.contains("http 4") || text.contains("http 5") || text.contains(" 403") || text.contains(" 404") { return "HTTP error" }
        if text.contains("download") { return "download" }
        return "error"
    }

    private func shortProblem(_ problem: String) -> String {
        let first = problem.split(separator: "\n").first.map(String.init) ?? problem
        return String(first.prefix(90))
    }

    private func availableText() -> String {
        let available = CS3MemoryAvailableMB()
        return available > 0 ? ", \(available) MB still available to the app" : ""
    }

    // MARK: - Engine calls

    /// One engine call, given up on after `timeout` seconds (the engine may still finish it).
    private func call(_ method: String, _ params: [String: Any] = [:], timeout: Double) async throws -> [String: Any] {
        guard let engine else { throw EngineError(description: "no engine") }
        nextId += 1
        let request: [String: Any] = ["id": nextId, "method": method, "params": params]
        let body = String(data: try JSONSerialization.data(withJSONObject: request), encoding: .utf8)!
        let raw: String = try await withCheckedThrowingContinuation { continuation in
            // Both answers come on the main queue: whichever is first resumes.
            let once = Once()
            engine.send(body) { response in
                if once.claim() { continuation.resume(returning: response) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
                if once.claim() {
                    continuation.resume(throwing: EngineError(description: "\(method): no answer in \(Int(timeout)) s"))
                }
            }
        }
        guard let object = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any] else {
            throw EngineError(description: "\(method): not JSON: \(raw.prefix(200))")
        }
        if let error = object["error"] as? [String: Any] {
            let trace = (error["trace"] as? String).map { "\n\($0.prefix(1200))" } ?? ""
            throw EngineError(description: "\(method): \(error["type"] ?? "?"): \(error["message"] ?? "")\(trace)")
        }
        if let result = object["result"] as? [String: Any] { return result }
        return ["value": object["result"] ?? NSNull()]
    }

    private func download(_ address: String, into dataDir: URL) async throws -> URL {
        let folder = dataDir.appendingPathComponent("plugins", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let url = URL(string: address) else { throw EngineError(description: "download: bad URL") }
        let target = folder.appendingPathComponent(url.lastPathComponent)
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        let (temporary, response) = try await URLSession.shared.download(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw EngineError(description: "download: HTTP \(http.statusCode)")
        }
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: temporary, to: target)
        return target
    }

    // MARK: - Helpers

    private func elapsed(_ since: ContinuousClock.Instant) -> Double {
        let (s, attoseconds) = (clock.now - since).components
        return Double(s) + Double(attoseconds) / 1e18
    }

    private func seconds(_ duration: Duration) -> String {
        let (s, attoseconds) = duration.components
        return String(format: "%.2f s", Double(s) + Double(attoseconds) / 1e18)
    }

    private func compact(_ value: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "\(value)" }
        return String(text.prefix(400))
    }
}
