import Foundation
import SwiftData

/// The deck that belongs to a song: words saved while reading its lyrics (created on the first
/// save). The song twin of `JobDeckStore`.
enum SongDeckStore {
    static let generatorRaw = "song"

    static func deckTitle(for song: Song) -> String { "Lied: \(song.title)" }

    static func deck(for song: Song, context: ModelContext) -> SavedDeck? {
        guard let deckID = song.deckID else { return nil }
        let descriptor = FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.id == deckID })
        return try? context.fetch(descriptor).first
    }

    /// Lowercased German words already in the song's deck — washed in the text.
    static func savedWords(for song: Song, context: ModelContext) -> Set<String> {
        guard let deck = deck(for: song, context: context) else { return [] }
        return Set(deck.cards.map { CardKind.matchKey($0.germanWord) })
    }

    static func isWordSaved(_ word: String, song: Song, context: ModelContext) -> Bool {
        guard let deck = deck(for: song, context: context) else { return false }
        let key = CardKind.matchKey(word)
        return deck.cards.contains { CardKind.matchKey($0.germanWord) == key }
    }

    /// Save a tapped word or phrase into the song's deck, with the line it was sung in as the
    /// example. Returns false when it was already there.
    @discardableResult
    static func saveWord(german: String, english: String?, song: Song, feedsCoach: Bool = true, context: ModelContext) -> Bool {
        guard !isWordSaved(german, song: song, context: context) else { return false }
        let target = orCreateDeck(for: song, context: context)
        let example = JobVocabAnalyzer.sentence(containing: CardKind.split(german).word, in: song.lyrics)
        guard DeckCardAdder.add(german: german, english: english ?? "", example: example, to: target, context: context) else {
            return false
        }
        if example != nil { target.includeExamples = true }
        song.updatedAt = .now
        try? context.save()
        if feedsCoach {
            LearnerMemoryService.noteVocabEncounters([(german: CardKind.split(german).word, english: english ?? "")], source: "song", in: context)
        }
        return true
    }

    /// The song's deck, created (and linked) when it doesn't exist yet.
    static func orCreateDeck(for song: Song, context: ModelContext) -> SavedDeck {
        if let existing = deck(for: song, context: context) { return existing }
        let created = SavedDeck(topic: deckTitle(for: song), wordCount: 0, includeExamples: true, includeGender: true)
        created.generatorRaw = generatorRaw
        created.id = SyncSingletonDecks.linkedDeckID(existing: song.deckID, kind: "song", parentID: song.id)
        context.insert(created)
        song.deckID = created.id
        song.updatedAt = .now
        return created
    }

    /// Every looked-up word not in the deck yet. Returns how many were added.
    @discardableResult
    static func saveAllLookups(for song: Song, feedsCoach: Bool = true, context: ModelContext) -> Int {
        var added = 0
        for entry in song.lookups.reversed() where !entry.english.isEmpty {
            if saveWord(german: entry.german, english: entry.english, song: song, feedsCoach: feedsCoach, context: context) {
                added += 1
            }
        }
        return added
    }
}

/// The inspector the song reader uses: a double-tapped word is translated by the tutor (or
/// answered from the song's spoken forms and earlier lookups), remembered with the song, and can
/// be saved to its deck.
enum SongWordInspector {
    @MainActor
    static func make(
        song: Song,
        mlxService: MLXGenerationService,
        model: MLXModel,
        feedsCoach: Bool = true,
        onSaved: @escaping () -> Void = {},
        context: ModelContext
    ) -> WordInspectorModel {
        let inspector = WordInspectorModel(
            mlxService: mlxService,
            model: model,
            isWordSaved: { word in SongDeckStore.isWordSaved(word, song: song, context: context) },
            onSave: { german, english in
                SongDeckStore.saveWord(german: german, english: english, song: song, feedsCoach: feedsCoach, context: context)
                onSaved()
            },
            onLookup: { german, english in
                song.recordLookup(german: german, english: english)
                if song.modelRaw == nil { song.modelRaw = model.rawValue }
                try? context.save()
            }
        )
        inspector.knownTranslations = knownTranslations(for: song)
        return inspector
    }

    /// Earlier lookups first, then the spoken forms („hab“ → habe).
    @MainActor
    static func knownTranslations(for song: Song) -> [String: KnownTranslation] {
        var known: [String: KnownTranslation] = [:]
        for entry in song.lookups where known[entry.german.lowercased()] == nil {
            known[entry.german.lowercased()] = KnownTranslation(german: entry.german, english: entry.english, source: .earlierLookup)
        }
        return known.merging(SongSpeech.knownTranslations(in: song.lyrics)) { lookup, _ in lookup }
    }
}
