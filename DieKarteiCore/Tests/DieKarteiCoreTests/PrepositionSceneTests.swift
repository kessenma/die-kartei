import Foundation
import Testing
@testable import DieKarteiCore

/// The scene lookup both apps share (`PrepositionScene`), and the stills Android draws for it.
@MainActor
struct PrepositionSceneTests {
    let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    init() {
        // As DieKarteiCoreTests: read the app's Resources folder directly.
        AppResources.bundle = Bundle(url: repo.appendingPathComponent("german-ai-flashcards/Resources"))!
    }

    @Test func manifestsLoadThroughAppResources() throws {
        #expect(PrepositionScene.exists(for: "auf"))
        #expect(PrepositionScene.exists(for: "wohinwo"))
        #expect(!PrepositionScene.exists(for: "nicht-da"))
        let auf = try #require(PrepositionScene.pose(for: "auf"))
        #expect(auf.asset == "prep3d-auf")
        #expect(auf.offset != .zero)
        // The verb-pair and Kasus-lesson scenes come from their own manifests.
        for pair in VerbPrepositionService.all() {
            #expect(PrepositionScene.exists(for: pair.sceneKey), "\(pair.verb)")
        }
        #expect(PrepositionScene.pose(for: "kasus3d-geben")?.asset == "kasus3d-geben")
    }

    /// Every scene any screen can ask for has its neutral and dat stills in the Android catalog,
    /// and an akk still exactly when it has an Akkusativ pose (what Android's `image(for:)` assumes).
    @Test func everySceneHasItsStillsOnAndroid() throws {
        let stills = repo.appendingPathComponent(
            "DieKarteiAndroid/Sources/DieKartei/Resources/Module.xcassets/SceneStills")
        func ships(_ name: String) -> Bool {
            FileManager.default.fileExists(atPath: stills.appendingPathComponent("\(name).imageset/\(name).png").path)
        }
        let words = PrepositionService.all().map(\.word) + VerbPrepositionService.all().map(\.sceneKey)
            + ["wohinwo", "kasus3d-geben", "kasus3d-helfen", "kasus3d-jagen-hund", "kasus3d-jagen-katze", "kasus3d-leine"]
        var checked = 0
        for word in words {
            guard let pose = PrepositionScene.pose(for: word) else { continue }
            #expect(ships("\(pose.asset)-neutral-dim"), "\(word)")
            #expect(ships("\(pose.asset)-dat-dim"), "\(word)")
            #expect(ships("\(pose.asset)-akk-dim") == (pose.offset != .zero), "\(word)")
            checked += 1
        }
        #expect(checked > 70)
    }

    @Test func scenesDrawLiveOnlyOnApple() throws {
        let auf = try #require(PrepositionScene.pose(for: "auf"))
        #if os(Android)
        #expect(!auf.animates)
        #else
        #expect(auf.animates)
        #endif
    }
}
