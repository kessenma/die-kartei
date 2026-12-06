import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// Lieder · Songs on the record store: iOS's `Song`, `SongDeckStore` and the add sheet's saves
/// (docs/SONGS.md ▸ Android). Songs sync as iOS's do (`SongRecord`, the `SongCodec` payload). The
/// lyrics client, the link resolver, the spoken forms, the coverage count and the line-by-line
/// translator are the shared core's; this file only reads and writes the records.
@MainActor
@Observable
final class SongLibrary {
    static let shared = SongLibrary()

    /// The one worked on last first (iOS's list query).
    private(set) var songs: [SongRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        songs = (records?.records(SongRecord.self) ?? []).sorted { $0.updatedAt > $1.updatedAt }
    }

    func song(_ id: UUID?) -> SongRecord? { id.flatMap { id in songs.first { $0.id == id } } }

    // MARK: Songs

    /// The song already saved for a match (iOS `SongImportView.existing`).
    func existing(_ match: LyricsMatch) -> SongRecord? { SongMatch.existing(match, in: songs) }

    @discardableResult
    func save(_ song: SongRecord) -> Bool {
        guard let records else { return false }
        do { try records.put(song) } catch {
            logger.error("SongLibrary: song not saved: \(error)")
            return false
        }
        reload()
        return true
    }

    /// The deck stays: it's library content the learner built (as iOS).
    func delete(_ id: UUID) {
        guard let records else { return }
        do { try records.delete(kind: SongRecord.spec.kind, id: id) } catch {
            logger.error("SongLibrary: song not deleted: \(error)")
        }
        reload()
    }

    /// Wall-clock reading seconds added to the song, and the last open (iOS `flushReading`).
    func addReading(_ seconds: Int, to id: UUID, opened: Date? = nil) {
        guard var song = song(id) else { return }
        song.readingSeconds += max(0, seconds)
        if let opened { song.lastOpenedAt = opened }
        save(song)
    }

    func removeLookups(at offsets: IndexSet, from id: UUID) {
        guard var song = song(id) else { return }
        var entries = song.lookups
        entries.remove(atOffsets: offsets)
        song.setLookups(entries)
        save(song)
    }

    /// A looked-up word kept with the song (iOS `SongWordInspector`'s `onLookup`).
    func recordLookup(german: String, english: String, model: MLXModel, in id: UUID) {
        guard var song = song(id) else { return }
        song.recordLookup(german: german, english: english)
        if song.modelRaw == nil { song.modelRaw = model.rawValue }
        save(song)
    }

    // MARK: The song's deck (iOS `SongDeckStore`)

    static let deckGenerator = "song"

    func deck(for song: SongRecord) -> DeckRecord? {
        song.deckID.flatMap { records?.record(DeckRecord.self, id: $0) }
    }

    func cards(of deckID: UUID) -> [CardRecord] {
        (records?.records(CardRecord.self, parent: deckID) ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    /// `CardKind.matchKey` of every card in the song's deck: washed in the text.
    func savedWords(for song: SongRecord) -> Set<String> {
        guard let id = song.deckID else { return [] }
        return Set(cards(of: id).map { CardKind.matchKey($0.germanWord) })
    }

    /// The song's deck, made (and linked) on the first word, with iOS's id.
    private func songDeck(_ song: inout SongRecord) -> DeckRecord {
        let id = SyncSingletonDecks.linkedDeckID(existing: song.deckID, kind: "song", parentID: song.id)
        song.deckID = id
        song.updatedAt = Date()
        if let existing = records?.record(DeckRecord.self, id: id) { return existing }
        var made = DeckRecord(id: id, topic: song.deckTitle, generatorRaw: Self.deckGenerator)
        made.includeExamples = true
        made.includeGender = true
        return made
    }

    /// One word saved from the reader (iOS `SongDeckStore.saveWord`): into the song's deck, with
    /// the line it was sung in as its example. False when it was already there.
    @discardableResult
    func saveWord(german: String, english: String?, in songID: UUID) -> Bool {
        guard let song = song(songID) else { return false }
        var row = JobVocabRow(german: german, example: JobVocabAnalyzer.sentence(containing: CardKind.split(german).word, in: song.lyrics))
        row.english = english ?? ""
        return save([row], to: .posting(songID), newDeckName: "").added > 0
    }

    /// Every looked-up word of the song not in its deck yet (iOS `saveAllLookups`).
    @discardableResult
    func saveAllLookups(of songID: UUID) -> Int {
        guard let song = song(songID) else { return 0 }
        let rows = song.lookups.reversed().filter { !$0.english.isEmpty }.map { entry -> JobVocabRow in
            var row = JobVocabRow(german: entry.german,
                                  example: JobVocabAnalyzer.sentence(containing: CardKind.split(entry.german).word, in: song.lyrics))
            row.english = entry.english
            return row
        }
        return save(rows, to: .posting(songID), newDeckName: "").added
    }

    /// The save sheet's rows into the chosen deck (iOS `JobVocabSaveSheet.save` with the song's
    /// `VocabOwnDeck`): `.posting(id)` is the song's own deck. Returns how many were added and the
    /// deck's name.
    func save(_ rows: [JobVocabRow], to choice: JobVocabDeckChoice, newDeckName: String) -> (added: Int, title: String) {
        guard let records else { return (0, "") }
        var song: SongRecord?
        var deck: DeckRecord
        switch choice {
        case .posting(let id):
            guard var found = self.song(id) else { return (0, "") }
            deck = songDeck(&found)
            song = found
        case .existing(let id):
            guard let found = records.record(DeckRecord.self, id: id) else { return (0, "") }
            deck = found
        case .new:
            let trimmed = newDeckName.trimmingCharacters(in: .whitespacesAndNewlines)
            deck = DeckRecord(topic: trimmed.isEmpty ? "Lieder-Wortschatz" : String(trimmed.prefix(90)),
                              generatorRaw: Self.deckGenerator)
            deck.includeExamples = true
            deck.includeGender = true
        }
        let existing = cards(of: deck.id)
        let made = JobPrepLibrary.newCards(rows, deck: deck.id, existing: existing)
        guard !made.isEmpty else { return (0, deck.topic) }
        if rows.contains(where: { $0.include && $0.example != nil }) { deck.includeExamples = true }
        deck.wordCount = existing.count + made.count
        do {
            try records.transaction {
                try records.put(deck)
                for card in made { try records.put(card) }
                if let song { try records.put(song) }
            }
        } catch {
            logger.error("SongLibrary: words not saved: \(error)")
            return (0, deck.topic)
        }
        if LearnerSettings.shared.storyFeedsCoach {
            CoachMemory.shared.noteVocabEncounters(made.map { (german: $0.germanWord, english: $0.englishTranslation) }, source: "song")
        }
        reload()
        DeckLibrary.shared.reload()
        return (made.count, deck.topic)
    }

    /// Decks a learner would add words to, song decks first (iOS `targetDecks` for a song).
    func targetDecks(excluding songDeck: UUID?) -> [DeckRecord] {
        let browsable = DeckLibrary.shared.decks.filter { $0.id != songDeck }
        let isSong: (DeckRecord) -> Bool = { DeckKind(generatorRaw: $0.generatorRaw) == .song }
        return browsable.filter(isSong) + browsable.filter { !isSong($0) }
    }

    // MARK: Coverage (iOS `SongVocab+Platform.knownWords`)

    /// What counts as known: every card of the learner's own decks, and each Goethe word studied
    /// at least once in the Wortschatz box (not the ones still waiting in it).
    func knownWords() -> JobVocabDeckWords {
        let library = DeckLibrary.shared
        var words = library.decks.flatMap { library.cards(of: $0).map(\.germanWord) }
        let box = records?.records(CardRecord.self, parent: SyncSingletonDecks.wortschatzDeckID) ?? []
        words += box.filter { $0.totalReviews > 0 }.map(\.germanWord)
        return JobVocabDeckWords(germanWords: words)
    }

    /// English the app already knows for the save sheet: every deck's cards, the job ads' and this
    /// song's lookups (iOS `JobVocabKnown.index(postings:decks:extraLookups:)`).
    func knownIndex(songID: UUID?) -> [String: JobVocabKnown.Entry] {
        let library = DeckLibrary.shared
        let cards = library.decks.flatMap { deck in
            library.cards(of: deck).map { JobVocabKnown.Card(word: $0.germanWord, article: $0.article, english: $0.englishTranslation) }
        }
        let lookups = JobPrepLibrary.shared.postings.flatMap { $0.lookups.reversed() } + (song(songID)?.lookups ?? [])
        return JobVocabKnown.index(cards: cards, lookups: lookups)
    }
}

/// iOS's `SongWordInspector`: the shared inspector over a song on Android's tutor. A looked-up
/// word is kept with the song; a saved one goes into the song's deck; spoken forms and earlier
/// lookups are answered without the tutor (`SongFacts.knownTranslations`).
@MainActor
enum SongWordInspector {
    static func make(songID: UUID, onSaved: @escaping () -> Void = {}) -> WordInspectorModel {
        let library = SongLibrary.shared
        let tutors = TutorStore.shared
        // The phone's chosen tutor (a song's iOS tutor may be an MLX model this phone doesn't have).
        let model = tutors.available ?? .gemma4_E2B_german
        let inspector = WordInspectorModel(
            mlxService: tutors,
            model: model,
            isWordSaved: { word in
                guard let song = library.song(songID) else { return false }
                return library.savedWords(for: song).contains(CardKind.matchKey(word))
            },
            onSave: { german, english in
                library.saveWord(german: german, english: english, in: songID)
                onSaved()
            },
            onLookup: { german, english in
                library.recordLookup(german: german, english: english, model: model, in: songID)
            }
        )
        inspector.knownTranslations = library.song(songID)?.knownTranslations ?? [:]
        return inspector
    }
}

/// A song in the record store for the shared translator (`SongLineTranslator`): read fresh from
/// the library, written back after every batch.
@MainActor
struct SongRecordHost: SongLineHost {
    let id: UUID

    var song: any SongFacts { SongLibrary.shared.song(id) ?? SongRecord(id: id, title: "", lyrics: "") }

    func saveTranslations(_ glosses: [SongLineGloss], model: MLXModel) {
        let library = SongLibrary.shared
        guard var record = library.song(id) else { return }
        record.setTranslations(glosses)
        record.translationModelRaw = model.rawValue
        library.save(record)
    }

    func saveNote(_ note: String, for line: String) {
        let library = SongLibrary.shared
        guard var record = library.song(id) else { return }
        record.setNote(note, for: line)
        library.save(record)
    }
}
