import Foundation
import Observation
import SkipFuse
import GermanVoice
@testable import DieKarteiCore
@testable import KarteiStore

/// The learner's own decks on Android: decks that arrive as `.kartei` files (from the iPhone or
/// another phone), kept as `DeckRecord`/`CardRecord` the way iOS keeps `SavedDeck`/`SavedCard`, so
/// a sync can carry them as they are. What a file becomes, what a session scores and what a result
/// row holds are the shared rules (`DeckTransferRecords`, `AnkiRound`, `QuizResultRecord`).
@MainActor
@Observable
final class DeckLibrary {
    static let shared = DeckLibrary()

    /// The Library's decks, newest first (iOS: `isBrowsableContent`, by `createdAt`).
    private(set) var decks: [DeckRecord] = []
    /// A file waiting for the learner's choice (the import sheet).
    var pending: PendingImport?
    /// Why the last file couldn't be taken in.
    var problem: String?
    private let records: RecordStore?

    struct PendingImport: Identifiable {
        let id = UUID()
        let envelope: DeckTransferEnvelope
        /// The deck already here with the file's id.
        let existing: DeckRecord?
    }

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        decks = (records?.records(DeckRecord.self) ?? [])
            .filter { DeckKind(generatorRaw: $0.generatorRaw).isBrowsableContent }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func cards(of deck: DeckRecord) -> [CardRecord] {
        (records?.records(CardRecord.self, parent: deck.id) ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    /// The kind of deck a card is filed under (a practice set mixes several), for the Schreiben
    /// face's example trust (`ExampleTrust.of`). Wortschatz cards are Goethe's.
    func deckKind(of card: CardRecord) -> DeckKind? {
        guard let id = card.deck else { return nil }
        if id == SyncSingletonDecks.wortschatzDeckID { return .goetheSRS }
        return records?.record(DeckRecord.self, id: id).map { DeckKind(generatorRaw: $0.generatorRaw) }
    }

    func results(of deck: DeckRecord) -> [QuizResultRecord] {
        (records?.records(QuizResultRecord.self, parent: deck.id) ?? []).sorted { $0.date > $1.date }
    }

    func dueCount(of deck: DeckRecord, now: Date = Date()) -> Int {
        cards(of: deck).filter { AnkiSessionRules.isDue(nextReviewDate: $0.nextReviewDate, now: now) }.count
    }

    // MARK: Files

    /// A file handed to the app (another app's "open with", or the picker): read and checked,
    /// then waiting in `pending` for the learner.
    func open(_ url: URL) {
        guard let data = DeckFiles.shared.read(url.absoluteString) else {
            problem = DeckTransferFailure.unreadable.errorDescription
            return
        }
        open(data)
    }

    func open(_ data: Data) {
        do {
            let envelope = try DeckTransferFormat.decode(data)
            let existing = UUID(uuidString: envelope.deck.id).flatMap { records?.record(DeckRecord.self, id: $0) }
            problem = nil
            pending = PendingImport(envelope: envelope, existing: existing)
        } catch {
            logger.warning("DeckLibrary: not taken in (\(data.count) bytes): \(error) \(DeckTransferFormat.lastDecodingError ?? "")")
            problem = (error as? DeckTransferFailure)?.errorDescription ?? DeckTransferFailure.notADeck.errorDescription
        }
    }

    /// Take the pending file in (iOS `DeckImporter.insert`): replacing drops the copy here first.
    @discardableResult
    func importPending(_ mode: DeckTransferRecords.Mode) -> DeckRecord? {
        guard let pending, let records else { return nil }
        self.pending = nil
        let made = DeckTransferRecords.records(from: pending.envelope, mode: mode)
        do {
            try records.transaction {
                if mode == .replace, let existing = pending.existing {
                    try records.delete(existing)
                }
                try records.put(made.deck)
                try records.put(made.cards)
            }
        } catch {
            logger.error("DeckLibrary: import failed: \(error)")
            problem = "The deck couldn't be saved."
            return nil
        }
        logger.info("DeckLibrary: imported '\(made.deck.topic)' with \(made.cards.count) cards (\(mode == .replace ? "replace" : "keep both"))")
        reload()
        return made.deck
    }

    /// Send a deck as a `.kartei` file (iOS: the Library's Share).
    func share(_ deck: DeckRecord) {
        let app = DeckTransferEnvelope.App(name: "Die Kartei", version: nil, build: nil)
        guard let envelope = DeckTransferRecords.envelope(deck: deck, cards: cards(of: deck), app: app),
              let data = try? DeckTransferFormat.encode(envelope) else { return }
        if !DeckFiles.shared.share(data, fileName: DeckTransferFormat.fileName(topic: deck.topic), title: deck.topic) {
            problem = "The deck couldn't be shared."
        }
    }

    /// A deck and everything on it (its cards and results go with it).
    func delete(_ deck: DeckRecord) {
        do {
            try records?.delete(deck)
        } catch {
            logger.error("DeckLibrary: delete failed: \(error)")
        }
        reload()
    }

    // MARK: Phrases

    /// Phrases into one of the learner's decks (iOS `PhraseToDeckSheet`); the summary line.
    func addPhrases(_ phrases: [PhraseCards.Phrase], to deck: DeckRecord) -> String {
        let existing = cards(of: deck)
        let made = PhraseCards.merge(phrases, intoDeckWith: existing.map(\.germanWord),
                                     lastOrder: existing.map(\.sortOrder).max())
        var deck = deck
        deck.wordCount = existing.count + made.count
        do {
            try records?.transaction {
                try records?.put(made.map { PhraseCards.record($0, deck: deck.id) })
                try records?.put(deck)
            }
        } catch {
            logger.error("DeckLibrary: phrases not added: \(error)")
        }
        reload()
        return PhraseCards.addedSummary(made.count, deck: deck.topic)
    }

    /// A new "Sätze" deck from phrases; the summary line.
    func newPhraseDeck(_ phrases: [PhraseCards.Phrase], name: String) -> String {
        let made = PhraseCards.newDeckRecords(phrases, name: name)
        do {
            try records?.transaction {
                try records?.put(made.deck)
                try records?.put(made.cards)
            }
        } catch {
            logger.error("DeckLibrary: phrase deck not saved: \(error)")
        }
        reload()
        return PhraseCards.createdSummary(made.cards.count, deck: made.deck.topic)
    }

    /// Stammtisch's listener phrases (or any) into the one Phrasen deck, made when it's missing
    /// (iOS `PhraseDeckStore`: the same id on every device, generator "phrase").
    func addToPhraseDeck(_ phrases: [(german: String, english: String)]) {
        guard let records else { return }
        let id = SyncSingletonDecks.deckID(generatorRaw: PhraseCards.generator, topic: Self.phraseDeckTopic)
        var deck = records.record(DeckRecord.self, id: id)
            ?? DeckRecord(id: id, topic: Self.phraseDeckTopic, generatorRaw: PhraseCards.generator)
        if deck.wordCount == 0 {
            deck.includeExamples = false
            deck.includeGender = false
        }
        let existing = records.records(CardRecord.self, parent: id)
        let words = phrases.map { ReviewWord(german: $0.german, english: $0.english, selected: true) }
        let made = ChatReviewDeck.cards(words, mergingInto: existing.map(\.germanWord),
                                        lastOrder: existing.map(\.sortOrder).max())
        deck.wordCount = existing.count + made.count
        do {
            try records.transaction {
                try records.put(deck)
                try records.put(made.map { ChatReviewDeck.record($0, deck: id) })
            }
        } catch {
            logger.error("DeckLibrary: phrases not added to Phrasen: \(error)")
        }
        reload()
    }

    /// iOS's `PhraseDeckStore.topic`.
    static let phraseDeckTopic = "Phrasen"

    /// A word missed in a Diktat, with the sentence it was heard in, into the one Hören deck (iOS
    /// `HoerenDeckStore.save` + `DeckCardAdder.add`: the same id on every device, generator
    /// "hoeren", examples and gender shown). False when the deck already has the word.
    @discardableResult
    func addToHoerenDeck(german: String, english: String, sentence: String) -> Bool {
        guard let records else { return false }
        let id = SyncSingletonDecks.deckID(generatorRaw: Self.hoerenDeckGenerator, topic: Self.hoerenDeckTopic)
        var deck = records.record(DeckRecord.self, id: id) ?? {
            var made = DeckRecord(id: id, topic: Self.hoerenDeckTopic, generatorRaw: Self.hoerenDeckGenerator)
            made.includeExamples = true
            made.includeGender = true
            return made
        }()
        let existing = records.records(CardRecord.self, parent: id)
        let key = CardKind.matchKey(german)
        guard !key.isEmpty, !existing.contains(where: { CardKind.matchKey($0.germanWord) == key }) else { return false }
        let split = CardKind.split(german)
        var card = CardRecord(deck: id, germanWord: split.word, englishTranslation: english,
                              sortOrder: (existing.map(\.sortOrder).max() ?? -1) + 1)
        card.wordType = split.wordType
        card.article = split.article
        card.exampleSentence = sentence
        deck.wordCount = existing.count + 1
        do {
            try records.transaction {
                try records.put(deck)
                try records.put(card)
            }
        } catch {
            logger.error("DeckLibrary: word not added to Hören: \(error)")
            return false
        }
        reload()
        return true
    }

    /// iOS's `HoerenDeckStore.generatorRaw` and `.topic`.
    static let hoerenDeckGenerator = "hoeren"
    static let hoerenDeckTopic = "Hören"

    // MARK: Studying

    /// Schedule one card with the shared SM-2 code, as iOS's Anki mode does.
    func rate(_ card: CardRecord, _ rating: AnkiRating) -> CardRecord {
        let study = StudyCard(card)
        SRSScheduling.apply(rating: rating, to: study)
        save(study.record)
        return study.record
    }

    /// A Leitner answer moves the card's box (iOS `LeitnerService.markCorrect` / `markWrong`).
    func leitner(_ card: CardRecord, correct: Bool) -> CardRecord {
        let study = StudyCard(card)
        if correct { SRSScheduling.leitnerCorrect(study) } else { SRSScheduling.leitnerWrong(study) }
        save(study.record)
        return study.record
    }

    /// A Default-mode answer stamps the card's last-answer fields only (iOS `noteReview(correct:)`).
    func note(_ card: CardRecord, knewIt: Bool) {
        var card = card
        card.noteReview(correct: knewIt, at: Date())
        save(card)
    }

    /// A finished session's result row, on the deck it was studied on.
    func saveResult(_ result: QuizResultRecord) {
        do {
            try records?.put(result)
        } catch {
            logger.error("DeckLibrary: result not saved: \(error)")
        }
    }

    private func save(_ card: CardRecord) {
        do {
            try records?.put(card)
        } catch {
            logger.error("DeckLibrary: card not saved: \(error)")
        }
    }
}

/// The report's deck builder (shared `ReviewDeckView`) on the Library's decks.
extension DeckLibrary: ReviewDeckStore {
    /// Read from the store, not `decks`: refreshing `decks` here would redraw whatever shows them.
    func reviewDeckChoices() -> [ChatDeckChoice] {
        (records?.records(DeckRecord.self) ?? [])
            .filter { DeckKind(generatorRaw: $0.generatorRaw).isBrowsableContent }
            .sorted { $0.createdAt > $1.createdAt }
            .map { ChatDeckChoice(id: $0.id, topic: $0.topic, wordCount: cards(of: $0).count) }
    }

    /// Every deck's cards, newest deck first, as iOS reads its decks.
    func reviewDeckTranslations() -> [String: String] {
        let all = (records?.records(DeckRecord.self) ?? []).sorted { $0.createdAt > $1.createdAt }
        var dict: [String: String] = [:]
        for deck in all {
            for card in cards(of: deck) where dict[card.germanWord.lowercased()] == nil {
                dict[card.germanWord.lowercased()] = card.englishTranslation
            }
        }
        return dict
    }

    func addCards(_ words: [ReviewWord], toDeck id: UUID) -> (added: Int, topic: String)? {
        guard let records, var deck = records.record(DeckRecord.self, id: id) else { return nil }
        let existing = cards(of: deck)
        let made = ChatReviewDeck.cards(words, mergingInto: existing.map(\.germanWord),
                                        lastOrder: existing.map(\.sortOrder).max())
        deck.wordCount = existing.count + made.count
        do {
            try records.transaction {
                try records.put(made.map { ChatReviewDeck.record($0, deck: id) })
                try records.put(deck)
            }
        } catch {
            logger.error("DeckLibrary: chat words not added: \(error)")
        }
        reload()
        return (made.count, deck.topic)
    }

    func createDeck(named topic: String, words: [ReviewWord], generator: String) -> (count: Int, topic: String) {
        let made = ChatReviewDeck.newDeckRecords(words, name: topic, generator: generator)
        do {
            try records?.transaction {
                try records?.put(made.deck)
                try records?.put(made.cards)
            }
        } catch {
            logger.error("DeckLibrary: chat deck not saved: \(error)")
        }
        reload()
        return (made.cards.count, made.deck.topic)
    }

    // MARK: Debug seeding (Settings ▸ Developer; Android has no launch arguments)

    /// „[debug] Bewerbung“, iOS's `-scorer.debugOpen` deck (`ScorerDebugSeeder`): a document deck,
    /// so its sentences are the teacher's (scored), with „beginnen“ in a gap sentence and three
    /// phrase cards for the gap face. Replaces an earlier copy. The emulator's; never Kyle's phone.
    func seedScorerDebugDeck() {
        let topic = "[debug] Bewerbung"
        let rows: [(de: String, en: String, article: String?, type: String, example: String?)] = [
            ("beginnen", "to begin, to start", nil, "verb", "Der Kurs soll um neun Uhr beginnen."),
            // Android's additions: the other way round (the card wants anfangen, „beginnen“ is the
            // likely other word), and a phrase whose other prepositions may fit (über).
            ("anfangen", "to begin, to start", nil, "verb", "Der Film soll um acht Uhr anfangen."),
            ("sich freuen auf", "to look forward to", nil, CardKind.phrase, nil),
            ("Erfahrung mit Git", "experience with Git", nil, CardKind.phrase, nil),
            ("eine Störung beheben", "to fix a fault", nil, CardKind.phrase, nil),
            ("Lebenslauf", "CV, résumé", "der", "noun", nil),
            ("sich bewerben um", "to apply for", nil, CardKind.phrase, nil),
            ("Bewerbung", "application", "die", "noun", "Ich schicke die Bewerbung heute ab."),
        ]
        for old in decks where old.topic == topic { delete(old) }
        let id = UUID()
        var deck = DeckRecord(id: id, topic: topic, generatorRaw: "document", createdAt: Date())
        deck.wordCount = rows.count
        deck.includeExamples = true
        let cards = rows.enumerated().map { index, row in
            var card = CardRecord(id: UUID(), deck: id, germanWord: row.de, englishTranslation: row.en, sortOrder: index)
            card.wordType = row.type
            card.article = row.article
            card.exampleSentence = row.example
            return card
        }
        do {
            try records?.transaction {
                try records?.put(deck)
                try records?.put(cards)
            }
        } catch {
            logger.error("DeckLibrary: debug deck not saved: \(error)")
        }
        reload()
    }
}
