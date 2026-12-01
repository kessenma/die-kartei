import Foundation
import SwiftUI
@testable import DieKarteiCore
@testable import KarteiStore

// Double-tap lookups in a story on Android, as iOS's `StoryDeckStore` and `StoryWordInspector`
// (StoryDetailView.swift): a tapped word is translated 1:1 (from the glossary or an earlier lookup
// when it can, else by the phone's tutor), kept with the story as a lookup, and can be saved into
// the story's own deck („Story: <title>“, made on the first save, the same linked id iOS uses).

extension StoryLibrary {
    /// The story's deck, when a word has been saved from it.
    func deck(for story: StudyStoryRecord) -> DeckRecord? {
        guard let raw = story.deckIDRaw, let id = UUID(uuidString: raw) else { return nil }
        return AppDatabase.records?.record(DeckRecord.self, id: id)
    }

    /// `CardKind.matchKey`s of the words saved to the story's deck (marked in the text).
    func savedWords(for story: StudyStoryRecord) -> Set<String> {
        guard let deck = deck(for: story) else { return [] }
        let cards = AppDatabase.records?.records(CardRecord.self, parent: deck.id) ?? []
        return Set(cards.map { CardKind.matchKey($0.germanWord) })
    }

    func isWordSaved(_ word: String, story: StudyStoryRecord) -> Bool {
        savedWords(for: story).contains(CardKind.matchKey(word))
    }

    /// iOS's `StoryDeckStore.saveWord`: into the story's deck (made on the first save) and, when
    /// the learner lets stories feed the coach, into the coach's words.
    func saveWord(german: String, english: String?, storyID: UUID) {
        guard let records = AppDatabase.records, var story = story(storyID),
              !isWordSaved(german, story: story) else { return }
        let deckID = SyncSingletonDecks.linkedDeckID(existing: story.deckIDRaw.flatMap(UUID.init(uuidString:)),
                                                     kind: "story", parentID: story.id)
        var deck = records.record(DeckRecord.self, id: deckID)
            ?? DeckRecord(id: deckID, topic: "Story: \(story.title)", generatorRaw: "story")
        deck.includeGender = true
        let cards = records.records(CardRecord.self, parent: deckID)
        let split = CardKind.split(german)
        var card = CardRecord(deck: deckID, germanWord: split.word, englishTranslation: english ?? "",
                              sortOrder: cards.count)
        card.wordType = split.wordType
        card.article = split.article
        deck.wordCount = cards.count + 1
        story.deckIDRaw = deckID.uuidString
        do {
            try records.transaction {
                try records.put(deck)
                try records.put(card)
                try records.put(story)
            }
        } catch {
            logger.error("StoryLibrary: word not saved: \(error)")
            return
        }
        if LearnerSettings.shared.storyFeedsCoach {
            CoachMemory.shared.noteVocabEncounters([(german: split.word, english: english ?? "")])
        }
        reload()
        DeckLibrary.shared.reload()
    }

    /// iOS's `StudyStory.recordLookup`: the word kept with the story (listed under „Unbekannte
    /// Wörter“, marked in the text, answered without the tutor next time).
    func recordLookup(german: String, english: String, storyID: UUID) {
        guard var story = story(storyID) else { return }
        story.recordLookup(german: german, english: english)
        save(story)
    }

    /// Everything a double-tap can be answered with without the tutor: the glossary's words as
    /// they appear in the text, then every earlier lookup (iOS's `knownTranslations`).
    func knownTranslations(for story: StudyStoryRecord) -> [String: KnownTranslation] {
        var known = StoryGlossaryHighlighter.highlight(for: story.glossary, in: story.storyText).wordTranslations
        for entry in story.lookups where known[entry.german.lowercased()] == nil {
            known[entry.german.lowercased()] = KnownTranslation(german: entry.german, english: entry.english,
                                                                source: .earlierLookup)
        }
        return known
    }
}

/// iOS's `StoryWordInspector.make`: the shared inspector over a story on Android's tutor.
@MainActor
enum StoryWordInspector {
    static func make(storyID: UUID, onSaved: @escaping () -> Void = {}) -> WordInspectorModel {
        let library = StoryLibrary.shared
        let tutors = TutorStore.shared
        let inspector = WordInspectorModel(
            mlxService: tutors,
            model: tutors.available ?? .gemma4_E2B_german,
            isWordSaved: { word in
                guard let story = library.story(storyID) else { return false }
                return library.isWordSaved(word, story: story)
            },
            onSave: { german, english in
                library.saveWord(german: german, english: english, storyID: storyID)
                onSaved()
            },
            onLookup: { german, english in
                library.recordLookup(german: german, english: english, storyID: storyID)
            }
        )
        if let story = library.story(storyID) {
            inspector.knownTranslations = library.knownTranslations(for: story)
        }
        return inspector
    }
}
