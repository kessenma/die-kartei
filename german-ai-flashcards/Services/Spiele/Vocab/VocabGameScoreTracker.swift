//
//  VocabGameScoreTracker.swift
//  german-ai-flashcards
//
//  Ported from Google AI Edge Gallery (https://github.com/google-ai-edge/gallery),
//  XrLanguageTeacherVocabGameScoreTracker.kt, Copyright 2026 Google LLC, Licensed under the
//  Apache License, Version 2.0; modified for Die Kartei.
//
//  Popper's and Runner's points: 10 a clear, +20 the first time a word is cleared in the round,
//  times the streak multiplier (1× for 1–2 in a row, 2× from 3, 3× from 6, 4× from 10). Breadth
//  pays more than farming one word, and a miss only resets the streak. Points are the game's own
//  score; what the app logs as study is `VocabGameOutcomes` (words, never points).
//

import Foundation

nonisolated struct VocabGameScoreAward: Equatable, Sendable {
    var pointsAwarded: Int
    var multiplier: Int
    var streak: Int
    var bestStreak: Int
    var isFirstClearOfWord: Bool
    var totalScore: Int
    var correctCount: Int
    var uniqueWordCount: Int
}

nonisolated struct VocabGameScoreTracker: Sendable {
    static let pointsPerCorrectAnswer = 10
    static let uniqueWordBonusPoints = 20
    static let maxStreakMultiplier = 4

    private(set) var seenKeys: Set<String> = []
    private(set) var correctCount = 0
    private(set) var totalScore = 0
    private(set) var streak = 0
    private(set) var bestStreak = 0

    var uniqueWordCount: Int { seenKeys.count }
    var streakMultiplier: Int { Self.multiplier(forStreak: streak) }

    static func multiplier(forStreak streak: Int) -> Int {
        switch streak {
        case 10...: 4
        case 6...:  3
        case 3...:  2
        default:    1
        }
    }

    /// A clear of the word keyed `key` (the `GameWord.id`, so the same word from two cards earns
    /// its bonus once).
    mutating func recordCorrectAnswer(key: String) -> VocabGameScoreAward {
        let isFirst = seenKeys.insert(key).inserted
        streak += 1
        bestStreak = max(bestStreak, streak)
        let multiplier = Self.multiplier(forStreak: streak)
        let points = (Self.pointsPerCorrectAnswer + (isFirst ? Self.uniqueWordBonusPoints : 0)) * multiplier
        correctCount += 1
        totalScore += points
        return VocabGameScoreAward(pointsAwarded: points, multiplier: multiplier, streak: streak,
                                   bestStreak: bestStreak, isFirstClearOfWord: isFirst,
                                   totalScore: totalScore, correctCount: correctCount,
                                   uniqueWordCount: seenKeys.count)
    }

    /// A miss, a sticker gone unpopped, a bump: the streak ends, the rest stays.
    mutating func resetStreak() { streak = 0 }
}
