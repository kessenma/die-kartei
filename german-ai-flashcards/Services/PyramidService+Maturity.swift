//
//  PyramidService+Maturity.swift
//  german-ai-flashcards
//
//  When a word counts as learned: the pyramid's two bars, on their own so the shared code
//  (`SchreibblattPractice`, DieKarteiCore) reads the same numbers as the pyramid. Foundation only.
//

import Foundation

extension PyramidService {
    /// Anki's classic maturity bar — three weeks of spacing means a word survived real forgetting.
    nonisolated static let matureIntervalDays = 21
    /// The fast path to the same conclusion: consecutive correct reviews. `SavedCard.repetitions`
    /// resets on a lapse, so this already means "right three times running, right now" — no extra
    /// `lapses == 0` test, which would wrongly exclude a word forgotten once and then relearned.
    nonisolated static let provenRepetitions = 3
}
