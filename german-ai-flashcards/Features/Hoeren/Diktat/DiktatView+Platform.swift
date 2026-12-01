//
//  DiktatView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `DiktatView`: a finished round is a SwiftData `HoerenRound`, saved
//  through `HoerenScoringService` (which credits the day and hands the misses to the coach); a
//  missed word goes to the Hören deck (`HoerenDeckStore`) with the bundled Wiktionary's English.
//  Android's file of the same name stores a `HoerenRoundRecord` and has no dictionary yet.
//

import SwiftData
import SwiftUI

extension DiktatView {
    func saveRound() {
        let round = HoerenRound(kind: .diktat)
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = config.sourceRaw
        round.askedCount = results.count
        round.correctCount = results.filter(\.correct).count
        round.firstPassCount = results.filter(\.firstPass).count
        round.replayCount = results.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.items = results
        HoerenScoringService.save(round, in: modelContext)
    }

    func saveToHoerenDeck(german: String, english: String, sentence: String) {
        HoerenDeckStore.save(german: german, english: english, sentence: sentence, context: modelContext)
    }

    /// The dictionary's English for a missed word, with the article when it's a noun of one gender.
    func dictionaryEntry(_ word: String) -> (english: String, article: String?)? {
        guard let found = WiktionaryValidator.shared.translation(for: word) else { return nil }
        return (english: found.english, article: found.article?.rawValue)
    }
}
