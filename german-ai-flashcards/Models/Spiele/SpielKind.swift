//
//  SpielKind.swift
//  german-ai-flashcards
//
//  The three games in the Spiele room. The raw values are stored on every round and every
//  per-word stat, so they are never renamed — the German titles can change freely, these can't.
//

import Foundation

nonisolated enum SpielKind: String, CaseIterable, Identifiable, Sendable {
    case hangman
    case wordSearch
    case fillIn
    /// Popper and Runner (docs/SPRECHSPIELE.md): picture stickers, Tap or Speak.
    case popper
    case runner

    var id: String { rawValue }

    /// The German identity word, which is what the learner sees as the heading.
    var germanTitle: String {
        switch self {
        case .hangman:    "Galgenmännchen"
        case .wordSearch: "Wortsuche"
        case .fillIn:     "Einsetz-Kreuzworträtsel"
        case .popper:     "Popper"
        case .runner:     "Runner"
        }
    }

    var englishTitle: String {
        switch self {
        case .hangman:    "Hangman"
        case .wordSearch: "Word search"
        case .fillIn:     "Fill-in crossword"
        case .popper:     "Popper"
        case .runner:     "Runner"
        }
    }

    /// One line on the launcher row: what the learner does.
    var blurb: String {
        switch self {
        case .hangman:    "Guess the word letter by letter"
        case .wordSearch: "Find the hidden words in the grid"
        case .fillIn:     "Fit the words into the grid"
        case .popper:     "Pop your picture cards: say the word or tap it"
        case .runner:     "Clear the track: say the word before you bump into it"
        }
    }

    var symbol: String {
        switch self {
        case .hangman:    "figure.stand"
        case .wordSearch: "square.grid.3x3.square"
        case .fillIn:     "square.grid.3x3.topleft.filled"
        case .popper:     "sparkles"
        case .runner:     "figure.run"
        }
    }

    /// How long a round takes, for the launcher row.
    var minutes: Int {
        switch self {
        case .hangman:    3
        case .wordSearch: 5
        case .fillIn:     6
        case .popper:     1
        case .runner:     1
        }
    }

    var requirements: GameWordRequirements {
        switch self {
        case .hangman:    HangmanRound.requirements
        case .wordSearch: WordSearchRound.requirements
        case .fillIn:     FillInRound.requirements
        // Tap's (the stricter minimum); the setup screen passes the chosen mode's.
        case .popper, .runner: VocabGameRules.requirements(mode: .tap, picturesOnly: false)
        }
    }

    /// Whether this game can actually build a round from these words. For the grid games this
    /// attempts a real build, so it is not cheap — call it when composing a round, not in a body.
    func canBuild(_ words: [GameWord], seed: UInt64) -> Bool {
        switch self {
        case .hangman:    HangmanRound.canBuild(words, seed: seed)
        case .wordSearch: WordSearchRound.canBuild(words, seed: seed)
        case .fillIn:     FillInRound.canBuild(words, seed: seed)
        case .popper, .runner: true
        }
    }

    /// Popper and Runner, the timed picture games with a Speak mode.
    var isVocabGame: Bool { self == .popper || self == .runner }
}
