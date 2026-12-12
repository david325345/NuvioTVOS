import XCTest
@testable import NuvioTV

/// The Settings Assistant: what it sends the AI (the numbered settings, the guides that
/// fit) and how it reads the reply (only settings from the list, each once).
final class SettingsAssistantTests: XCTestCase {
    private func index() throws -> SettingsSearchIndex {
        try XCTUnwrap(SettingsSearchIndex.load(from: Bundle(for: SettingsSearchNavigator.self)))
    }

    private func guide(_ id: String, keywords: [String], length: Int) -> SettingsAssistantGuide {
        SettingsAssistantGuide(id: id, title: id, keywords: keywords, text: String(repeating: "x", count: length))
    }

    func testParseKeepsNumbersFromTheListOnceEach() throws {
        let entries = Array(try index().entries.prefix(10))
        let reply = #"Sure: {"answer":"Open the first one.","settings":[2,2,99,0,3,-1]}"#
        let parsed = try XCTUnwrap(SettingsAssistantPrompt.parse(reply, entries: entries))
        XCTAssertEqual(parsed.text, "Open the first one.")
        XCTAssertEqual(parsed.entries.map(\.id), [entries[1].id, entries[2].id])
    }

    func testParseKeepsAtMostSixSettings() throws {
        let entries = Array(try index().entries.prefix(10))
        let reply = #"{"answer":"Many.","settings":[1,2,3,4,5,6,7,8]}"#
        let parsed = try XCTUnwrap(SettingsAssistantPrompt.parse(reply, entries: entries))
        XCTAssertEqual(parsed.entries.count, SettingsAssistantPrompt.maxSettings)
    }

    func testParseRejectsAReplyWithoutJSONOrContent() throws {
        let entries = Array(try index().entries.prefix(3))
        XCTAssertNil(SettingsAssistantPrompt.parse("I can't help with that.", entries: entries))
        XCTAssertNil(SettingsAssistantPrompt.parse(#"{"answer":"  ","settings":[42]}"#, entries: entries))
    }

    func testEveryGuideIsSentWhileTheyFit() {
        let guides = [guide("a", keywords: ["usenet"], length: 100), guide("b", keywords: ["aio"], length: 100)]
        XCTAssertEqual(SettingsAssistantPrompt.guides(guides, for: "anything", budget: 1_000).map(\.id), ["a", "b"])
    }

    func testGuidesAreChosenByKeywordsWhenTheyDontFit() {
        let guides = [
            guide("usenet", keywords: ["usenet", "nzb"], length: 600),
            guide("aio", keywords: ["aio", "aiostreams"], length: 600),
            guide("addons", keywords: ["add-on"], length: 600),
        ]
        let chosen = SettingsAssistantPrompt.guides(guides, for: "Jak nastavím AIOStreams?", budget: 1_000)
        XCTAssertEqual(chosen.map(\.id), ["aio"])
    }

    func testThePromptNumbersTheSettingsAndCarriesTheGuides() throws {
        let index = try index()
        let entries = Array(index.entries.prefix(3))
        let list = SettingsAssistantPrompt.settingsList(entries, index: index)
        let lines = list.split(separator: "\n")
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasPrefix("1. "))
        XCTAssertTrue(lines[2].hasPrefix("3. "))
        XCTAssertTrue(lines[0].contains(entries[0].localizedTitle))

        let prompt = SettingsAssistantPrompt.prompt(
            question: "How do I add Usenet?",
            settings: list,
            guides: [SettingsAssistantGuide(id: "usenet", title: "Usenet in Nuvio", keywords: [], text: "Add Server")],
            language: "Czech"
        )
        XCTAssertTrue(prompt.contains("in Czech"))
        XCTAssertTrue(prompt.contains("=== Usenet in Nuvio ==="))
        XCTAssertTrue(prompt.contains("Question: How do I add Usenet?"))
        XCTAssertTrue(prompt.contains(list))
    }

    func testTheGuideIndexDecodes() throws {
        let json = #"{"version":1,"guides":[{"id":"aiostreams","title":"AIOStreams in Nuvio","file":"aiostreams.md","keywords":["aio"]}]}"#
        let index = try JSONDecoder().decode(SettingsAssistantGuideIndex.self, from: Data(json.utf8))
        XCTAssertEqual(index.guides.first?.file, "aiostreams.md")
        XCTAssertEqual(index.guides.first?.keywords, ["aio"])
    }

    func testWithoutAProviderTheAssistantIsOff() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SettingsAssistantTests"))
        defaults.removePersistentDomain(forName: "SettingsAssistantTests")
        let configuration = SettingsAssistantSettings.configuration(defaults: defaults)
        XCTAssertEqual(configuration.provider, .off)
        XCTAssertFalse(configuration.isUsable)
    }

    func testTheModelFallsBackToTheProvidersDefault() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SettingsAssistantTests.model"))
        defaults.removePersistentDomain(forName: "SettingsAssistantTests.model")
        defaults.set(SurpriseMeAIProvider.gemini.rawValue, forKey: SettingsKey.settingsAssistantProvider)
        defaults.set("an-old-model", forKey: SettingsKey.settingsAssistantModel)
        XCTAssertEqual(SettingsAssistantSettings.configuration(defaults: defaults).model, SurpriseMeAIProvider.gemini.defaultModel)
    }
}
