@testable import DieKarteiCore
import SwiftUI

/// A full-screen drill, as iOS's `ActivityRouter` launches them (`.articleGame`,
/// `.prepositionCase`, `.grammarMultipleChoice`, `.grammarDrill`): iOS's own game views (linked
/// into SharedViews), and what Android does with a finished round.
enum GrammarLaunch: Identifiable {
    case articleGame(ArticleGameSession)
    case prepositionCase(PrepositionCaseSession)
    case multipleChoice(GrammarCategory, showHints: Bool)
    /// A Kasus drill on iOS's drill shell (`KasusDrillKind.makeView`): the Schnellrunde, Bau das
    /// Wort, Rollen …
    case grammarDrill(GrammarDrillSession)

    /// As iOS's `Activity.id`.
    var id: String {
        switch self {
        case .articleGame(let session): "articleGame-\(session.id.uuidString)"
        case .prepositionCase(let session): "prepositionCase-\(session.id.uuidString)"
        case .multipleChoice(let category, _): "grammarMC-\(category.id)"
        case .grammarDrill(let session): "grammarDrill-\(session.id.uuidString)"
        }
    }

    /// A der/die/das round from the Goethe list, as iOS's `GrammarRoute.articleActivity` with its
    /// round-size setting (default 10). Without the tricky nouns: Android keeps no per-noun
    /// history yet (task 5.6).
    @MainActor
    static func articleRound(level: GoetheLevel) -> GrammarLaunch? {
        let count = UserDefaults.standard.object(forKey: "articleGame.questionCount") as? Int ?? 10
        return ArticleGameService.session(
            topic: "Goethe \(level.rawValue)", pool: ArticleGameService.goetheQuestions(level: level),
            count: count, trickyKeys: nil
        ).map(GrammarLaunch.articleGame)
    }

    /// A Kasus drill round, as iOS's preposition hub launches one: its round-size, formal Genitiv
    /// and „Bring back tricky ones“ settings (the tricky ones from `PrepositionHistory`).
    @MainActor
    static func prepositionRound(_ drill: PrepositionDrill) -> GrammarLaunch? {
        let prefs = PrepositionPrefs()
        return PrepositionService.session(
            topic: drill.topic,
            pool: PrepositionService.prepositions(groups: drill.groups, includeAdvanced: prefs.includeAdvanced),
            count: prefs.questionCount,
            trickyKeys: prefs.trickyFirst ? PrepositionHistory.shared.trickyKeys(.ort) : nil,
            answerCases: drill.groups
        ).map(GrammarLaunch.prepositionCase)
    }

    /// „Drill the ones you keep missing“: only the tricky ones, all four buttons, no tricky bias.
    @MainActor
    static func trickyPrepositionRound() -> GrammarLaunch? {
        PrepositionService.session(
            topic: PrepositionDrill.trickyTopic, pool: PrepositionHistory.shared.trickyPrepositions(),
            count: PrepositionPrefs().questionCount, trickyKeys: nil
        ).map(GrammarLaunch.prepositionCase)
    }

    /// The Verb + Präposition case round (Akkusativ oder Dativ?).
    @MainActor
    static func verbPrepositionRound() -> GrammarLaunch? {
        let prefs = PrepositionPrefs()
        return VerbPrepositionService.caseSession(
            count: prefs.questionCount,
            trickyKeys: prefs.trickyFirst ? PrepositionHistory.shared.trickyKeys(.verb) : nil
        ).map(GrammarLaunch.prepositionCase)
    }
}

/// The preposition hub's round settings, under iOS's keys and defaults.
struct PrepositionPrefs {
    var questionCount: Int { UserDefaults.standard.object(forKey: "prepositions.questionCount") as? Int ?? 10 }
    var includeAdvanced: Bool { UserDefaults.standard.object(forKey: "prepositions.includeAdvanced") as? Bool ?? false }
    var trickyFirst: Bool { UserDefaults.standard.object(forKey: "prepositions.trickyFirst") as? Bool ?? true }
}

/// The cover's content: iOS's game view, its round logged as iOS's services log one (grammar
/// practice for the day, with the round's seconds).
struct GrammarLaunchCover: View {
    let launch: GrammarLaunch
    let dismiss: () -> Void
    /// iOS's Settings ▸ Cards ▸ Haptics key; Android has no control for it yet, so it's "All".
    @AppStorage("hapticFeedbackMode") var hapticRaw = HapticFeedbackMode.all.rawValue

    var haptics: HapticFeedbackMode { HapticFeedbackMode(rawValue: hapticRaw) ?? .all }

    var body: some View {
        switch launch {
        case .articleGame(let session):
            ArticleGameView(session: session, hapticMode: haptics, onComplete: { result in
                if result.questionCount > 0 {
                    StudyLog.shared.record(.grammar(result.questionCount), seconds: result.durationSeconds)
                }
                return Self.feedback(result)
            }, onDismiss: dismiss)
        case .prepositionCase(let session):
            // Streak, skill, per-word history and the coach hand-off, as iOS's recordRound.
            PrepositionCaseGameView(session: session, hapticMode: haptics, pictureMode: .off, onComplete: { result in
                PrepositionHistory.shared.record(result, session: session)
            }, onDismiss: dismiss)
        case .multipleChoice(let category, let showHints):
            GrammarMultipleChoiceView(category: category, showHints: showHints, hapticMode: haptics,
                                      onComplete: { _, total, seconds in
                StudyLog.shared.record(.grammar(total), seconds: seconds)
            }, onDismiss: dismiss)
        case .grammarDrill(let session):
            session.kind.makeView(session, hapticMode: haptics, onComplete: { result in
                KasusRounds.shared.record(result)
            }, onDismiss: dismiss)
        }
    }

    /// The summary's "Worth another look": this round's misses. iOS adds each one's lifetime
    /// misses and a personal best from its round history, which Android doesn't keep yet (5.6).
    static func feedback(_ result: ArticleRoundResult) -> ArticleRoundFeedback {
        ArticleRoundFeedback(isPersonalBest: false, misses: result.outcomes.filter { !$0.firstTry }.map {
            .init(noun: $0.noun, article: $0.article, english: $0.english, timesMissed: 1, repeatedWrongArticle: nil)
        })
    }

}

extension View {
    /// Presents a `GrammarLaunch` over everything, as iOS's immersive drills are.
    func grammarLaunchCover(_ launch: Binding<GrammarLaunch?>) -> some View {
        fullScreenCover(item: launch) { item in
            GrammarLaunchCover(launch: item) { launch.wrappedValue = nil }
        }
    }
}
