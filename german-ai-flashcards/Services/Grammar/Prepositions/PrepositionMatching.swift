//
//  PrepositionMatching.swift
//  german-ai-flashcards
//
//  The matching rounds of the Präpositionen hub (preposition ↔ meaning, verb pair ↔ meaning) as
//  `MatchingSession`s, so the existing matching game runs them with no game code of its own. The
//  German column is tinted by the case each word governs (the board colours `PrepositionCase`).
//  Foundation only, shared with the Android app.
//

import Foundation

extension PrepositionService {
    /// Preposition pairs as `VocabCard`s, so the existing matching game can run a meaning-recall
    /// round with no game code of its own. `article` stays nil: these aren't nouns, so the board
    /// never implies a gender.
    static func vocabCards(
        groups: Set<PrepositionCase> = Set(PrepositionCase.allCases),
        includeAdvanced: Bool,
        limit: Int
    ) -> [VocabCard] {
        prepositions(groups: groups, includeAdvanced: includeAdvanced)
            .shuffled()
            .prefix(limit)
            .map { prep in
                VocabCard(
                    germanWord: prep.word,
                    englishTranslation: prep.meaningLine,
                    wordType: "preposition",
                    article: nil,
                    exampleSentence: prep.examples.first?.german
                )
            }
    }

    /// A ready-to-launch meaning-matching round, with the German column tinted by case so the
    /// color link built in the Kasus drill keeps paying off here. Returns nil below four pairs.
    @MainActor
    static func matchingSession(
        topic: String,
        groups: Set<PrepositionCase> = Set(PrepositionCase.allCases),
        includeAdvanced: Bool,
        limit: Int,
        colorCoded: Bool
    ) -> MatchingSession? {
        let cards = vocabCards(groups: groups, includeAdvanced: includeAdvanced, limit: limit)
        guard cards.count >= 4 else { return nil }

        var tints: [String: PrepositionCase] = [:]
        var legend: [MatchingTintLegendItem] = []
        if colorCoded {
            let byWord = Dictionary(
                prepositions(groups: groups, includeAdvanced: includeAdvanced)
                    .map { (key(for: $0.word), $0.governs) },
                uniquingKeysWith: { first, _ in first }
            )
            for card in cards {
                if let group = byWord[key(for: card.germanWord)] {
                    tints[card.germanWord.lowercased()] = group
                }
            }
            // Only legend the groups actually on this board.
            let present = Set(cards.compactMap { byWord[key(for: $0.germanWord)] })
            legend = PrepositionCase.allCases
                .filter { present.contains($0) }
                .map { MatchingTintLegendItem(label: $0.germanLabel, group: $0) }
        }

        return MatchingSession(
            cards: cards,
            topic: topic,
            deckID: nil,
            subDeckLabel: MatchingSession.subDeckLabel(pairs: cards.count),
            germanTileTints: tints,
            tintLegend: legend
        )
    }
}

extension VerbPrepositionService {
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
        var tints: [String: PrepositionCase] = [:]
        var legend: [MatchingTintLegendItem] = []
        if colorCoded {
            for pair in picked { tints[pair.verb.lowercased()] = pair.governs }
            legend = [PrepositionCase.akkusativ, .dativ]
                .filter { group in picked.contains { $0.governs == group } }
                .map { MatchingTintLegendItem(label: $0.germanLabel, group: $0) }
        }
        return MatchingSession(
            cards: Array(cards),
            topic: "\(topicPrefix): Paare",
            deckID: nil,
            subDeckLabel: MatchingSession.subDeckLabel(pairs: cards.count),
            germanTileTints: tints,
            tintLegend: legend
        )
    }
}
