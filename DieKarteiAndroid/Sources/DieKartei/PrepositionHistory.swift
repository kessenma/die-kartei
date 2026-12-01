import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The Kasus drill's history on Android, kept as iOS keeps it: one `PrepositionStatRecord` per
/// preposition or verb pair (`verb:` keys) and one `PrepositionRoundRecord` per finished round, in
/// the record store (they sync as iOS's `PrepositionStat` / `PrepositionRound` rows). A round is
/// folded in by the shared rules (`PrepositionStatFacts.fold`, `PrepositionRoundRules`), as iOS's
/// `PrepositionService.recordRound` does.
@MainActor
@Observable
final class PrepositionHistory {
    static let shared = PrepositionHistory()

    private(set) var stats: [PrepositionStatRecord] = []
    /// Newest first.
    private(set) var rounds: [PrepositionRoundRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        stats = records?.records(PrepositionStatRecord.self) ?? []
        rounds = (records?.records(PrepositionRoundRecord.self) ?? []).sorted { $0.date > $1.date }
    }

    // MARK: Reads (the hub)

    /// The rounds of one track: verb pairs file under a "Verben" topic.
    func rounds(_ track: PrepositionTrack) -> [PrepositionRoundRecord] {
        rounds.filter { VerbPrepositionService.isVerbTopic($0.topic) == (track == .verb) }
    }

    func trickyCount(_ track: PrepositionTrack) -> Int {
        stats.filter { $0.isTricky && VerbPrepositionService.isVerbStat($0.key) == (track == .verb) }.count
    }

    /// Stat keys worth re-drilling on a track (iOS `trickyStats`), for a round's tricky half.
    func trickyKeys(_ track: PrepositionTrack) -> Set<String> {
        Set(PrepositionRoundRules.tricky(stats)
            .filter { VerbPrepositionService.isVerbStat($0.key) == (track == .verb) }
            .map(\.key))
    }

    /// A pure tricky-preposition round, resolved back to bundled content (iOS
    /// `PrepositionService.trickyPrepositions`).
    func trickyPrepositions() -> [Preposition] {
        PrepositionRoundRules.tricky(stats).compactMap { PrepositionService.preposition($0.word) }
    }

    // MARK: Write: fold one finished round in

    /// iOS's `PrepositionService.recordRound`: the round and each answer's stat are saved, the
    /// round counts as grammar practice for the day, the answers given without help move the
    /// session's skill, and (with the setting on) repeat offenders go to the coach.
    func record(_ result: PrepositionRoundResult, session: PrepositionCaseSession) -> PrepositionRoundFeedback {
        guard result.questionCount > 0 else { return .empty }
        let now = Date()
        let topic = session.topic
        let isPersonalBest = PrepositionRoundRules.isPersonalBest(
            result, prior: rounds.filter { $0.topic == topic && $0.questionCount == result.questionCount })

        var byKey = Dictionary(stats.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        var touched: [String] = []
        var misses: [PrepositionRoundFeedback.RepeatMiss] = []
        var trouble: [PrepositionStatRecord] = []
        for outcome in result.outcomes {
            let key = session.statKeyPrefix + PrepositionService.key(for: outcome.word)
            var stat = byKey[key] ?? PrepositionStatRecord(key: key, word: outcome.word,
                                                          caseRaw: outcome.governs.rawValue,
                                                          meaning: outcome.meaning, lastSeenAt: now)
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { trouble.append(stat) }
            }
            byKey[key] = stat
            if !touched.contains(key) { touched.append(key) }
        }

        let round = PrepositionRoundRecord(date: now, topic: topic, questionCount: result.questionCount,
                                           firstTryCount: result.firstTryCount,
                                           durationSeconds: result.durationSeconds)
        do {
            try records?.transaction {
                try records?.put(round, now: now)
                try records?.put(touched.compactMap { byKey[$0] }, now: now)
            }
        } catch {
            logger.error("PrepositionHistory: could not save the round: \(error)")
        }

        // The streak counts the whole round; the skill only what was answered without help.
        StudyLog.shared.record(.grammar(result.questionCount), seconds: result.durationSeconds)
        let earned = result.unscaffolded
        if !earned.isEmpty {
            CoachMemory.shared.applyDrillResult(focus: GrammarFocus(rawValue: session.focusRaw) ?? .praepositionen,
                                                correct: earned.filter(\.firstTry).count, total: earned.count)
        }
        if Self.feedsCoach, !trouble.isEmpty {
            let words = trouble.sorted { $0.timesMissed > $1.timesMissed }
                .prefix(PrepositionService.coachFeedCap)
                .map { (german: $0.word, english: $0.meaning) }
            CoachMemory.shared.noteVocabEncounters(Array(words))
        }

        reload()
        misses.sort { $0.timesMissed > $1.timesMissed }
        return PrepositionRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }

    /// Settings ▸ Cards ▸ „Share tricky prepositions with the coach“ (iOS's key and default: on).
    static var feedsCoach: Bool {
        UserDefaults.standard.object(forKey: "prepositionsFeedCoach") as? Bool ?? true
    }
}

/// The Verb + Präposition review box on Android: iOS's synced singleton deck
/// (`VerbPrepositionService.deckRecord` / `cardRecord`, the same ids) in the record store, rated
/// with the shared SM-2 code. The Wiederholen screen is iOS's (`VerbPrepositionReviewView`).
@MainActor
final class VerbReviewStore: VerbReviewBox {
    static let shared = VerbReviewStore()

    private let records: RecordStore?
    private var cardsByVerb: [String: CardRecord] = [:]

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
    }

    private var stored: [CardRecord] {
        records?.records(CardRecord.self, parent: VerbPrepositionService.deckID) ?? []
    }

    /// The hub's numbers, without creating the box (a box not made yet is all new).
    func counts() -> VerbPrepositionService.BoxCounts {
        VerbPrepositionService.boxCounts(stored)
    }

    /// iOS's `fetchOrCreateDeck`: the deck on first use, topped up with any pair the bundle has
    /// gained; then the session's queue.
    func openSession() -> [String] {
        guard let records else { return [] }
        var cards = stored
        let have = Set(cards.map(\.germanWord))
        let missing = VerbPrepositionService.all().enumerated()
            .filter { !have.contains($0.element.verb) }
            .map { VerbPrepositionService.cardRecord($0.element, sortOrder: $0.offset) }
        let existingDeck = records.record(DeckRecord.self, id: VerbPrepositionService.deckID)
        if existingDeck == nil || !missing.isEmpty || existingDeck?.wordCount != cards.count + missing.count {
            var deck = existingDeck ?? VerbPrepositionService.deckRecord(wordCount: 0)
            deck.wordCount = cards.count + missing.count
            do {
                try records.transaction {
                    try records.put(deck)
                    try records.put(missing)
                }
            } catch {
                logger.error("VerbReviewStore: could not make the box: \(error)")
            }
            cards += missing
        }
        cardsByVerb = Dictionary(cards.map { ($0.germanWord, $0) }, uniquingKeysWith: { first, _ in first })
        return VerbPrepositionService.reviewQueue(cards).map(\.germanWord)
    }

    func previewIntervals(for verb: String) -> [(rating: AnkiRating, label: String)] {
        cardsByVerb[verb].map { SRSScheduling.previewIntervals(for: StudyCard($0)) } ?? []
    }

    func rate(_ verb: String, _ rating: AnkiRating) {
        guard let record = cardsByVerb[verb] else { return }
        let card = StudyCard(record)
        SRSScheduling.apply(rating: rating, to: card)
        cardsByVerb[verb] = card.record
        do {
            try records?.put(card.record)
        } catch {
            logger.error("VerbReviewStore: could not save \(verb): \(error)")
        }
    }

    func logSession(ratings: Int, seconds: Int) {
        StudyLog.shared.record(.cards(ratings), seconds: seconds)
    }

    var nextDue: Date? { cardsByVerb.values.compactMap(\.nextReviewDate).filter { $0 > Date() }.min() }

    var newLeft: Int { cardsByVerb.values.filter { VerbPrepositionService.isNew($0) }.count }
}
