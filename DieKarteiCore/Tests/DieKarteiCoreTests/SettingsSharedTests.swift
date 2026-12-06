import Foundation
import Testing
@testable import DieKarteiCore

/// The Settings list both apps draw from (`SettingsPane`) and the release-notes format both read
/// (`WhatsNewFile`).
@MainActor
struct SettingsSharedTests {
    /// The repo root, from this file's place in DieKarteiCore/Tests/DieKarteiCoreTests.
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func panesKeepIOSGroupsAndOrder() {
        let learning = SettingsPane.allCases.filter { $0.group == .learning }
        #expect(learning == [.level, .flashcards, .conversation, .stories])
        #expect(SettingsPane.Group.allCases.map(\.rawValue) == ["Account", "App", "Learning", "Model", "About", "Developer"])
        #expect(SettingsPane.model.title == "Model & Downloads")
        #expect(SettingsPane.level.systemImage == "figure.stairs")
        // Every pane has a title and an icon.
        #expect(SettingsPane.allCases.allSatisfy { !$0.title.isEmpty && !$0.systemImage.isEmpty })
    }

    /// Help & Docs leads About, and its links go to the app's own https pages.
    @Test func helpLeadsAboutWithTheAppsLinks() {
        let about = SettingsPane.allCases.filter { $0.group == .about }
        #expect(about == [.help, .whatsNew, .sources, .feedback])
        #expect(SettingsPane.help.title == "Help & Docs")
        #expect(AppLinks.docs.absoluteString == "https://docs.diekartei.app")
        #expect(AppLinks.website.absoluteString == "https://diekartei.app")
        #expect(AppLinks.privacy.absoluteString == "https://diekartei.app/privacy/")
        #expect([AppLinks.docs, AppLinks.website, AppLinks.privacy].allSatisfy { $0.scheme == "https" })
    }

    @Test func releaseNotesDecode() throws {
        let json = """
        {"releases": [
          {"version": "unreleased", "highlights": [{"title": "A", "symbol": "house"}]},
          {"version": "1.7", "date": "2026-11-08", "highlights": [{"title": "B", "detail": "d"}]}
        ]}
        """
        let file = try JSONDecoder().decode(WhatsNewFile.self, from: Data(json.utf8))
        #expect(file.releases.map(\.version) == ["unreleased", "1.7"])
        #expect(file.releases[0].isUnreleased)
        #expect(file.releases[0].displayTitle == "In Arbeit · In progress")
        #expect(file.releases[0].displayDate == nil)
        #expect(file.releases[1].displayTitle == "Version 1.7")
        #expect(file.releases[1].displayDate != nil)
        #expect(file.releases[1].highlights[0].symbol == nil)
    }

    /// Both apps' notes files decode, and every symbol in Android's has a symbolset (Android draws
    /// the named symbol without checking, see the app's WhatsNewService.swift).
    @Test func bothNotesFilesDecode() throws {
        let ios = try Data(contentsOf: Self.root.appendingPathComponent("german-ai-flashcards/Resources/whats_new.json"))
        #expect(try !JSONDecoder().decode(WhatsNewFile.self, from: ios).releases.isEmpty)

        let androidURL = Self.root.appendingPathComponent("DieKarteiAndroid/Sources/DieKartei/Resources/whats_new_android.json")
        let android = try JSONDecoder().decode(WhatsNewFile.self, from: Data(contentsOf: androidURL))
        let iconMap = try String(contentsOf: Self.root.appendingPathComponent("docs/android-parity/icon-map.csv"), encoding: .utf8)
        let mapped = Set(iconMap.split(whereSeparator: \.isNewline).compactMap { $0.split(separator: ",").first.map(String.init) })
        for highlight in android.releases.flatMap(\.highlights) {
            #expect(mapped.contains(highlight.symbol ?? "sparkles"), "\(highlight.title): \(highlight.symbol ?? "")")
        }
    }
}
