//
//  MatchingSession.swift
//  german-ai-flashcards
//
//  The payload for launching the card-matching game — a fast, gamified recognition drill over a
//  deck. Mirrors `StudySession` but carries only what the grid needs: a grid-friendly cap of
//  pairs plus the deck identity for stat/streak persistence (via `DeckStore.saveQuizResult`).
//
//  Foundation only, shared with the Android app: the deck id's type is per platform
//  (`MatchingDeckID`, MatchingSession+Platform.swift), and a tile's tint is the case whose colour
//  the board gives it (`PrepositionCase.color`). The round builders below are shared too.
//

import Foundation

/// One entry in the board's color legend (see `MatchingSession.germanTileTints`).
struct MatchingTintLegendItem: Identifiable, Hashable {
    var label: String
    /// The case whose colour the legend dot shows.
    var group: PrepositionCase
    var id: String { label }
}

struct MatchingSession: Identifiable {
    let id = UUID()

    /// The pairs shown this round (German ↔ English). Capped to a grid-friendly size by the
    /// `DeckStore` builder so the board always fits and stays "snackable".
    var cards: [VocabCard]
    var topic: String
    /// Backing deck id — enables result saving via `DeckStore.saveQuizResult`. `nil` only
    /// for throwaway sessions with no backing deck.
    var deckID: MatchingDeckID?
    /// `MLXModel.rawValue` (or "goethe"/"" for bundled content) — drives brand theming, exactly
    /// like a `StudySession`.
    var generatorRaw: String = ""
    /// Label stamped onto the saved `QuizResult` (e.g. "Matching · 8 pairs").
    var subDeckLabel: String?

    /// Optional color coding for the **German column only**, keyed by the lowercased German word:
    /// the case whose colour the tile takes. The preposition round uses it to tint each word by
    /// the case it governs, so the color link built in the Kasus drill carries over here.
    ///
    /// German-only on purpose: tinting both columns would let a learner pair tiles by color
    /// without reading them, which is the one thing this game exists to make you do.
    var germanTileTints: [String: PrepositionCase] = [:]
    /// What those colors mean. Shown as a compact legend above the board when non-empty.
    var tintLegend: [MatchingTintLegendItem] = []

    /// The model that generated this deck, when known — used for the deck's brand tint.
    var generatorModel: MLXModel? { MLXModel(rawValue: generatorRaw) }

    /// Number of pairs in the round.
    var pairCount: Int { cards.count }
}

// MARK: - Building rounds

extension MatchingSession {
    /// A round needs a few distinct pairs to be fun; below this a deck is hidden from the picker.
    static let minPairs = 4

    /// "Matching · 8 pairs", stamped on the deck's result row.
    static func subDeckLabel(pairs: Int) -> String { "Matching · \(pairs) pairs" }

    /// The cards that make valid pairs: a German word and an English translation.
    static func usableCards(_ cards: [VocabCard]) -> [VocabCard] {
        cards.filter {
            !$0.germanWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !$0.englishTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// A round for a saved deck: up to `maxPairs` sampled from its usable cards, on the deck's own
    /// id and generator so the result slots into its stats.
    static func deck(_ cards: [VocabCard], topic: String, deckID: MatchingDeckID?, generatorRaw: String,
                     maxPairs: Int, trickyKeys: Set<String>?) -> MatchingSession {
        let picked = sample(usableCards(cards), maxPairs: maxPairs, trickyKeys: trickyKeys)
        return MatchingSession(cards: picked, topic: topic, deckID: deckID, generatorRaw: generatorRaw,
                               subDeckLabel: subDeckLabel(pairs: picked.count))
    }

    /// The cards a deck's rows play as on Android (iOS reads `SavedDeck.vocabCards`): sorted by
    /// their place in the deck, without the conjugation table, which no round shows.
    static func vocabCards(_ rows: [CardRecord]) -> [VocabCard] {
        rows.sorted { $0.sortOrder < $1.sortOrder }.map {
            VocabCard(germanWord: $0.germanWord, englishTranslation: $0.englishTranslation, wordType: $0.wordType,
                      article: $0.article, exampleSentence: $0.exampleSentence, forms: $0.formsLine)
        }
    }

    /// The topic a Goethe round files under ("A1 Vocabulary"), also its level's stats deck.
    static func goetheTopic(_ level: GoetheLevel) -> String { "\(level.rawValue) Vocabulary" }

    /// A round from bundled Goethe vocabulary. `toVocabCards` already drops entries without a
    /// translation, so every sampled card is a valid pair.
    static func goethe(level: GoetheLevel, deckID: MatchingDeckID?, maxPairs: Int,
                       trickyKeys: Set<String>?) -> MatchingSession {
        let cards = GoetheVocabService.toVocabCards(GoetheVocabService.entries(for: level))
        let picked = sample(cards, maxPairs: maxPairs, trickyKeys: trickyKeys)
        return MatchingSession(cards: picked, topic: goetheTopic(level), deckID: deckID, generatorRaw: "goethe",
                               subDeckLabel: subDeckLabel(pairs: picked.count))
    }

    /// Sample a round's pairs. With `trickyKeys` (the pairs the learner keeps missing,
    /// `MatchingPairStatFacts.isTricky`), up to half the board is drawn from those so mistakes
    /// come back around — the rest stays random so rounds never feel like a pure punishment
    /// drill. Nil or empty samples the whole board at random.
    static func sample(_ cards: [VocabCard], maxPairs: Int, trickyKeys: Set<String>?) -> [VocabCard] {
        guard let trickyKeys, !trickyKeys.isEmpty else { return Array(cards.shuffled().prefix(maxPairs)) }
        var tricky: [VocabCard] = []
        var rest: [VocabCard] = []
        for card in cards {
            let key = MatchingStatsService.pairKey(german: card.germanWord, english: card.englishTranslation)
            if trickyKeys.contains(key) { tricky.append(card) } else { rest.append(card) }
        }
        let trickyTake = Array(tricky.shuffled().prefix(maxPairs / 2))
        let restTake = Array(rest.shuffled().prefix(maxPairs - trickyTake.count))
        return trickyTake + restTake
    }
}
