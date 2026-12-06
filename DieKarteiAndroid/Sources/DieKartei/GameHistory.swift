import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The der/die/das game's history on Android, kept as iOS keeps it: one `ArticleWordStatRecord`
/// per noun and one `ArticleRoundRecord` per finished round, in the record store (they sync as
/// iOS's `ArticleWordStat` / `ArticleRound` rows). A round is folded in by the shared rules
/// (`ArticleWordStatFacts.fold`, `ArticleRoundRules`), as iOS's `ArticleGameService.recordRound`
/// does.
@MainActor
@Observable
final class ArticleHistory {
    static let shared = ArticleHistory()

    private(set) var stats: [ArticleWordStatRecord] = []
    /// Newest first.
    private(set) var rounds: [ArticleRoundRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        stats = records?.records(ArticleWordStatRecord.self) ?? []
        rounds = (records?.records(ArticleRoundRecord.self) ?? []).sorted { $0.date > $1.date }
    }

    var trickyCount: Int { stats.filter(\.isTricky).count }

    /// Noun keys worth re-drilling (iOS `trickyWords`), for a round's tricky half.
    var trickyKeys: Set<String> { Set(ArticleRoundRules.tricky(stats).map(\.key)) }

    /// A pure tricky-noun round (iOS `trickyQuestions`).
    var trickyQuestions: [ArticleQuestion] { ArticleRoundRules.trickyQuestions(stats) }

    /// The tricky nouns' keys (`ArticleGameService.key`), for the Wortschatz word list's Tricky
    /// filter (iOS joins a word to its stat by that key).
    var trickyWordKeys: Set<String> { Set(stats.filter(\.isTricky).map(\.key)) }

    /// iOS's `ArticleGameService.recordRound`: the round and each noun's stat are saved, the round
    /// counts as grammar practice for the day and moves the Artikel skill, and (with the setting
    /// on) repeat offenders go to the coach.
    func record(_ result: ArticleRoundResult, topic: String) -> ArticleRoundFeedback {
        guard result.questionCount > 0 else { return .empty }
        let now = Date()
        let isPersonalBest = ArticleRoundRules.isPersonalBest(
            result, prior: rounds.filter { $0.topic == topic && $0.questionCount == result.questionCount })

        var byKey = Dictionary(stats.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        var touched: [String] = []
        var misses: [ArticleRoundFeedback.RepeatMiss] = []
        var trouble: [ArticleWordStatRecord] = []
        for outcome in result.outcomes {
            let key = ArticleGameService.key(for: outcome.noun)
            var stat = byKey[key] ?? ArticleWordStatRecord(key: key, noun: outcome.noun,
                                                           articleRaw: outcome.article.rawValue,
                                                           english: outcome.english, lastSeenAt: now)
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { trouble.append(stat) }
            }
            byKey[key] = stat
            if !touched.contains(key) { touched.append(key) }
        }

        let round = ArticleRoundRecord(date: now, topic: topic, questionCount: result.questionCount,
                                       firstTryCount: result.firstTryCount, durationSeconds: result.durationSeconds)
        do {
            try records?.transaction {
                try records?.put(round, now: now)
                try records?.put(touched.compactMap { byKey[$0] }, now: now)
            }
        } catch {
            logger.error("ArticleHistory: could not save the round: \(error)")
        }

        StudyLog.shared.record(.grammar(result.questionCount), seconds: result.durationSeconds)
        CoachMemory.shared.applyDrillResult(focus: .artikel, correct: result.firstTryCount, total: result.questionCount)
        if GamePrefs.articleFeedsCoach, !trouble.isEmpty {
            let words = trouble.sorted { $0.timesMissed > $1.timesMissed }
                .prefix(ArticleGameService.coachFeedCap)
                .map { (german: $0.displayGerman, english: $0.english) }
            CoachMemory.shared.noteVocabEncounters(Array(words))
        }

        reload()
        misses.sort { $0.timesMissed > $1.timesMissed }
        return ArticleRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }
}

/// Card Matching's history on Android, kept as iOS keeps it: one `MatchingPairStatRecord` per
/// pair and one `MatchingRoundRecord` per finished round (iOS's `MatchingPairStat` /
/// `MatchingRound` rows), folded in by the shared rules (`MatchingPairStatFacts.fold`,
/// `MatchingRoundRules`), as iOS's `MatchingStatsService.recordRound` does. A round also goes on
/// its deck as a result row, as iOS's `DeckStore.saveQuizResult` puts it.
@MainActor
@Observable
final class MatchingHistory {
    static let shared = MatchingHistory()

    private(set) var stats: [MatchingPairStatRecord] = []
    /// Newest first.
    private(set) var rounds: [MatchingRoundRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        stats = records?.records(MatchingPairStatRecord.self) ?? []
        rounds = (records?.records(MatchingRoundRecord.self) ?? []).sorted { $0.date > $1.date }
    }

    var trickyCount: Int { stats.filter(\.isTricky).count }

    /// The tricky pairs, most-missed first (the Tricky Pairs list).
    var tricky: [MatchingPairStatRecord] { MatchingRoundRules.tricky(stats) }

    /// The headwords (`ArticleGameService.key` of the German side) with a tricky pair, for the
    /// Wortschatz word list's Tricky filter (on iOS the trickiest pair of a headword wins).
    var trickyWordKeys: Set<String> {
        Set(stats.filter(\.isTricky).map { ArticleGameService.key(for: $0.german) })
    }

    // MARK: Rounds

    /// A Goethe level's round, its result filed on the level's stats deck as on iOS.
    func goetheSession(_ level: GoetheLevel) -> MatchingSession {
        MatchingSession.goethe(level: level, deckID: goetheStatsDeck(MatchingSession.goetheTopic(level)),
                               maxPairs: GamePrefs.matchingPairCount, trickyKeys: trickyKeys)
    }

    /// A round on one of the learner's decks.
    func deckSession(_ deck: DeckRecord) -> MatchingSession {
        MatchingSession.deck(MatchingSession.vocabCards(DeckLibrary.shared.cards(of: deck)), topic: deck.topic,
                             deckID: deck.id, generatorRaw: deck.generatorRaw,
                             maxPairs: GamePrefs.matchingPairCount, trickyKeys: trickyKeys)
    }

    var trickyKeys: Set<String>? {
        GamePrefs.matchingTrickyFirst ? Set(tricky.map(\.key)) : nil
    }

    /// iOS's `DeckStore.fetchOrCreateGoetheStatsDeck`: the level's stats deck, made on first use.
    func goetheStatsDeck(_ topic: String) -> UUID? {
        guard let records else { return nil }
        let deck = DeckRecord.goetheStats(topic: topic)
        if records.record(DeckRecord.self, id: deck.id) == nil {
            do {
                try records.put(deck)
            } catch {
                logger.error("MatchingHistory: could not make the stats deck: \(error)")
                return nil
            }
        }
        return deck.id
    }

    // MARK: Write: fold one finished round in

    /// What iOS's ContentView does with a finished round: the result on its deck and the cards and
    /// time in today's log (`saveQuizResult`), then the pair history, the round and the coach
    /// hand-off (`MatchingStatsService.recordRound`).
    func record(_ result: MatchingRoundResult, session: MatchingSession) -> MatchingRoundFeedback {
        StudyLog.shared.record(.cards(result.pairCount), seconds: result.durationSeconds)
        if let deckID = session.deckID {
            DeckLibrary.shared.saveResult(.cardSession(
                deck: deckID, correct: result.firstTryCount, total: result.pairCount, missed: [],
                seconds: result.durationSeconds, mode: .default, ankiRatings: nil, subDeckLabel: session.subDeckLabel))
        }

        guard result.pairCount > 0 else { return .empty }
        let now = Date()
        let topic = session.topic
        let isPersonalBest = MatchingRoundRules.isPersonalBest(
            result, prior: rounds.filter { $0.topic == topic && $0.pairCount == result.pairCount })

        var byKey = Dictionary(stats.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        var touched: [String] = []
        var misses: [MatchingRoundFeedback.RepeatMiss] = []
        var trouble: [MatchingPairStatRecord] = []
        for outcome in result.outcomes {
            let key = MatchingStatsService.pairKey(german: outcome.german, english: outcome.english)
            var stat = byKey[key] ?? MatchingPairStatRecord(key: key, german: outcome.german, article: outcome.article,
                                                            english: outcome.english, lastSeenAt: now)
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { trouble.append(stat) }
            }
            byKey[key] = stat
            if !touched.contains(key) { touched.append(key) }
        }

        let round = MatchingRoundRecord(date: now, topic: topic, pairCount: result.pairCount,
                                        firstTryCount: result.firstTryCount, durationSeconds: result.durationSeconds)
        do {
            try records?.transaction {
                try records?.put(round, now: now)
                try records?.put(touched.compactMap { byKey[$0] }, now: now)
            }
        } catch {
            logger.error("MatchingHistory: could not save the round: \(error)")
        }

        if GamePrefs.matchingFeedsCoach, !trouble.isEmpty {
            let words = trouble.sorted { $0.timesMissed > $1.timesMissed }
                .prefix(MatchingStatsService.coachFeedCap)
                .map { (german: $0.displayGerman, english: $0.english) }
            CoachMemory.shared.noteVocabEncounters(Array(words))
        }

        reload()
        misses.sort { $0.timesMissed > $1.timesMissed }
        return MatchingRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }

    // MARK: Manage

    /// Drop one pair's history (swipe on the Tricky Pairs list).
    func forget(_ key: String) {
        guard let stat = stats.first(where: { $0.key == key }) else { return }
        do {
            try records?.delete(stat)
        } catch {
            logger.error("MatchingHistory: could not forget \(key): \(error)")
        }
        reload()
    }

    /// Wipe all matching history: pair stats and round records (iOS `MatchingStatsService.reset`).
    func reset() {
        do {
            try records?.transaction {
                for stat in stats { try records?.delete(stat) }
                for round in rounds { try records?.delete(round) }
            }
        } catch {
            logger.error("MatchingHistory: could not reset: \(error)")
        }
        reload()
    }
}

/// The games' settings, under iOS's keys and defaults (Settings ▸ Cards on iOS, Settings ▸
/// Flashcards on Android).
enum GamePrefs {
    static let matchingPairCountKey = "matchingPairCount"
    static let matchingTrickyFirstKey = "matchingTrickyFirst"
    static let matchingFeedsCoachKey = "matchingFeedsCoach"
    static let articleFeedsCoachKey = "articleFeedsCoach"
    static let matchingPairCountOptions = [6, 8, 10, 12]

    /// Pairs per round, one of 6/8/10/12 (8 otherwise), as iOS's `MLXModelManager` reads it.
    static var matchingPairCount: Int {
        let stored = UserDefaults.standard.integer(forKey: matchingPairCountKey)
        return matchingPairCountOptions.contains(stored) ? stored : 8
    }
    static var matchingTrickyFirst: Bool { UserDefaults.standard.object(forKey: matchingTrickyFirstKey) as? Bool ?? true }
    static var matchingFeedsCoach: Bool { UserDefaults.standard.object(forKey: matchingFeedsCoachKey) as? Bool ?? true }
    static var articleFeedsCoach: Bool { UserDefaults.standard.object(forKey: articleFeedsCoachKey) as? Bool ?? true }
}
