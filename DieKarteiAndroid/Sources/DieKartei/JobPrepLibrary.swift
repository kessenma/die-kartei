import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// Job prep on the record store: iOS's `JobPosting`, `JobDeckStore`, `JobVocabSaver`,
/// `ResumeStore` and `ResumeDeckStore`. Postings sync as iOS's do (`JobPostingRecord`); the
/// résumé stays on the phone (`ResumeRecord`, never uploaded), as iOS keeps it off iCloud.
@MainActor
@Observable
final class JobPrepLibrary {
    static let shared = JobPrepLibrary()

    /// The one worked on last first (iOS's hub query).
    private(set) var postings: [JobPostingRecord] = []
    /// The newest résumé (iOS `ResumeStore.current`).
    private(set) var resume: ResumeRecord?
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        postings = (records?.records(JobPostingRecord.self) ?? []).sorted { $0.updatedAt > $1.updatedAt }
        resume = (records?.records(ResumeRecord.self) ?? []).max { $0.updatedAt < $1.updatedAt }
    }

    func posting(_ id: UUID?) -> JobPostingRecord? { id.flatMap { id in postings.first { $0.id == id } } }

    // MARK: Postings

    /// iOS's import `save(_:)` for pasted text: the title capped (\"Job posting\" when blank), the
    /// details trimmed and capped as the interview's are.
    @discardableResult
    func addPasted(title: String, company: String, location: String, text: String) -> JobPostingRecord? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var posting = JobPostingRecord(title: cleanTitle.isEmpty ? "Job posting" : String(cleanTitle.prefix(ConversationConfig.jobTitleCap)),
                                       text: text, sourceKindRaw: JobPostingSourceKind.paste.rawValue)
        posting.company = ConversationConfig.jobDetail(company)
        posting.location = ConversationConfig.jobDetail(location)
        guard put(posting) else { return nil }
        return posting
    }

    @discardableResult
    func save(_ posting: JobPostingRecord) -> Bool { put(posting) }

    /// The deck stays: it's library content the learner built (as iOS).
    func delete(_ id: UUID) {
        guard let records else { return }
        do { try records.delete(kind: JobPostingRecord.spec.kind, id: id) } catch {
            logger.error("JobPrepLibrary: posting not deleted: \(error)")
        }
        reload()
    }

    /// Wall-clock reading seconds added to the posting, and the last open (iOS `flushReading`).
    func addReading(_ seconds: Int, to id: UUID, opened: Date? = nil) {
        guard var posting = posting(id) else { return }
        posting.readingSeconds += max(0, seconds)
        if let opened { posting.lastOpenedAt = opened }
        put(posting)
    }

    func removeLookups(at offsets: IndexSet, from id: UUID) {
        guard var posting = posting(id) else { return }
        var entries = posting.lookups
        entries.remove(atOffsets: offsets)
        posting.setLookups(entries)
        put(posting)
    }

    @discardableResult
    private func put(_ posting: JobPostingRecord) -> Bool {
        guard let records else { return false }
        do { try records.put(posting) } catch {
            logger.error("JobPrepLibrary: posting not saved: \(error)")
            return false
        }
        reload()
        return true
    }

    // MARK: The posting's deck (iOS `JobDeckStore`)

    static let deckGenerator = "job"

    func deck(for posting: JobPostingRecord) -> DeckRecord? {
        posting.deckID.flatMap { records?.record(DeckRecord.self, id: $0) }
    }

    func cards(of deckID: UUID) -> [CardRecord] {
        (records?.records(CardRecord.self, parent: deckID) ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    /// `CardKind.matchKey` of every card in the posting's deck: marked in the text.
    func savedWords(for posting: JobPostingRecord) -> Set<String> {
        guard let id = posting.deckID else { return [] }
        return Set(cards(of: id).map { CardKind.matchKey($0.germanWord) })
    }

    /// The decks Job prep lists: job decks with cards, newest first.
    var jobDecks: [(deck: DeckRecord, count: Int)] {
        DeckLibrary.shared.decks.filter { DeckKind(generatorRaw: $0.generatorRaw) == .job }
            .map { (deck: $0, count: cards(of: $0.id).count) }
    }

    /// Every looked-up word of the posting not in its deck yet (iOS `saveAllLookups`).
    @discardableResult
    func saveAllLookups(of postingID: UUID) -> Int {
        guard let posting = posting(postingID) else { return 0 }
        let rows = posting.lookups.reversed().filter { !$0.english.isEmpty }
            .map { entry -> JobVocabRow in
                var row = JobVocabRow(german: entry.german)
                row.english = entry.english
                return row
            }
        return save(rows, to: .posting(postingID), newDeckName: "").added
    }

    /// The posting's deck, made (and linked) on the first word, with iOS's id.
    private func postingDeck(_ posting: inout JobPostingRecord) -> DeckRecord {
        let id = SyncSingletonDecks.linkedDeckID(existing: posting.deckID, kind: "job", parentID: posting.id)
        posting.deckID = id
        posting.updatedAt = Date()
        if let existing = records?.record(DeckRecord.self, id: id) { return existing }
        var made = DeckRecord(id: id, topic: "Job: \(posting.title)", generatorRaw: Self.deckGenerator)
        made.includeGender = true
        return made
    }

    // MARK: Saving words (iOS `JobVocabSaver` + `DeckCardAdder`)

    /// The rows that make a card into the chosen deck. Returns how many were added and the deck's
    /// name; a word already in the deck is not added twice.
    func save(_ rows: [JobVocabRow], to choice: JobVocabDeckChoice, newDeckName: String) -> (added: Int, title: String) {
        guard let records else { return (0, "") }
        var posting: JobPostingRecord?
        var deck: DeckRecord
        switch choice {
        case .posting(let id):
            guard var found = self.posting(id) else { return (0, "") }
            deck = postingDeck(&found)
            posting = found
        case .existing(let id):
            guard let found = records.record(DeckRecord.self, id: id) else { return (0, "") }
            deck = found
        case .new:
            let trimmed = newDeckName.trimmingCharacters(in: .whitespacesAndNewlines)
            deck = DeckRecord(topic: trimmed.isEmpty ? "Job-Wortschatz" : String(trimmed.prefix(90)),
                              generatorRaw: Self.deckGenerator)
            deck.includeExamples = true
            deck.includeGender = true
        }
        let existing = cards(of: deck.id)
        let made = Self.newCards(rows, deck: deck.id, existing: existing)
        let added = made.map { (german: $0.germanWord, english: $0.englishTranslation) }
        guard !made.isEmpty else { return (0, deck.topic) }
        if rows.contains(where: { $0.include && $0.example != nil }) { deck.includeExamples = true }
        deck.wordCount = existing.count + made.count
        do {
            try records.transaction {
                try records.put(deck)
                for card in made { try records.put(card) }
                if let posting { try records.put(posting) }
            }
        } catch {
            logger.error("JobPrepLibrary: words not saved: \(error)")
            return (0, deck.topic)
        }
        if LearnerSettings.shared.storyFeedsCoach {
            CoachMemory.shared.noteVocabEncounters(added, source: "job")
        }
        reload()
        DeckLibrary.shared.reload()
        return (made.count, deck.topic)
    }

    /// The cards the rows make in a deck (iOS `JobVocabSaver.save` + `DeckCardAdder`): rows left
    /// out or without a card's worth of English are skipped, and so is a word the deck already has.
    /// Shared with the songs' library.
    static func newCards(_ rows: [JobVocabRow], deck: UUID, existing: [CardRecord]) -> [CardRecord] {
        var keys = Set(existing.map { CardKind.matchKey($0.germanWord) })
        var sortOrder = existing.map(\.sortOrder).max() ?? -1
        var made: [CardRecord] = []
        for row in rows where row.include && row.makesCard {
            let german = row.german.trimmingCharacters(in: .whitespacesAndNewlines)
            let english = row.english.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = CardKind.matchKey(german)
            guard !key.isEmpty, !keys.contains(key) else { continue }
            let example = row.example.flatMap { $0.caseInsensitiveCompare(german) == .orderedSame ? nil : $0 }
            let split = CardKind.split(german)
            sortOrder += 1
            var card = CardRecord(deck: deck, germanWord: split.word, englishTranslation: english, sortOrder: sortOrder)
            card.wordType = split.wordType
            card.article = split.article
            card.exampleSentence = example
            keys.insert(key)
            made.append(card)
        }
        return made
    }

    // MARK: Known English (iOS `JobVocabKnown.index(postings:decks:)`)

    func knownIndex() -> [String: JobVocabKnown.Entry] {
        let library = DeckLibrary.shared
        let cards = library.decks.flatMap { deck in
            library.cards(of: deck).map { JobVocabKnown.Card(word: $0.germanWord, article: $0.article, english: $0.englishTranslation) }
        }
        return JobVocabKnown.index(cards: cards, lookups: postings.flatMap { $0.lookups.reversed() })
    }

    /// The Library's words, for „hide words in my decks“ and the coverage line.
    func deckWords() -> JobVocabDeckWords {
        let library = DeckLibrary.shared
        return JobVocabDeckWords(germanWords: library.decks.flatMap { library.cards(of: $0).map(\.germanWord) })
    }

    /// Decks a learner would add words to, job decks first (iOS `targetDecks`).
    func targetDecks(excluding postingDeck: UUID?) -> [DeckRecord] {
        let browsable = DeckLibrary.shared.decks.filter { $0.id != postingDeck }
        let isJob: (DeckRecord) -> Bool = { DeckKind(generatorRaw: $0.generatorRaw) == .job }
        return browsable.filter(isJob) + browsable.filter { !isJob($0) }
    }

    // MARK: Lebenslauf (iOS `ResumeStore` / `ResumeView`)

    /// iOS's `store(_:source:)`: the whole text, a first set of facts from it.
    func storeResume(_ text: String, source: String) {
        var r = resume ?? ResumeRecord()
        r.fullText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        r.sourceRaw = source
        r.facts = ResumePrompts.heuristicFacts(r.fullText).map { ResumeFact(text: $0) }
        saveResume(r)
    }

    func saveResume(_ record: ResumeRecord) {
        guard let records else { return }
        var r = record
        r.updatedAt = Date()
        do { try records.put(r) } catch {
            logger.error("JobPrepLibrary: résumé not saved: \(error)")
        }
        reload()
    }

    static let resumeDeckGenerator = "resume"
    static let resumeDeckTopic = "Lebenslauf"

    /// Career words into the one „Lebenslauf“ deck (iOS `ResumeDeckStore`, same id on every device).
    func addCareerWords(_ pairs: [(String, String)]) -> Int {
        let id = SyncSingletonDecks.deckID(generatorRaw: Self.resumeDeckGenerator, topic: Self.resumeDeckTopic)
        if records?.record(DeckRecord.self, id: id) == nil, let records {
            var made = DeckRecord(id: id, topic: Self.resumeDeckTopic, generatorRaw: Self.resumeDeckGenerator)
            made.includeGender = true
            try? records.put(made)
        }
        let rows = pairs.map { pair -> JobVocabRow in
            var row = JobVocabRow(german: pair.0)
            row.english = pair.1
            return row
        }
        // As iOS's `saveCareerWords`: `DeckCardAdder.add` for each pair (no document-deck check).
        return addPlain(rows, toDeck: id)
    }

    /// `DeckCardAdder.add` for each row, without the document decks' English check.
    private func addPlain(_ rows: [JobVocabRow], toDeck id: UUID) -> Int {
        guard let records, var deck = records.record(DeckRecord.self, id: id) else { return 0 }
        var existing = cards(of: id)
        var added = 0
        for row in rows {
            let key = CardKind.matchKey(row.german)
            guard !key.isEmpty, !existing.contains(where: { CardKind.matchKey($0.germanWord) == key }) else { continue }
            let split = CardKind.split(row.german)
            var card = CardRecord(deck: id, germanWord: split.word, englishTranslation: row.english,
                                  sortOrder: (existing.map(\.sortOrder).max() ?? -1) + 1)
            card.wordType = split.wordType
            card.article = split.article
            do { try records.put(card) } catch { continue }
            existing.append(card)
            added += 1
        }
        deck.wordCount = existing.count
        try? records.put(deck)
        DeckLibrary.shared.reload()
        return added
    }
}
