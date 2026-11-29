//
//  SmoothnessTest.swift
//  Test build only (fork): AIOStreams and plugins at a lower priority, and how
//  the stream list's frames come while it is open, in the AIOStreams log.
//

import Foundation
import ObjectiveC
import QuartzCore

/// Settings keys written while the stream list is open (test build): UserDefaults' setters,
/// exchanged once for ones that count the key first. Any thread.
final class SettingsKeyCounter: @unchecked Sendable {
    static let shared = SettingsKeyCounter()
    private let lock = NSLock()
    private var active = false
    private var counts: [String: Int] = [:]

    func setActive(_ on: Bool) {
        lock.lock()
        active = on
        counts = [:]
        lock.unlock()
    }

    func note(_ key: String) {
        lock.lock()
        if active { counts[key, default: 0] += 1 }
        lock.unlock()
    }

    func take() -> [String: Int] {
        lock.lock()
        defer {
            counts = [:]
            lock.unlock()
        }
        return counts
    }

    static let install: Void = {
        let pairs: [(Selector, Selector)] = [
            (#selector(UserDefaults.set(_:forKey:) as (UserDefaults) -> (Any?, String) -> Void),
             #selector(UserDefaults.probe_setObject(_:forKey:))),
            (#selector(UserDefaults.set(_:forKey:) as (UserDefaults) -> (Bool, String) -> Void),
             #selector(UserDefaults.probe_setBool(_:forKey:))),
            (#selector(UserDefaults.set(_:forKey:) as (UserDefaults) -> (Int, String) -> Void),
             #selector(UserDefaults.probe_setInteger(_:forKey:))),
            (#selector(UserDefaults.set(_:forKey:) as (UserDefaults) -> (Double, String) -> Void),
             #selector(UserDefaults.probe_setDouble(_:forKey:))),
            (#selector(UserDefaults.removeObject(forKey:)),
             #selector(UserDefaults.probe_removeObject(forKey:))),
        ]
        for (original, counting) in pairs {
            guard let a = class_getInstanceMethod(UserDefaults.self, original),
                  let b = class_getInstanceMethod(UserDefaults.self, counting) else { continue }
            method_exchangeImplementations(a, b)
        }
    }()
}

extension UserDefaults {
    // After the exchange each calls the original setter under its own name.
    @objc dynamic func probe_setObject(_ value: Any?, forKey key: String) {
        SettingsKeyCounter.shared.note(key)
        probe_setObject(value, forKey: key)
    }

    @objc dynamic func probe_setBool(_ value: Bool, forKey key: String) {
        SettingsKeyCounter.shared.note(key)
        probe_setBool(value, forKey: key)
    }

    @objc dynamic func probe_setInteger(_ value: Int, forKey key: String) {
        SettingsKeyCounter.shared.note(key)
        probe_setInteger(value, forKey: key)
    }

    @objc dynamic func probe_setDouble(_ value: Double, forKey key: String) {
        SettingsKeyCounter.shared.note(key)
        probe_setDouble(value, forKey: key)
    }

    @objc dynamic func probe_removeObject(forKey key: String) {
        SettingsKeyCounter.shared.note("−" + key)
        probe_removeObject(forKey: key)
    }
}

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
/// main thread itself was computing (else it waited or was not given a core), which
/// of the measured main-thread work fell into those frames, and Nuvio's CPU use,
/// every 2 s that had late frames, and a summary when it closes.
@MainActor
final class StreamListFrameProbe: NSObject {
    static let shared = StreamListFrameProbe()

    /// The add-ons still answering, set by the stream list.
    var loading: [String] = []

    nonisolated static var now: CFTimeInterval { CACurrentMediaTime() }

    private struct Work {
        var count = 0
        var time: Double = 0
        var longest: Double = 0
    }

    private struct Window {
        var start: CFTimeInterval = 0
        var frames = 0
        var late = 0
        var longest: Double = 0
        var lateTime: Double = 0
        var lateMainCPU: Double = 0
        var processCPUStart: Double = 0
        var loadingSeen: Set<String> = []
        var work: [String: Work] = [:]
        var lateWork: [String: Double] = [:]
        var counts: [String: Int] = [:]
        var keys: [String: Int] = [:]

        mutating func addLate(gap: Double, mainCPU: Double, work pending: [String: Double]) {
            late += 1
            longest = max(longest, gap)
            lateTime += gap
            lateMainCPU += mainCPU
            lateWork.merge(pending, uniquingKeysWith: +)
        }

        mutating func addWork(_ name: String, time: Double) {
            var item = work[name] ?? Work()
            item.count += 1
            item.time += time
            item.longest = max(item.longest, time)
            work[name] = item
        }
    }

    private var link: CADisplayLink?
    private var previous: CFTimeInterval = 0
    private var previousMainCPU: Double = 0
    private var window = Window()
    private var total = Window()
    /// Work measured since the last frame.
    private var pending: [String: Double] = [:]
    private var observers: [NSObjectProtocol] = []
    private var changeLogs: [String: Int] = [:]

    /// What can make the details screen and the list redraw, counted while the list is open.
    private static let watchedNotifications: [(Notification.Name, String)] = [
        (UserDefaults.didChangeNotification, "settings writes"),
        (Notification.Name("nuvio.tv.library.changed"), "library changes"),
        (TraktSettingsStore.libraryChangedNotification, "trakt library changes"),
        (Notification.Name("nuvio.tv.watched.changed"), "watched changes"),
        (Notification.Name("nuvio.tv.watchProgress.ledger.changed"), "watch progress changes"),
        (Notification.Name("nuvio.tv.continueWatching.changed"), "continue watching changes"),
    ]

    /// The first few times a view's body runs while the list is open: whether to print
    /// SwiftUI's reason (`_printChanges`) into the log.
    func logsChanges(_ name: String) -> Bool {
        guard link != nil else { return false }
        let count = changeLogs[name, default: 0]
        guard count < 12 else { return false }
        changeLogs[name] = count + 1
        return true
    }

    /// Main-thread work by name, from `started` (`StreamListFrameProbe.now`) until now.
    func record(_ name: String, since started: CFTimeInterval) {
        guard link != nil else { return }
        let time = CACurrentMediaTime() - started
        window.addWork(name, time: time)
        total.addWork(name, time: time)
        pending[name, default: 0] += time
    }

    /// How often something happened (a view's body computed, a list update) while the list is open.
    func count(_ name: String) {
        guard link != nil else { return }
        window.counts[name, default: 0] += 1
        total.counts[name, default: 0] += 1
    }

    func start() {
        stop(summary: false)
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        previous = 0
        pending = [:]
        changeLogs = [:]
        _ = SettingsKeyCounter.install
        SettingsKeyCounter.shared.setActive(true)
        observers = Self.watchedNotifications.map { name, label in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
                // Nuvio also posts it itself, without a store, after applying settings.
                let counted = name == UserDefaults.didChangeNotification && note.object == nil
                    ? "settings notices posted by Nuvio" : label
                if Thread.isMainThread {
                    MainActor.assumeIsolated { StreamListFrameProbe.shared.count(counted) }
                } else {
                    Task { @MainActor in StreamListFrameProbe.shared.count(counted) }
                }
            }
        }
        let now = CACurrentMediaTime()
        window = Window(start: now, processCPUStart: Self.processCPU())
        total = window
        AIOStreamsHost.note("[ui] stream list open · AIOStreams and plugins at \(SmoothnessTest.label) priority")
    }

    func stop(summary: Bool = true) {
        guard let link else { return }
        link.invalidate()
        self.link = nil
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers = []
        total.keys.merge(SettingsKeyCounter.shared.take(), uniquingKeysWith: +)
        SettingsKeyCounter.shared.setActive(false)
        guard summary else { return }
        let now = CACurrentMediaTime()
        Self.note("[ui] stream list closed · ", Self.describe(total, until: now))
    }

    /// The log shows a line's first 400 characters: one line per part.
    private static func note(_ head: String, _ parts: [String]) {
        guard let first = parts.first else { return }
        AIOStreamsHost.note(head + first)
        for part in parts.dropFirst() { AIOStreamsHost.note("[ui]   " + part) }
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let mainCPU = Self.threadCPU()
        defer {
            previous = now
            previousMainCPU = mainCPU
            pending = [:]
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
            window.addLate(gap: gap, mainCPU: busy, work: pending)
            total.addLate(gap: gap, mainCPU: busy, work: pending)
        }
        if now - window.start >= 2 {
            let keys = SettingsKeyCounter.shared.take()
            window.keys = keys
            total.keys.merge(keys, uniquingKeysWith: +)
            if window.late > 0 {
                Self.note("[ui] stream list ", Self.describe(window, until: now))
            }
            window = Window(start: now, processCPUStart: Self.processCPU())
        }
    }

    private static func describe(_ window: Window, until now: CFTimeInterval) -> [String] {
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
        var lines = [text]
        if window.late > 0 {
            let measured = window.lateWork.values.reduce(0, +)
            var parts = window.lateWork.sorted { $0.value > $1.value }
                .map { "\($0.key) " + Self.ms($0.value) }
            parts.append("other (layout, drawing…) " + Self.ms(max(0, window.lateMainCPU - measured)))
            lines.append("late frames' main thread \(Self.ms(window.lateMainCPU)) ms: " + parts.joined(separator: ", "))
        }
        if !window.work.isEmpty {
            lines.append("work: " + window.work.sorted { $0.value.time > $1.value.time }.map {
                "\($0.key) \($0.value.count)× \(Self.ms($0.value.time)) ms"
            }.joined(separator: ", "))
        }
        if !window.counts.isEmpty {
            lines.append("counts: " + window.counts.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)×" }.joined(separator: ", "))
        }
        if !window.keys.isEmpty {
            lines.append("settings keys: " + window.keys.sorted { $0.value > $1.value }.prefix(12).map {
                "\($0.key.suffix(48)) \($0.value)×"
            }.joined(separator: ", "))
        }
        return lines
    }

    private static func ms(_ seconds: Double) -> String {
        String(format: "%.0f", seconds * 1000)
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
