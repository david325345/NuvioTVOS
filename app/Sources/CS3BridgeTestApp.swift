import SwiftUI

/// Starts the engine in the embedded JVM and runs one CloudStream extension through it:
/// hello → loadPlugin → search → load → loadLinks. Each step goes to the screen and to
/// stdout (prefixed "CS3TEST"), so the simulator run in CI can read it.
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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CS3 Bridge Test")
                .font(.system(size: 40, weight: .bold))
            ForEach(Array(run.lines.suffix(28).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 20, design: .monospaced))
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(60)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black)
        .foregroundColor(.white)
    }
}

struct EngineError: Error, CustomStringConvertible {
    let description: String
}

@MainActor
final class TestRun: ObservableObject {
    @Published var lines: [String] = []

    /// SkyStream's own example: an official extension with public-domain films.
    private let pluginURL = "https://raw.githubusercontent.com/recloudstream/extensions/builds/InternetArchiveProvider.cs3"
    private let provider = "Internet Archive"
    private let query = "His Girl Friday"

    private var engine: CS3Engine?
    private var nextId = 0
    private var started = false

    /// Also kept in Library/Caches/cs3-test.log, which CI reads from the simulator's container,
    /// and in the system log (NSLog): stdout reaches CI only while simctl stays attached.
    private let logFile: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("cs3-test.log")

    func log(_ line: String) {
        lines.append(line)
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

    func start() async {
        guard !started else { return }
        started = true
        try? FileManager.default.removeItem(at: logFile)
        let clock = ContinuousClock()
        let begin = clock.now
        do {
            try await steps()
            log("DONE ok in \(seconds(clock.now - begin))")
        } catch {
            log("DONE failed: \(error)")
        }
        if ProcessInfo.processInfo.environment["CS3_EXIT_WHEN_DONE"] == "1" {
            exit(0)
        }
    }

    private func steps() async throws {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dataDir = caches.appendingPathComponent("cs3", isDirectory: true)
        guard let engineDir = Bundle.main.resourceURL?.appendingPathComponent("Engine").path else {
            throw EngineError(description: "no Engine folder in the app")
        }
        let jars = (try? FileManager.default.contentsOfDirectory(atPath: engineDir).filter { $0.hasSuffix(".jar") }) ?? []
        log("engine jars: \(jars.count)")
        let engine = CS3Engine(engineDir: engineDir, dataDir: dataDir.path)
        engine.onEvent = { [weak self] event in
            Task { @MainActor in self?.log("event \(event.prefix(160))") }
        }
        self.engine = engine

        let hello = try await timed("hello") { try await self.call("hello") }
        log("hello: \(compact(hello))")

        let pluginFile = try await timed("download") { try await self.download(self.pluginURL, into: dataDir) }
        let loaded = try await timed("loadPlugin") {
            try await self.call("loadPlugin", ["path": pluginFile.path, "url": self.pluginURL])
        }
        log("loadPlugin: \(compact(loaded))")

        let found = try await timed("search") {
            try await self.call("search", ["provider": self.provider, "query": self.query, "plugin": pluginFile.path])
        }
        let items = found["items"] as? [[String: Any]] ?? []
        log("search: \(items.count) results")
        for item in items.prefix(3) {
            log("  \(item["name"] ?? "?") · \(item["url"] ?? "?")")
        }
        guard let first = items.first, let url = first["url"] as? String else {
            throw EngineError(description: "search found nothing")
        }

        let details = try await timed("load") {
            try await self.call("load", ["provider": self.provider, "url": url, "plugin": pluginFile.path])
        }
        log("load: \(details["name"] ?? "?") (\(details["type"] ?? "?"))")
        let episodes = details["episodes"] as? [[String: Any]] ?? []
        guard let data = (details["dataUrl"] as? String) ?? (episodes.first?["data"] as? String) else {
            throw EngineError(description: "load gave no data for loadLinks")
        }

        let links = try await timed("loadLinks") {
            try await self.call("loadLinks", ["provider": self.provider, "data": data, "timeoutMs": 60000, "plugin": pluginFile.path])
        }
        let found2 = links["links"] as? [[String: Any]] ?? []
        log("loadLinks: \(found2.count) links")
        for link in found2.prefix(5) {
            log("  \(link["name"] ?? "?") · \(link["type"] ?? "?") · \(String(describing: link["url"] ?? "?").prefix(90))")
        }
        if found2.isEmpty { throw EngineError(description: "no links") }
    }

    // MARK: - Engine calls

    private func call(_ method: String, _ params: [String: Any] = [:]) async throws -> [String: Any] {
        guard let engine else { throw EngineError(description: "no engine") }
        nextId += 1
        let request: [String: Any] = ["id": nextId, "method": method, "params": params]
        let body = String(data: try JSONSerialization.data(withJSONObject: request), encoding: .utf8)!
        let raw: String = await withCheckedContinuation { continuation in
            engine.send(body) { response in continuation.resume(returning: response) }
        }
        guard let object = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any] else {
            throw EngineError(description: "\(method): not JSON: \(raw.prefix(200))")
        }
        if let error = object["error"] as? [String: Any] {
            let trace = (error["trace"] as? String).map { "\n\($0.prefix(600))" } ?? ""
            throw EngineError(description: "\(method): \(error["type"] ?? "?"): \(error["message"] ?? "")\(trace)")
        }
        if let result = object["result"] as? [String: Any] { return result }
        return ["value": object["result"] ?? NSNull()]
    }

    private func download(_ address: String, into dataDir: URL) async throws -> URL {
        let folder = dataDir.appendingPathComponent("plugins", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let target = folder.appendingPathComponent(URL(string: address)!.lastPathComponent)
        let (temporary, response) = try await URLSession.shared.download(from: URL(string: address)!)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw EngineError(description: "download: HTTP \(http.statusCode)")
        }
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: temporary, to: target)
        let size = (try? FileManager.default.attributesOfItem(atPath: target.path)[.size] as? Int) ?? 0
        log("plugin: \(target.lastPathComponent), \(size / 1024) KB")
        return target
    }

    private func timed<T>(_ name: String, _ body: () async throws -> T) async throws -> T {
        let clock = ContinuousClock()
        let begin = clock.now
        log("\(name)…")
        do {
            let value = try await body()
            log("\(name) took \(seconds(clock.now - begin))")
            return value
        } catch {
            log("\(name) failed after \(seconds(clock.now - begin))")
            throw error
        }
    }

    private func seconds(_ duration: Duration) -> String {
        let (s, attoseconds) = duration.components
        return String(format: "%.2f s", Double(s) + Double(attoseconds) / 1e18)
    }

    private func compact(_ value: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "\(value)" }
        return String(text.prefix(300))
    }
}
