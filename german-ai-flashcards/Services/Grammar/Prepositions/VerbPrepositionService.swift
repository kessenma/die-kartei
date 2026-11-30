//
//  VerbPrepositionService.swift
//  german-ai-flashcards
//
//  Content loading and round building for Verben mit Präpositionen, beside `PrepositionService`
//  and reusing its rails rather than adding new ones:
//    - the case drill is a `PrepositionCaseSession` (Akkusativ or Dativ, the pair's scene above),
//      recorded by `PrepositionService.recordRound` under `verb:` keys and its own focus;
//    - the Lückentext and „Die Falle“ are `GrammarCategory`s built in memory for the existing
//      fill-in player, which records them through the category's `grammaticalCase`;
//    - the matching round is a `MatchingSession`, tinted by case like the preposition one.
//
//  Stats share `PrepositionStat` / `PrepositionRound` with a `verb:` key prefix and a "Verben"
//  topic prefix, so no new synced model was needed. Every reader of those that means *the 36
//  prepositions* filters them back out (the hub's tricky count, the pyramid's core count, which
//  already matches on core keys).
//

import Foundation
import SwiftData
import SwiftUI

enum VerbPrepositionService {

    // MARK: - Case drill

    /// A case round over the pairs (`caseSession(count:trickyKeys:)`, shared with Android), with
    /// the tricky ones from this store when `trickyFirst` is on.
    static func caseSession(
        count: Int,
        trickyFirst: Bool,
        in context: ModelContext
    ) -> PrepositionCaseSession? {
        caseSession(count: count,
                    trickyKeys: trickyFirst ? Set(trickyStats(in: context).map(\.key)) : nil)
    }

    /// Verb pairs worth re-drilling, most-missed first.
    static func trickyStats(in context: ModelContext) -> [PrepositionStat] {
        PrepositionService.trickyStats(in: context).filter { isVerbStat($0.key) }
    }

    // The Lückentext and „Die Falle“ rounds are in VerbPrepositionService+Rounds.swift.

    // MARK: - Matching

    /// Pair ↔ meaning, the German column tinted by case.
    @MainActor
    static func matchingSession(limit: Int, colorCoded: Bool) -> MatchingSession? {
        let picked = all().shuffled().prefix(limit)
        guard picked.count >= 4 else { return nil }
        let cards = picked.map { pair in
            VocabCard(
                germanWord: pair.verb,
                englishTranslation: pair.english,
                wordType: "verb",
                article: nil,
                exampleSentence: pair.example?.german
            )
        }
        var tints: [String: Color] = [:]
        var legend: [MatchingTintLegendItem] = []
        if colorCoded {
            for pair in picked { tints[pair.verb.lowercased()] = pair.governs.color }
            legend = [PrepositionCase.akkusativ, .dativ]
                .filter { group in picked.contains { $0.governs == group } }
                .map { MatchingTintLegendItem(label: $0.germanLabel, color: $0.color) }
        }
        return MatchingSession(
            cards: Array(cards),
            topic: "\(topicPrefix): Paare",
            deckID: nil,
            subDeckLabel: "Matching · \(cards.count) pairs",
            germanTileTints: tints,
            tintLegend: legend
        )
    }
}

// MARK: - Review box (spaced repetition)
//
// One synced SRS deck holding every pair, studied in `VerbPrepositionReviewView` with the verb
// card (gap on the front, scene, answer on the back) and the app's SM-2 scheduler. Not in the
// generic card player: that shows the German side verbatim, so „warten auf“ would sit on the
// card's face with the answer already on it, and it has no per-deck front side to turn around.
//
// The deck is a sync singleton (`SyncSingletonDecks`): its id comes from (generator, topic) and
// each card's from (deck, verb), so two devices that each create it make one deck. It fills
// itself from the whole bundled list on every open, unlike the Perfekt deck, which only ever
// holds the subsets it was launched with.

extension VerbPrepositionService {

    // The deck's generator and topic, the session sizes and the new/due/learned rules are in
    // VerbPrepositionService+Rounds.swift (shared with Android).

    /// The review box, created on first use and topped up with any pair the bundle has gained.
    @MainActor
    @discardableResult
    static func fetchOrCreateDeck(in context: ModelContext) -> SavedDeck {
        let generator = deckGenerator
        let descriptor = FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.generatorRaw == generator })
        let deck: SavedDeck
        if let existing = (try? context.fetch(descriptor))?.first {
            deck = existing
        } else {
            deck = SavedDeck(topic: deckTopic, wordCount: all().count, includeExamples: true, includeGender: false)
            deck.generatorRaw = deckGenerator
            deck.id = SyncSingletonDecks.deckID(generatorRaw: deckGenerator, topic: deckTopic)
            context.insert(deck)
        }

        let existing = Set(deck.cards.map(\.germanWord))
        for (index, pair) in all().enumerated() where !existing.contains(pair.verb) {
            let card = SavedCard(
                germanWord: pair.verb,
                englishTranslation: pair.english,
                wordType: "verb",
                article: nil,
                exampleSentence: pair.example?.german,
                sortOrder: index
            )
            card.id = SyncSingletonDecks.cardID(deckID: deck.id, germanWord: pair.verb)
            deck.cards.append(card)
            context.insert(card)
        }
        deck.wordCount = deck.cards.count
        try? context.save()
        return deck
    }

    /// The box's numbers straight from the store, without creating it. For screens that show the
    /// counts but must not observe 42 cards in their body.
    static func counts(in context: ModelContext, now: Date = .now) -> BoxCounts {
        let generator = deckGenerator
        var descriptor = FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.generatorRaw == generator })
        descriptor.fetchLimit = 1
        return counts((try? context.fetch(descriptor))?.first?.cards, now: now)
    }

    /// The hub row's numbers. A box not created yet is all new.
    static func counts(_ cards: [SavedCard]?, now: Date = .now) -> BoxCounts {
        boxCounts(cards ?? [], now: now)
    }

    /// The review box in SwiftData, as the Wiederholen screen reads and rates it.
    @MainActor
    final class ReviewBox: VerbReviewBox {
        private let context: ModelContext
        private var cardsByVerb: [String: SavedCard] = [:]

        init(context: ModelContext) { self.context = context }

        func openSession() -> [String] {
            let deck = VerbPrepositionService.fetchOrCreateDeck(in: context)
            cardsByVerb = Dictionary(deck.cards.map { ($0.germanWord, $0) }, uniquingKeysWith: { first, _ in first })
            return VerbPrepositionService.reviewQueue(deck.cards).map(\.germanWord)
        }

        func previewIntervals(for verb: String) -> [(rating: AnkiRating, label: String)] {
            cardsByVerb[verb].map { SpacedRepetitionService.previewIntervals(for: $0) } ?? []
        }

        func rate(_ verb: String, _ rating: AnkiRating) {
            guard let card = cardsByVerb[verb] else { return }
            SpacedRepetitionService.apply(rating: rating, to: card)
            try? context.save()
        }

        func logSession(ratings: Int, seconds: Int) {
            StudyLogService.record(.cards(ratings), seconds: seconds, in: context)
        }

        var nextDue: Date? { cardsByVerb.values.compactMap(\.nextReviewDate).filter { $0 > .now }.min() }

        var newLeft: Int { cardsByVerb.values.filter { VerbPrepositionService.isNew($0) }.count }
    }
}

// `PrepositionQuestion.init(_ pair:)` is in VerbPrepositionService+Rounds.swift.
