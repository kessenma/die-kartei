@testable import DieKarteiCore
import SwiftUI

/// A full-screen drill, as iOS's `ActivityRouter` launches them (`.articleGame`, `.matching`,
/// `.prepositionCase`, `.grammarMultipleChoice`, `.grammarDrill`): iOS's own game views (linked
/// into SharedViews), and what Android does with a finished round.
enum GrammarLaunch: Identifiable {
    case articleGame(ArticleGameSession)
    /// A Card Matching round (iOS's `MatchingGameView`).
    case matching(MatchingSession)
    case prepositionCase(PrepositionCaseSession)
    case multipleChoice(GrammarCategory, showHints: Bool)
    /// A Kasus drill on iOS's drill shell (`KasusDrillKind.makeView`): the Schnellrunde, Bau das
    /// Wort, Rollen …
    case grammarDrill(GrammarDrillSession)
    /// A Kasus story on iOS's player (`KasusStoryView`): Lesen → Markieren → Endungen → Ergebnis.
    case kasusStory(KasusSession)
    /// A Galgenmännchen round (iOS's `HangmanPlayView`), started from its setup screen.
    case hangman(HangmanSession)
    /// A Popper or Runner round (iOS's `VocabGamePlayView`), started from its setup screen.
    case vocabGame(VocabGameSession)

    /// As iOS's `Activity.id`.
    var id: String {
        switch self {
        case .articleGame(let session): "articleGame-\(session.id.uuidString)"
        case .matching(let session): "matching-\(session.id.uuidString)"
        case .prepositionCase(let session): "prepositionCase-\(session.id.uuidString)"
        case .multipleChoice(let category, _): "grammarMC-\(category.id)"
        case .grammarDrill(let session): "grammarDrill-\(session.id.uuidString)"
        case .kasusStory(let session): "kasusStory-\(session.id.uuidString)"
        case .hangman(let session): "hangman-\(session.id.uuidString)"
        case .vocabGame(let session): "vocabGame-\(session.id.uuidString)"
        }
    }

    /// A der/die/das round from the Goethe list, as iOS's `GrammarRoute.articleActivity`: its
    /// round-size and „Bring back tricky nouns“ settings (the tricky ones from `ArticleHistory`).
    @MainActor
    static func articleRound(level: GoetheLevel) -> GrammarLaunch? {
        articleRound(topic: "Goethe \(level.rawValue)", pool: ArticleGameService.goetheQuestions(level: level))
    }

    /// A der/die/das round from any pool, with the setup screen's settings; `trickyBias: false`
    /// for pools that are tricky nouns already (iOS `ArticleGameSetupView.launch`).
    @MainActor
    static func articleRound(topic: String, pool: [ArticleQuestion], trickyBias: Bool? = nil) -> GrammarLaunch? {
        let prefs = ArticlePrefs()
        return ArticleGameService.session(
            topic: topic, pool: pool, count: prefs.questionCount,
            trickyKeys: (trickyBias ?? prefs.trickyFirst) ? ArticleHistory.shared.trickyKeys : nil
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

/// The der/die/das setup screen's round settings, under iOS's keys and defaults.
struct ArticlePrefs {
    var questionCount: Int { UserDefaults.standard.object(forKey: "articleGame.questionCount") as? Int ?? 10 }
    var trickyFirst: Bool { UserDefaults.standard.object(forKey: "articleGame.trickyFirst") as? Bool ?? true }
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
    /// iOS's Pictures option (Präpositionen ▸ Options), the same key.
    @AppStorage(PrepositionPictureMode.defaultsKey) var pictureMode: PrepositionPictureMode = .on

    var haptics: HapticFeedbackMode { HapticFeedbackMode(rawValue: hapticRaw) ?? .all }

    var body: some View {
        switch launch {
        case .articleGame(let session):
            // Streak, skill, per-noun history and the coach hand-off, as iOS's recordRound.
            ArticleGameView(session: session, hapticMode: haptics, onComplete: { result in
                ArticleHistory.shared.record(result, topic: session.topic)
            }, onDismiss: dismiss)
        case .matching(let session):
            // The deck's result and today's cards, then the pair history, as iOS's ContentView.
            MatchingGameView(session: session, hapticMode: haptics, onComplete: { result in
                MatchingHistory.shared.record(result, session: session)
            }, onDismiss: dismiss)
        case .prepositionCase(let session):
            // Streak, skill, per-word history and the coach hand-off, as iOS's recordRound.
            PrepositionCaseGameView(session: session, hapticMode: haptics, pictureMode: pictureMode, onComplete: { result in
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
        case .kasusStory(let session):
            // Each scored round (Markieren, Endungen) once, as iOS's ContentView hands it to
            // KasusService.recordRound; Lösung zeigen afterwards flags the same round.
            KasusStoryView(session: session, hapticMode: haptics, germanLevel: LearnerSettings.shared.germanLevel,
                           onComplete: { result in
                KasusRounds.shared.record(result)
            }, onAnswersShown: { roundID in
                KasusRounds.shared.markAnswersShown(roundID: roundID)
            }, onDismiss: dismiss)
        case .hangman(let session):
            // The day's games time and the missed words, as iOS's SpieleScoringService.
            HangmanPlayView(session: session, hapticMode: haptics, onFinish: { result in
                SpieleScoring.record(result)
            }, onDismiss: dismiss)
        case .vocabGame(let session):
            // Popper and Runner: the day's games time and the missed words, as iOS's
            // SpieleScoringService; never the review schedule.
            VocabGamePlayView(session: session, hapticMode: haptics, onFinish: { result in
                SpieleScoring.record(result)
            }, onDismiss: dismiss)
        }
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
