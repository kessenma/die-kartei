import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The card the shared scheduler works on (`SRSScheduling`, the same SM-2 code as iOS).
@MainActor
final class StudyCard: SRSCardState {
    var record: CardRecord

    init(_ record: CardRecord) { self.record = record }

    var sortOrder: Int { record.sortOrder }
    var easeFactor: Double { get { record.easeFactor } set { record.easeFactor = newValue } }
    var interval: Int { get { record.interval } set { record.interval = newValue } }
    var repetitions: Int { get { record.repetitions } set { record.repetitions = newValue } }
    var nextReviewDate: Date? { get { record.nextReviewDate } set { record.nextReviewDate = newValue } }
    var totalReviews: Int { get { record.totalReviews } set { record.totalReviews = newValue } }
    var lapses: Int { get { record.lapses } set { record.lapses = newValue } }
    var leitnerBox: Int { get { record.leitnerBox } set { record.leitnerBox = newValue } }

    func noteReview(correct: Bool, at now: Date) {
        record.noteReview(correct: correct, at: now)
    }
}

/// A chat can review it (`DueWordReview`, shared with iOS).
extension StudyCard: ReviewableCard {
    var germanWord: String { record.germanWord }
    var article: String? { record.article }
}

/// Spaced re-encounter in a chat, as iOS's `ConversationEngine` sets it up: when the setting is on
/// and its scope covers the chat, the due cards (a deck chat's own first, then the library's) go
/// into the prompt, and a turn that uses one correctly rates it Good and saves it.
@MainActor
enum ChatReviews {
    static func make(for config: ConversationConfig, now: Date = Date()) -> DueWordReview<StudyCard>? {
        guard ChatPrefs.bool(ChatPrefs.spacedReviewKey, ChatPrefs.spacedReviewDefault),
              let records = AppDatabase.records else { return nil }
        let scope = SharedDefaults.store.string(forKey: ChatPrefs.spacedReviewScopeKey)
            .flatMap(SpacedReviewScope.init(rawValue:)) ?? .everywhere
        guard scope.applies(to: config.mode) else { return nil }
        // One StudyCard per record, so a deck card and the same card in the library are one.
        let all = records.records(CardRecord.self).map(StudyCard.init)
        let deckIDs = Set(config.deckIDs)
        let deckCards = deckIDs.isEmpty ? [] : all.filter { $0.record.deck.map(deckIDs.contains) ?? false }
        let topUp = scope.allowsLibraryWide(for: config.mode)
        let picked = DueWordReview<StudyCard>.pick(deckCards: deckCards, libraryCards: topUp ? all : [],
                                                   topUp: topUp, now: now)
        guard !picked.isEmpty else { return nil }
        return DueWordReview(pending: picked) { advanced in
            for card in advanced { StudyStore.shared.saveReviewed(card.record) }
        }
    }
}

/// The Wortschatz deck on Android, kept as iOS keeps it: one deck for A1–B1
/// (`SyncSingletonDecks.wortschatzDeckID`), one `CardRecord` per exact Goethe word with the iOS
/// card id, created the first time the word is rated. The level is only a filter over the word
/// lists. Records live in the database (`AppDatabase.records`), written through the shared sync
/// logic, so a sync transport can carry them to iOS as they are.
@MainActor
@Observable
final class StudyStore {
    static let shared = StudyStore()

    /// Reviewed cards by exact German word.
    private(set) var cards: [String: CardRecord] = [:]
    private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        guard let records else {
            logger.error("StudyStore: no database, progress won't be saved")
            return
        }
        do {
            // Progress from before the database (UserDefaults `studyProgress.v1`), once.
            let outcome = try WortschatzMigration.run(
                blob: UserDefaults.standard.data(forKey: WortschatzMigration.defaultsKey),
                into: records, deck: WortschatzRecords.deck(), card: WortschatzRecords.card(for:))
            if !outcome.alreadyDone {
                logger.info("StudyStore: moved \(outcome.cards) cards to the database, left \(outcome.dropped.count) words without a card")
            }
        } catch {
            logger.error("StudyStore: migration failed: \(error)")
        }
        for card in records.records(CardRecord.self, parent: SyncSingletonDecks.wortschatzDeckID) {
            cards[card.germanWord] = card
        }
    }

    /// The level's words that have a card on iOS (those with a translation), each once.
    private func words(for level: GoetheLevel) -> [A1Entry] {
        var seen: Set<String> = []
        return GoetheVocabService.entries(for: level).filter {
            WortschatzRecords.sortOrder[$0.word] != nil && $0.translation?.isEmpty == false
                && seen.insert($0.word).inserted
        }
    }

    /// A session as iOS builds one (`WortschatzSessionPlan`, shared): every due card, shuffled, up
    /// to the session cap, then new words in list order within today's budget and the room left.
    func plan(for level: GoetheLevel, now: Date = Date()) -> (due: [A1Entry], fresh: [A1Entry]) {
        var due: [A1Entry] = []
        var fresh: [A1Entry] = []
        for entry in words(for: level) {
            if let card = cards[entry.word] {
                if let next = card.nextReviewDate, next <= now { due.append(entry) }
            } else {
                fresh.append(entry)
            }
        }
        fresh.sort { (WortschatzRecords.sortOrder[$0.word] ?? 0) < (WortschatzRecords.sortOrder[$1.word] ?? 0) }
        return WortschatzSessionPlan.choose(due: due, fresh: fresh, newBudget: StudyLog.shared.newWordsLeftToday,
                                            sessionCap: WortschatzPrefs.sessionCap())
    }

    func session(for level: GoetheLevel, now: Date = Date()) -> [A1Entry] {
        let plan = plan(for: level, now: now)
        return plan.due + plan.fresh
    }

    /// The word's card: its record once reviewed, else a fresh one with the iOS id and content.
    private func card(for entry: A1Entry) -> CardRecord? {
        cards[entry.word] ?? WortschatzRecords.card(for: entry.word)
    }

    /// The next intervals each rating would give, for the button captions ("1d", "6d", …).
    func previews(for entry: A1Entry, level: GoetheLevel, index: Int) -> [AnkiRating: String] {
        guard let record = card(for: entry) else { return [:] }
        var out: [AnkiRating: String] = [:]
        for preview in SRSScheduling.previewIntervals(for: StudyCard(record)) { out[preview.rating] = preview.label }
        return out
    }

    func rate(_ entry: A1Entry, level: GoetheLevel, index: Int, rating: AnkiRating) {
        guard let record = card(for: entry) else { return }
        let firstRating = cards[entry.word] == nil
        let card = StudyCard(record)
        SRSScheduling.apply(rating: rating, to: card)
        cards[entry.word] = card.record
        do {
            try records?.put(card.record)
        } catch {
            logger.error("StudyStore: could not save \(entry.word): \(error)")
        }
        // As iOS: a first rating counts against today's new-word budget. (The review itself is
        // logged with its session, KartenView's StudyRound.)
        if firstRating { StudyLog.shared.recordNewWords(1) }
    }

    /// A card a chat reviewed (`ChatReviews`): saved, and kept here if it's a Wortschatz card.
    func saveReviewed(_ record: CardRecord) {
        do {
            try records?.put(record)
        } catch {
            logger.error("StudyStore: could not save the chat's review of \(record.germanWord): \(error)")
        }
        if record.deck == SyncSingletonDecks.wortschatzDeckID { cards[record.germanWord] = record }
    }

    func stats(for level: GoetheLevel, now: Date = Date()) -> (seen: Int, due: Int, total: Int) {
        let words = words(for: level)
        let mine = words.compactMap { cards[$0.word] }
        let due = mine.filter { ($0.nextReviewDate ?? now) <= now }.count
        return (mine.count, due, words.count)
    }

    /// Forget the level's words: their records go (an unreviewed Wortschatz word has none, on
    /// iOS as here). A word on two levels' lists is one card, so it's forgotten for both.
    func reset(level: GoetheLevel) {
        guard let records else { return }
        let gone = words(for: level).compactMap { cards[$0.word] }
        do {
            try records.transaction {
                for card in gone { try records.delete(card) }
            }
        } catch {
            logger.error("StudyStore: reset failed: \(error)")
            return
        }
        for card in gone { cards[card.germanWord] = nil }
    }
}
