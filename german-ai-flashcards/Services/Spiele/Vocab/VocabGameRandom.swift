//
//  VocabGameRandom.swift
//  german-ai-flashcards
//
//  Ported from Google AI Edge Gallery (https://github.com/google-ai-edge/gallery),
//  XrLanguageTeacherGameRandom.kt, Copyright 2026 Google LLC, Licensed under the Apache License,
//  Version 2.0; modified for Die Kartei.
//
//  The seeded xorshift64* generator behind Popper and Runner. Both apps run the same engines
//  (DieKarteiCore), so a seed gives the same round on iOS, on Android and in the tests.
//

import Foundation

nonisolated struct VocabGameRandom: Sendable {
    private var state: UInt64

    /// `0` would stay 0 forever, so it is swapped for a fixed non-zero seed (Gallery's rule).
    init(seed: UInt64) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    /// The next 64-bit value.
    mutating func next() -> UInt64 {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        return state &* 0x2545_F491_4F6C_DD1D
    }

    /// A float in `[lower, upper)` from 24 random bits.
    mutating func nextFloat(_ lower: Float, _ upper: Float) -> Float {
        let unit = Float(next() & 0x00FF_FFFF) / 16_777_216
        return lower + unit * (upper - lower)
    }

    /// An integer in `[0, bound)`.
    mutating func nextInt(_ bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        return Int(next() % UInt64(bound))
    }

    /// A Fisher-Yates shuffled copy.
    mutating func shuffled<T>(_ items: [T]) -> [T] {
        var copy = items
        guard copy.count > 1 else { return copy }
        for i in stride(from: copy.count - 1, through: 1, by: -1) {
            let j = nextInt(i + 1)
            if i != j { copy.swapAt(i, j) }
        }
        return copy
    }
}
