import SwiftUI

/// Pictures for the guides (fork only): launched with `-NuvioGuideShot <setting link>`, Nuvio
/// skips the sign-in and the profile picker, opens Settings at that setting the way a search
/// result does, and keeps its row outlined, so `simctl io screenshot` can take its picture.
/// The link is the guides' own (`usenet_prefer_own_title`, `smb_username;editor=…`).
/// `-NuvioGuideShot Integrations` (a category's name) opens that category at its top.
enum GuideShot {
    static let target: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-NuvioGuideShot"), index + 1 < arguments.count else { return nil }
        let value = arguments[index + 1].trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }()

    static var isActive: Bool { target != nil }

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
