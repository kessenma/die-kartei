//
//  HangmanRun.swift
//  german-ai-flashcards
//
//  One Galgenmännchen round in play: the word on screen and how every finished word went.
//  Shared with the Android app (DieKarteiCore), so both apps count a round the same way.
//
//  The summary is a `HangmanRoundSummary` value made when the last word is banked, and the
//  play view presents exactly that value. It used to read the outcomes through a sheet that
//  was opened in the same tap that banked the last word, and showed the round without it
//  („13/19 gelöst“ after 20 words).
//

import Foundation

struct HangmanRun {
    /// The words for the round, in the order they're asked. Never empty.
    let words: [GameWord]
    private(set) var index = 0
    /// The word on screen.
    var state: HangmanState
    /// One entry per word finished and banked, in order.
    private(set) var outcomes: [SpieleWordOutcome] = []
    /// Set once the last word is banked.
    private(set) var isFinished = false

    /// `openingGuesses` are pressed on the first word before it's shown (DEBUG launch arguments).
    init(words: [GameWord], openingGuesses: [Character] = []) {
        precondition(!words.isEmpty, "A Galgenmännchen round needs a word")
        self.words = words
        var opening = HangmanState(word: words[0])
        for letter in openingGuesses { opening.guess(letter) }
        state = opening
    }

    var word: GameWord { state.word }
    /// „Wort x von y“.
    var number: Int { index + 1 }
    var isLastWord: Bool { index + 1 >= words.count }

    /// Banks the word on screen, which must be over, and shows the next. Returns true when that
    /// was the last word: the round is finished and `outcomes` holds every word. A finished
    /// round banks nothing more.
    @discardableResult
    mutating func advance() -> Bool {
        guard !isFinished else { return true }
        guard state.isOver else { return false }
        outcomes.append(SpieleWordOutcome(word: state.word, solved: state.isWon,
                                          clean: state.isCleanWin, misses: state.missCount))
        guard !isLastWord else {
            isFinished = true
            return true
        }
        index += 1
        state = HangmanState(word: words[index])
        return false
    }

    /// What the round hands to persistence. A word abandoned mid-guess isn't in it either way:
    /// it was neither solved nor failed.
    func result(session: HangmanSession, durationSeconds: Int) -> SpieleRoundResult {
        SpieleRoundResult(kind: .hangman, topic: session.topic, deckID: session.deckID,
                          outcomes: outcomes, durationSeconds: durationSeconds,
                          toppedUp: session.toppedUp)
    }

    /// The summary of the banked words.
    var summary: HangmanRoundSummary { HangmanRoundSummary(outcomes: outcomes) }
}

/// What the summary sheet shows: the outcomes as they were when the round ended.
struct HangmanRoundSummary: Identifiable {
    let id = UUID()
    let outcomes: [SpieleWordOutcome]

    var solved: Int { outcomes.count { $0.solved } }
    var clean: Int { outcomes.count { $0.clean } }
    /// „13/20“ for the „gelöst“ stat.
    var solvedLine: String { "\(solved)/\(outcomes.count)" }
}
