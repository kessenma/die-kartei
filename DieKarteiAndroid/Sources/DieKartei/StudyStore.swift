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

    // MARK: The box, as the hub reads it (iOS `WortschatzHubView` / `DeckStore`)

    /// Every Goethe word iOS gives a card (one with a translation), fresh, in introduction order.
    private static let freshBox: [CardRecord] = GoetheVocabService.orderedWords.enumerated()
        .compactMap { WortschatzRecords.card(for: $0.element, sortOrder: $0.offset) }

    /// The box as iOS's Wortschatz deck holds it: one card per word, its saved record once rated.
    var box: [CardRecord] { Self.freshBox.map { cards[$0.germanWord] ?? $0 } }

    /// Leitner's session number: the results saved on the Wortschatz deck (iOS `quizResults.count`).
    var leitnerSession: Int {
        records?.records(QuizResultRecord.self, parent: SyncSingletonDecks.wortschatzDeckID).count ?? 0
    }

    /// A Wortschatz session as iOS's `DeckStore.wortschatzSession` builds it: the reviews due in
    /// scope under the study style (shuffled), then never-seen words in list order within the
    /// budget and the session cap (`WortschatzSessionPlan`). Nil when there is nothing to study.
    func session(scope: WortschatzScope, style: FlashcardStyle, newBudget: Int, sessionCap: Int,
                 now: Date = Date()) -> (cards: [CardRecord], due: Int, fresh: Int)? {
        let style = style == .default ? .anki : style
        let session = leitnerSession
        let inScope = box.filter { WortschatzService.inScope($0, scope) }
        let (due, fresh) = WortschatzSessionPlan.choose(
            due: inScope.filter { WortschatzService.isDue($0, style: style, leitnerSession: session, now: now) },
            fresh: inScope.filter { WortschatzService.isNew($0) }.sorted { $0.sortOrder < $1.sortOrder },
            newBudget: newBudget, sessionCap: sessionCap)
        guard !due.isEmpty || !fresh.isEmpty else { return nil }
        return (due + fresh, due.count, fresh.count)
    }

    /// The cards of a paused session, from its saved word order (iOS `DeckStore.resumeSession`);
    /// nil if a word has since gone.
    func cards(forWords words: [String]) -> [CardRecord]? {
        let found = words.compactMap(card(forWord:))
        return found.count == words.count && !found.isEmpty ? found : nil
    }

    private func card(forWord word: String) -> CardRecord? {
        cards[word] ?? WortschatzRecords.card(for: word)
    }

    // MARK: Per level (Settings ▸ Flashcards)

    /// The level's words that have a card on iOS (those with a translation), each once.
    private func words(for level: GoetheLevel) -> [A1Entry] {
        var seen: Set<String> = []
        return GoetheVocabService.entries(for: level).filter {
            WortschatzRecords.sortOrder[$0.word] != nil && $0.translation?.isEmpty == false
                && seen.insert($0.word).inserted
        }
    }

    /// Schedule a Wortschatz card with the shared SM-2 code and save it.
    func rate(_ record: CardRecord, _ rating: AnkiRating) -> CardRecord {
        save(record) { SRSScheduling.apply(rating: rating, to: $0) }
    }

    /// A Leitner answer moves the card's box (iOS `LeitnerService.markCorrect` / `markWrong`).
    func leitner(_ record: CardRecord, correct: Bool) -> CardRecord {
        save(record) { correct ? SRSScheduling.leitnerCorrect($0) : SRSScheduling.leitnerWrong($0) }
    }

    private func save(_ record: CardRecord, _ answer: (StudyCard) -> Void) -> CardRecord {
        // As iOS: a first rating counts against today's new-word budget. (The review itself is
        // logged with its session, CardPlayerView.)
        let firstRating = record.totalReviews == 0
        let card = StudyCard(record)
        answer(card)
        cards[record.germanWord] = card.record
        do {
            try records?.put(card.record)
        } catch {
            logger.error("StudyStore: could not save \(record.germanWord): \(error)")
        }
        if firstRating { StudyLog.shared.recordNewWords(1) }
        return card.record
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

    /// Words of the level seen, due (Anki) and in all, for the level's Reset row.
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
