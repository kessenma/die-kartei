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
    case kasusDrill(GrammarDrillSession)

    /// As iOS's `Activity.id`.
    var id: String {
        switch self {
        case .articleGame(let session): "articleGame-\(session.id.uuidString)"
        case .prepositionCase(let session): "prepositionCase-\(session.id.uuidString)"
        case .multipleChoice(let category, _): "grammarMC-\(category.id)"
        case .kasusDrill(let session): "grammarDrill-\(session.id.uuidString)"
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

    /// A Kasus drill round, as iOS's preposition hub launches one (its round-size and formal
    /// Genitiv settings). Without the tricky ones, as above.
    @MainActor
    static func prepositionRound(_ drill: PrepositionDrill) -> GrammarLaunch? {
        let defaults = UserDefaults.standard
        let count = defaults.object(forKey: "prepositions.questionCount") as? Int ?? 10
        let includeAdvanced = defaults.object(forKey: "prepositions.includeAdvanced") as? Bool ?? false
        return PrepositionService.session(
            topic: drill.topic,
            pool: PrepositionService.prepositions(groups: drill.groups, includeAdvanced: includeAdvanced),
            count: count, trickyKeys: nil, answerCases: drill.groups
        ).map(GrammarLaunch.prepositionCase)
    }
}

/// iOS's three Kasus drill rounds (PrepositionHubView's "Kasus Drill" section).
enum PrepositionDrill: CaseIterable {
    case all, akkusativOrDativ, fixedOrTwoWay

    var title: String {
        switch self {
        case .all: "All Prepositions"
        case .akkusativOrDativ: "Akkusativ or Dativ?"
        case .fixedOrTwoWay: "Fixed or Two-Way?"
        }
    }

    /// The round's source label (the game's top bar).
    var topic: String {
        switch self {
        case .all: "All Prepositions"
        case .akkusativOrDativ: "Akkusativ or Dativ"
        case .fixedOrTwoWay: "Fixed or Two-Way"
        }
    }

    var groups: Set<PrepositionCase> {
        switch self {
        case .all: Set(PrepositionCase.allCases)
        case .akkusativOrDativ: [.akkusativ, .dativ]
        case .fixedOrTwoWay: [.akkusativ, .dativ, .wechsel]
        }
    }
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
            PrepositionCaseGameView(session: session, hapticMode: haptics, pictureMode: .off, onComplete: { result in
                if result.questionCount > 0 {
                    StudyLog.shared.record(.grammar(result.questionCount), seconds: result.durationSeconds)
                }
                return Self.feedback(result)
            }, onDismiss: dismiss)
        case .multipleChoice(let category, let showHints):
            GrammarMultipleChoiceView(category: category, showHints: showHints, hapticMode: haptics,
                                      onComplete: { _, total, seconds in
                StudyLog.shared.record(.grammar(total), seconds: seconds)
            }, onDismiss: dismiss)
        case .kasusDrill(let session):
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

    static func feedback(_ result: PrepositionRoundResult) -> PrepositionRoundFeedback {
        PrepositionRoundFeedback(isPersonalBest: false, misses: result.outcomes.filter { !$0.firstTry }.map {
            .init(word: $0.word, governs: $0.governs, meaning: $0.meaning, timesMissed: 1, repeatedWrongCase: nil)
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
