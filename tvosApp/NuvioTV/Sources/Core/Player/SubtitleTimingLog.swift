import Foundation

/// Test builds: what the ASS subtitles did after playback started and around a skip (the MKV's
/// fonts arriving, the renderer swap, a line hidden before its end and shown again), for the
/// player's Export diagnostics. Kept apart from the playback log, whose AetherEngine lines would
/// push these out of the export's last 120.
enum SubtitleTimingLog {
    static let limit = 400

    private static let lock = NSLock()
    private nonisolated(unsafe) static var lines: [(timestamp: Date, message: String)] = []
    private nonisolated(unsafe) static var startedAt = Date()

    /// Subtitles were turned on for an item: later lines count their seconds from here.
    static func begin(_ message: String) {
        lock.withLock { startedAt = Date() }
        note(message)
    }

    static func note(_ message: String) {
        lock.withLock {
            let now = Date()
            let elapsed = String(format: "%.2f s", now.timeIntervalSince(startedAt))
            lines.append((now, "\(elapsed) · \(message)"))
            if lines.count > limit { lines.removeFirst(lines.count - limit) }
        }
    }

    static func entries() -> [(timestamp: Date, message: String)] {
        lock.withLock { lines }
    }
}
