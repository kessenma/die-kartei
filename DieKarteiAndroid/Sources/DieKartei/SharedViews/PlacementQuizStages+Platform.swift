// The placement stages' Android parts (iOS has its own file of this name): no RealityKit figure
// here yet, so a symbol stands in for die Figur and the level climb. The stages themselves
// (PlacementQuizStages.swift) and the result's Bauplan card (PlacementBlueprintCard.swift) are
// iOS's files.

import SwiftUI
@testable import DieKarteiCore

extension PlacementIntroStage {
    static var purposeText: String {
        "About three minutes of quick questions. It sets the level for conversations and the level Flashcards, Grammar, Spiele and Hören open at."
    }
    static var retakeText: String { "Retake it any time from Settings ▸ Your Level or the Lernpyramide." }
    static var blueprintText: String? {
        "What you already know becomes the pyramid's blueprint — a dashed outline that fills in solid once you prove it here."
    }

    var figurHero: some View {
        Image(systemName: "figure.stairs")
            .font(.system(size: 64))
            .foregroundStyle(.tint)
            .frame(height: 120)
            .accessibilityHidden(true)
    }
}

extension PlacementDeclareStage {
    var climbScene: some View {
        Image(systemName: "figure.stairs")
            .font(.system(size: 64))
            .foregroundStyle(.tint)
            .frame(height: 110)
            .accessibilityHidden(true)
    }
}

/// The check's copy, worded for Android's rooms.
enum PlacementCopy {
    static var reassurance: String {
        "Nothing is locked in. Change it any time in Settings ▸ Your Level, or pick a different level inside any single conversation or drill as you go."
    }
    static var declareSubtitle: String { "This sets how hard the German is in conversations, and the level the drills open at." }
    static func declared(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). Conversations and the drills start here from now on."
    }
    static var beginnerResult: String {
        "Nothing assumed. Conversations and the drills start at A1. You can change the level any time in Settings ▸ Your Level."
    }
    static func result(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). Conversations and the drills now start here, and you can change that any time in Settings ▸ Your Level."
    }
    static var noTeacher: String {
        "Conversation practice needs one. You'll find it in Settings ▸ Model & Downloads, any time."
    }
    static func tutorReady(_ model: MLXModel) -> String {
        "\(model.displayName) is ready. Conversations now run on it."
    }
    static func estimateNote(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). This estimate only ever outlined the Lernpyramide — it was never counted as built."
    }
}
