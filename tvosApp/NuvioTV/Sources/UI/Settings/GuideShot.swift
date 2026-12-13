import SwiftUI
import UIKit

/// Pictures for the guides (fork only): launched with `-NuvioGuideShot <setting link>`, Nuvio
/// skips the sign-in and the profile picker, opens Settings at that setting the way a search
/// result does, and keeps its row outlined, so `simctl io screenshot` can take its picture.
/// The link is the guides' own (`usenet_prefer_own_title`, `smb_username;editor=…`).
/// `-NuvioGuideShot Integrations` (a category's name) opens that category at its top.
enum GuideShot {
    static let target: String? = {
        _ = launchedAt // The clock of the reports starts as Nuvio does (`isActive` is asked at once).
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-NuvioGuideShot"), index + 1 < arguments.count else { return nil }
        let value = arguments[index + 1].trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }()

    static var isActive: Bool { target != nil }

    /// What to switch on before the picture, for rows that only show then:
    /// `-NuvioGuideShotSetup p2p,grid` (names below). It stays on for the pictures after it.
    static let setup: [String] = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-NuvioGuideShotSetup"), index + 1 < arguments.count else { return [] }
        return arguments[index + 1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }()

    /// Written before Settings is built, to the shared settings and the profile's.
    @MainActor static func applySetup() {
        let stores = ProfileSettings.current === UserDefaults.standard
            ? [UserDefaults.standard] : [UserDefaults.standard, ProfileSettings.current]
        func turnOn(_ key: String) { stores.forEach { $0.set(true, forKey: key) } }
        for name in setup {
            switch name {
            case "grid": stores.forEach { $0.set("Grid View", forKey: SettingsKey.homeLayout) }
            case "iptv": turnOn(SettingsKey.nativeIPTVEnabled)
            case "loudness": turnOn(SettingsKey.loudnessNormalizer)
            case "diskcache": turnOn(SettingsKey.hybridDiskCacheEnabled)
            case "duallayer": turnOn(SettingsKey.preferDualLayerDolbyVision)
            case "p2p":
                turnOn(SettingsKey.p2pEnabled)
                turnOn(SettingsKey.p2pConsentAccepted)
            case "readahead": // A size that isn't one of the choices: Custom.
                stores.forEach {
                    UsenetSettings.setDiskReadAhead(true, store: $0)
                    UsenetSettings.setDiskReadAheadSizeMB(3_072, store: $0)
                }
            case "poster":
                stores.forEach { $0.set("https://example.com/posters/{imdb_id}.jpg", forKey: SettingsKey.customPosterURLPattern) }
            case "topshelf":
                var configuration = TopShelfConfigurationStore.load()
                configuration.isEnabled = true
                configuration.style = TopShelfConfiguration.Style.carouselDetails
                TopShelfConfigurationStore.save(configuration)
            case "collection":
                CollectionsStore.saveLocalEdit([["id": "guide-weekend", "title": "Weekend Movies", "folders": []]])
            default:
                report("unknown setup \(name)")
            }
        }
    }

    /// What became of the jump (reached, stand-in, not shown…), for the list of pictures:
    /// `scripts/guide-shots.sh` reads it from Caches after each picture. Each one is added
    /// to the ones before, with when it happened ("reached 9.1; built again 11.4; reached 13.0"),
    /// the last one being what the picture shows.
    @MainActor static func report(_ outcome: String) {
        guard isActive else { return }
        events.append(outcome + " " + String(format: "%.1f", Date().timeIntervalSince(launchedAt)))
        let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("guide-shot.txt")
        try? events.joined(separator: "; ").write(to: file, atomically: true, encoding: .utf8)
    }

    @MainActor private static var events: [String] = []
    private static let launchedAt = Date()

    /// How many times the jump was opened again after Settings was built again (tvOS 27's
    /// sidebar tab view builds it again as the keyboard loads for the first time, sometimes
    /// only after the jump got there: its pages closed and its list back at the top).
    @MainActor static var reopened = 0
    @MainActor static var jumpOpened = false

    /// The frame around the setting in the pictures (Nuvio's own highlight is white).
    static let frameColor = Color(red: 1, green: 0.8, blue: 0)

    /// The setting to open, or nil for a category's top (or an unknown link).
    @MainActor static var entry: SettingsSearchEntry? {
        target.flatMap { SettingsSearchIndex.shared.entry(forGuideLink: $0) }
    }

    /// A category to open at its top.
    static var category: SettingsCategory? {
        target.flatMap { SettingsCategory(rawValue: $0) }
    }
}

/// Pictures for the guides: brings the framed row into view by scrolling the list it's in,
/// whatever has the focus (a row far down doesn't always get it right after launch).
struct GuideShotScroller: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = ScrollingView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    final class ScrollingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            // Again while a big list (Integrations) is still being laid out.
            for delay in [0.3, 1.0, 2.0, 3.5, 5.0, 6.5] as [TimeInterval] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.scrollIntoView() }
            }
        }

        /// The row in the middle of the list that scrolls up and down.
        private func scrollIntoView() {
            guard window != nil else { return }
            var view = superview
            while let current = view {
                if let scroll = current as? UIScrollView,
                   scroll.contentSize.height > scroll.bounds.height + 1 {
                    let rect = convert(bounds, to: scroll)
                    let inset = scroll.adjustedContentInset
                    let highest = scroll.contentSize.height + inset.bottom - scroll.bounds.height
                    let y = min(max(-inset.top, rect.midY - scroll.bounds.height / 2), max(-inset.top, highest))
                    if abs(scroll.contentOffset.y - y) > 1 {
                        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
                    }
                    return
                }
                view = current.superview
            }
        }
    }
}
