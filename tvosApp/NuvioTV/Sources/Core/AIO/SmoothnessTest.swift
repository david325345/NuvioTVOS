//
//  SmoothnessTest.swift
//  Test build only (fork): AIOStreams and plugins at a lower priority, and how
//  the stream list's frames come while it is open, in the AIOStreams log.
//

import Foundation
import QuartzCore

enum SmoothnessTest {
    static let lowPriorityKey = "test.smoothness.lowPriority"

    /// Node.js (AIOStreams) and the plugins' JavaScript at `.utility` instead of
    /// `.userInitiated`, so drawing and scrolling come first. On by default here.
    static var lowPriority: Bool {
        UserDefaults.standard.object(forKey: lowPriorityKey) as? Bool ?? true
    }

    static var threadQoS: QualityOfService { lowPriority ? .utility : .userInitiated }
    static var dispatchQoS: DispatchQoS { lowPriority ? .utility : .userInitiated }
    static var label: String { lowPriority ? "low (utility)" : "normal (userInitiated)" }
}

/// While the stream list is open: frames that came late, how much of that time the
/// main thread itself was computing (else it waited or was not given a core), and
/// Nuvio's CPU use, every 2 s that had late frames, and a summary when it closes.
@MainActor
final class StreamListFrameProbe: NSObject {
    static let shared = StreamListFrameProbe()

    /// The add-ons still answering, set by the stream list.
    var loading: [String] = []

    private struct Window {
        var start: CFTimeInterval = 0
        var frames = 0
        var late = 0
        var longest: Double = 0
        var lateTime: Double = 0
        var lateMainCPU: Double = 0
        var processCPUStart: Double = 0
        var loadingSeen: Set<String> = []

        mutating func addLate(gap: Double, mainCPU: Double) {
            late += 1
            longest = max(longest, gap)
            lateTime += gap
            lateMainCPU += mainCPU
        }
    }

    private var link: CADisplayLink?
    private var previous: CFTimeInterval = 0
    private var previousMainCPU: Double = 0
    private var window = Window()
    private var total = Window()

    func start() {
        stop(summary: false)
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        previous = 0
        let now = CACurrentMediaTime()
        window = Window(start: now, processCPUStart: Self.processCPU())
        total = window
        AIOStreamsHost.note("[ui] stream list open · AIOStreams and plugins at \(SmoothnessTest.label) priority")
    }

    func stop(summary: Bool = true) {
        guard let link else { return }
        link.invalidate()
        self.link = nil
        guard summary else { return }
        let now = CACurrentMediaTime()
        AIOStreamsHost.note("[ui] stream list closed · " + Self.describe(total, until: now))
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let mainCPU = Self.threadCPU()
        defer {
            previous = now
            previousMainCPU = mainCPU
        }
        guard previous > 0 else { return }
        let frame = max(link.targetTimestamp - link.timestamp, 1.0 / 60)
        let gap = now - previous
        window.frames += 1
        total.frames += 1
        for name in loading {
            window.loadingSeen.insert(name)
            total.loadingSeen.insert(name)
        }
        if gap > frame * 1.5 {
            let busy = max(0, mainCPU - previousMainCPU)
            window.addLate(gap: gap, mainCPU: busy)
            total.addLate(gap: gap, mainCPU: busy)
        }
        if now - window.start >= 2 {
            if window.late > 0 {
                AIOStreamsHost.note("[ui] stream list " + Self.describe(window, until: now))
            }
            window = Window(start: now, processCPUStart: Self.processCPU())
        }
    }

    private static func describe(_ window: Window, until now: CFTimeInterval) -> String {
        let seconds = max(now - window.start, 0.001)
        var text = String(format: "%.1f s: %d of %d frames late", seconds, window.late, window.frames)
        if window.late > 0 {
            text += String(
                format: " (longest %.0f ms; main thread computing %.0f%% of that time)",
                window.longest * 1000,
                window.lateTime > 0 ? min(100, window.lateMainCPU / window.lateTime * 100) : 0
            )
        }
        text += String(format: " · Nuvio CPU %.1f cores", max(0, processCPU() - window.processCPUStart) / seconds)
        if !window.loadingSeen.isEmpty {
            text += " · still answering: " + window.loadingSeen.sorted().joined(separator: ", ")
        }
        return text
    }

    /// The calling thread's CPU time, in seconds.
    private static func threadCPU() -> Double {
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return Double(time.tv_sec) + Double(time.tv_nsec) / 1_000_000_000
    }

    /// Nuvio's CPU time, all threads (Node.js and plugins included), in seconds.
    private static func processCPU() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ value: timeval) -> Double { Double(value.tv_sec) + Double(value.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}
