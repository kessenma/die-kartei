//
//  GameSources.swift
//  german-ai-flashcards
//
//  The parts of choosing a game's words that don't depend on where decks are stored: the Goethe
//  lists as game words, the setup screen's rows, the words a round is played with, and topping up
//  a thin source. Shared with the Android app (DieKarteiCore); iOS's `GameWordResolver` and
//  Android's setup read their decks and hand the words in.
//

import Foundation

extension GameWord {
    /// A bundled Goethe headword. Skipped when no list has a translation for it, the same rule
    /// `GoetheVocabService.toVocabCards` applies.
    init?(_ word: GoetheWord) {
        guard let translation = word.translation, !translation.isEmpty else { return nil }
        self.init(german: word.word,
                  english: translation,
                  article: word.article,
                  forms: word.formsLine,
                  wordType: word.rawWordType,
                  imageFileName: nil)
    }

    /// A card record (the Android app's decks): the same fields iOS reads off a `SavedCard`.
    init?(_ card: CardRecord, deckID: UUID?) {
        self.init(german: card.germanWord,
                  english: card.englishTranslation,
                  article: card.article,
                  forms: card.formsLine,
                  wordType: card.wordType,
                  imageFileName: card.imageFileName,
                  imageDeckID: deckID)
    }
}

/// A deck offered on the shortfall sheet to play alongside the one that fell short.
struct GameTopUpDeck: Identifiable {
    var id: UUID
    var topic: String
    var words: [GameWord]
}

@MainActor
enum GameSources {

    /// A bundled Goethe list as game words, from the merged index so a word carries the article
    /// and translation whichever list happened to have them.
    static func goetheCandidates(_ level: GoetheLevel) -> [GameWord] {
        GoetheVocabService.orderedWords
            .filter { $0.levels.contains(level) }
            .compactMap { GameWord($0) }
    }

    // MARK: - Setup rows

    /// One row per Goethe level, measured against the game's limits.
    static func goetheRows(requirements: GameWordRequirements) -> [GameSourceSummary] {
        GoetheLevel.allCases.map { level in
            let fit = GameWordFitter.fit(goetheCandidates(level), to: requirements)
            return GameSourceSummary(
                source: .goethe(level), title: "Goethe \(level.rawValue)",
                subtitle: level.examName, usableCount: fit.usable.count,
                isEnough: fit.isEnough, deckID: nil, generatorRaw: "goethe")
        }
    }

    /// A deck's (or a course's) row, or nil when not one of its words fits: a deck that can't
    /// field a single word isn't worth a row the learner can tap. A course keeps its row
    /// (`keepsUnplayable`), as iOS always listed it.
    static func row(source: GameWordSource, title: String, words: [GameWord],
                    requirements: GameWordRequirements, deckID: GameDeckID? = nil,
                    generatorRaw: String = "", keepsUnplayable: Bool = false) -> GameSourceSummary? {
        let fit = GameWordFitter.fit(words, to: requirements)
        guard keepsUnplayable || fit.usable.count > 0 else { return nil }
        return GameSourceSummary(
            source: source, title: title,
            subtitle: subtitle(for: fit, requirements: requirements),
            usableCount: fit.usable.count, isEnough: fit.isEnough,
            deckID: deckID, generatorRaw: generatorRaw)
    }

    /// „12 Wörter“, or the leading reason the rest didn't make it.
    static func subtitle(for fit: GameWordFitter.Fit, requirements: GameWordRequirements) -> String {
        let count = fit.usable.count
        var words = count == 1 ? "1 Wort" : "\(count) Wörter"
        if requirements.picturePolicy != .ignore {
            // Popper and Runner: how many of them bring a picture („12 Wörter · 8 mit Bild“).
            words += " · \(fit.usable.count { $0.imageFileName != nil }) mit Bild"
        }
        guard !fit.isEnough, let leading = fit.reasonTally.first else { return words }
        return "\(words) · \(leading.count) \(leading.kind.englishReason)"
    }

    static func deduplicated(_ words: [GameWord]) -> [GameWord] {
        var seen: Set<String> = []
        return words.filter { seen.insert($0.id).inserted }
    }

    // MARK: - Starting a round

    /// The words a round of `kind` is played with, fitted and drawn from the pool; nil when the
    /// pool can't make a round.
    /// `requirements` overrides the kind's own (Popper and Runner's change with the mode and the
    /// pictures-only switch).
    static func roundWords(_ pool: GameWordPool, kind: SpielKind,
                           requirements: GameWordRequirements? = nil,
                           seed: UInt64 = UInt64.random(in: 0..<UInt64.max)) -> [GameWord]? {
        let requirements = requirements ?? kind.requirements
        let fit = GameWordFitter.fit(pool.words, to: requirements)
        if kind.isVocabGame {
            return VocabGameRules.roundWords(from: fit, requirements: requirements, seed: seed)
        }
        return GameWordFitter.round(requirements, canBuild: { kind.canBuild($0, seed: $1) },
                                    from: fit, seed: seed)
    }

    // MARK: - Topping up a thin source

    /// The pool with `needed` more words from a Goethe list (ones it doesn't have yet).
    static func toppedUp(_ pool: GameWordPool, from level: GoetheLevel, needed: Int,
                         requirements: GameWordRequirements) -> GameWordPool {
        var pool = pool
        let have = Set(pool.words.map(\.id))
        let extra = GameWordFitter
            .fit(goetheCandidates(level).filter { !have.contains($0.id) }, to: requirements)
            .usable
            .shuffled()
            .prefix(needed)
        pool.words += extra
        pool.toppedUp = .goethe(level)
        return pool
    }

    /// The pool played together with another deck.
    static func toppedUp(_ pool: GameWordPool, with deck: GameTopUpDeck) -> GameWordPool {
        var pool = pool
        let have = Set(pool.words.map(\.id))
        pool.words += deck.words.filter { !have.contains($0.id) }
        pool.toppedUp = .moreDecks
        // Two decks are no longer one deck, so the result can't be credited to either.
        pool.deckID = nil
        pool.label = "\(pool.label) + \(deck.topic)"
        return pool
    }
}
