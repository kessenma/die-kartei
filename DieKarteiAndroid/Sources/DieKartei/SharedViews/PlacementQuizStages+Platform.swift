// The placement stages' Android parts (iOS has its own file of this name): no RealityKit figure
// and no Lernpyramide here yet, so a symbol stands in for die Figur and the level climb, the
// result has no Bauplan card, and the copy doesn't name the pyramid. The stages themselves
// (PlacementQuizStages.swift) are iOS's file.

import SwiftUI
@testable import DieKarteiCore

extension PlacementIntroStage {
    static var purposeText: String {
        "About three minutes of quick questions. It sets the level for conversations and the level Flashcards, Grammar, Spiele and Hören open at."
    }
    static var retakeText: String { "Retake it any time from Settings ▸ Your Level." }
    /// iOS explains the pyramid's blueprint here; there's no pyramid on Android yet.
    static var blueprintText: String? { nil }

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

extension PlacementResultStage {
    /// iOS's Bauplan card draws the Lernpyramide's blueprint; it comes with the pyramid.
    var blueprintCard: some View { EmptyView() }
}

/// The check's copy where iOS names rooms Android doesn't have yet (stories, the Lernpyramide).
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
        "\(level.englishLabel). What this check estimated."
    }
}
