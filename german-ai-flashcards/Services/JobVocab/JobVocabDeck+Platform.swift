//
//  JobVocabDeck+Platform.swift
//  german-ai-flashcards (iOS; Android's halves are DieKarteiCore/Platform/JobVocabCardRule+Android.swift
//  and its JobPrepLibrary)
//
//  The SwiftData side of JobVocabDeck.swift: the known-English index from the models, the
//  card rule (the document decks'), and saving rows into a deck.
//

import Foundation
import SwiftData

nonisolated enum JobVocabCardRule {
    static func makesCard(german: String, english: String) -> Bool {
        DocumentDeckService.makesCard(VocabListRow(german: german, english: english))
    }
}

extension JobVocabKnown {
    /// `extraLookups`: another source's lookups (a song's, newest first), which win over the ads'.
    static func index(postings: [JobPosting], decks: [SavedDeck], extraLookups: [GlossaryEntry] = []) -> [String: Entry] {
        let cards = decks.filter(\.isBrowsableContent).flatMap { deck in
            deck.cards.map { Card(word: $0.germanWord, article: $0.article, english: $0.englishTranslation) }
        }
        return index(cards: cards, lookups: postings.flatMap { $0.lookups.reversed() } + extraLookups.reversed())
    }
}

enum JobVocabSaver {
    /// The rows that make a card, into `deck`. Returns how many were added (a word already in the
    /// deck is not added twice).
    @discardableResult
    static func save(_ rows: [JobVocabRow], into deck: SavedDeck, feedsCoach: Bool, source: String = "job",
                     context: ModelContext) -> Int {
        var added: [(german: String, english: String)] = []
        for row in rows where row.include && row.makesCard {
            let german = row.german.trimmingCharacters(in: .whitespacesAndNewlines)
            let english = row.english.trimmingCharacters(in: .whitespacesAndNewlines)
            let example = row.example.flatMap { $0.caseInsensitiveCompare(german) == .orderedSame ? nil : $0 }
            if DeckCardAdder.add(german: german, english: english, example: example, to: deck, context: context) {
                added.append((CardKind.split(german).word, english))
            }
        }
        if added.isEmpty { return 0 }
        if rows.contains(where: { $0.include && $0.example != nil }) { deck.includeExamples = true }
        try? context.save()
        if feedsCoach {
            LearnerMemoryService.noteVocabEncounters(added, source: source, in: context)
        }
        return added.count
    }

    /// A new deck for words gathered across ads. A job deck by default, so it sits under Job
    /// prep ▸ Job decks and wears the briefcase in the Library; the song reader makes song decks.
    static func makeDeck(named name: String, generatorRaw: String = JobDeckStore.generatorRaw, context: ModelContext) -> SavedDeck {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let deck = SavedDeck(topic: trimmed.isEmpty ? "Job-Wortschatz" : String(trimmed.prefix(90)),
                             wordCount: 0, includeExamples: true, includeGender: true)
        deck.generatorRaw = generatorRaw
        context.insert(deck)
        return deck
    }
}
