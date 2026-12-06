//
//  TutorScorer.swift
//  german-ai-flashcards
//
//  The tutor as a scorer: the rules that turn candidate scores into a decision, shared with
//  Android (DieKarteiCore). The scores come from `TutorScoring` (the model's log-probability of
//  each finished candidate as its own reply to "Übersetze ins Deutsche: <the card's English>").
//  docs/ON_DEVICE_AI.md ▸ 1.
//
//  Measured (docs/on-device-ai/IDEAS.md ▸ 1, 331 bundled keyed gaps, with the English): Gemma 4
//  E2B agrees with the key on 323; when the best candidate leads the second by 3 nats or more it
//  answers 304 with 2 wrong. That lead is the line between "clearly" and "not sure" here.
//
//  Two uses, both only ever make the app kinder than it was:
//   - Passt auch (Schreiben face): a learner's other word that scores about as well as the card's
//     word in a trusted gap sentence is "also fits", and nothing is pre-selected. Open vocabulary
//     is unmeasured, so the margin is small and lives in one constant.
//   - Vetted choices (phrase gap face): a wrong choice that scores within the lead of the key may
//     be right too, so it is swapped for the next one from the pool.
//

import Foundation

nonisolated enum TutorScorer {

    // MARK: Thresholds

    /// The lead (best minus second, in nats) above which the scorer's pick counts as clear.
    /// From the probe: E2B with the English answers 304 of 331 gaps at this lead, 2 of them wrong.
    static let leadThreshold: Double = 3

    /// Passt auch: the learner's word may score at most this far below the card's word (nats).
    /// UNMEASURED: the probe only had closed choices (pronouns, articles, prepositions). Kept
    /// small on purpose, so a word that only roughly fits stays "not the card's word".
    static let alsoFitsMargin: Double = 1

    /// The user turn the candidates answer. With the card's English the probe got 97.6% (E2B);
    /// with a neutral request only 90.6%.
    static func request(english: String?) -> String {
        let english = english?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return english.isEmpty ? neutralRequest : translateLead + english
    }

    static let translateLead = "Übersetze ins Deutsche: "
    static let neutralRequest = "Schreibe einen korrekten deutschen Satz."

    // MARK: Ranking

    struct Ranking: Equatable, Sendable {
        /// The index of the best-scoring candidate.
        var best: Int
        /// Best minus second best (0 with a single candidate).
        var lead: Double
        var isClear: Bool { lead >= TutorScorer.leadThreshold }
    }

    /// The best candidate and its lead; nil for no candidates. Ties go to the earlier candidate.
    static func rank(_ scores: [Double]) -> Ranking? {
        guard let first = scores.indices.first else { return nil }
        var best = first
        for index in scores.indices where scores[index] > scores[best] { best = index }
        let second = scores.indices.filter { $0 != best }.map { scores[$0] }.max()
        return Ranking(best: best, lead: second.map { scores[best] - $0 } ?? 0)
    }

    // MARK: Passt auch (the Schreiben face)

    /// What the scorer said about a learner's other word in the gap sentence.
    struct AlsoFits: Equatable, Sendable {
        /// The learner's word as it went into the sentence.
        var word: String
        var learnerScore: Double
        var cardScore: Double
        /// The bundled dictionary knows the word.
        var isGermanWord: Bool
        /// Show "Passt auch" and pre-select nothing.
        var fits: Bool

        /// The raw numbers, for the readout behind Settings ▸ Developer.
        var readout: String {
            let gap = learnerScore - cardScore
            return "Scorer: „\(word)“ \(TutorScorer.format(learnerScore)) · card \(TutorScorer.format(cardScore))"
                + " · Δ \(TutorScorer.format(gap)) (needs ≥ −\(TutorScorer.format(TutorScorer.alsoFitsMargin)))"
                + (isGermanWord ? "" : " · not in the dictionary")
        }
    }

    /// The learner's word when the scorer may be asked about it, else nil. Only where today's
    /// verdict is "not the card's word" in a scored gap sentence that has English: an ungeprüft
    /// sentence never says wrong anyway, a cue has no sentence, and every closer verdict
    /// (ending, umlaut, a slip) already says what's off. One word of letters (a hyphen allowed).
    static func alsoFitsWord(prompt: WriteRecallPrompt, result: WrittenAnswerResult) -> String? {
        guard prompt.kind == .sentence, prompt.isScored, prompt.gap != nil,
              !prompt.english.trimmingCharacters(in: .whitespaces).isEmpty,
              result.verdict == .differentWord, result.typedArticle == nil else { return nil }
        let word = result.typed
        guard word.count >= 2, !word.contains(" "),
              word.allSatisfy({ $0.isLetter || $0 == "-" }), word.contains(where: \.isLetter) else { return nil }
        return word
    }

    /// The gap sentence with `word` in the gap. At the start of a sentence the word takes the
    /// capital the card's word has there.
    static func sentence(_ gap: LueckenGap, with word: String) -> String {
        var filled = word
        if gap.opensSentence, gap.answer.first?.isUppercase == true, let first = filled.first {
            filled = first.uppercased() + filled.dropFirst()
        }
        return gap.before + filled + gap.after
    }

    /// The decision: a real German word that scores no more than ``alsoFitsMargin`` below the card's.
    static func alsoFits(word: String, learnerScore: Double, cardScore: Double, isGermanWord: Bool) -> AlsoFits {
        let fits = isGermanWord && learnerScore.isFinite && cardScore.isFinite
            && learnerScore >= cardScore - alsoFitsMargin
        return AlsoFits(word: word, learnerScore: learnerScore, cardScore: cardScore,
                        isGermanWord: isGermanWord, fits: fits)
    }

    // MARK: Vetted choices (the phrase gap face)

    /// The phrase with `candidate` in place of the hidden word, punctuation kept; capitalised
    /// where the hidden word was.
    static func phrase(tokens: [String], hiddenIndex: Int, answer: String, with candidate: String) -> String {
        tokens.enumerated().map { index, token in
            guard index == hiddenIndex else { return token }
            var word = candidate
            if answer.first?.isUppercase == true, let first = word.first {
                word = first.uppercased() + word.dropFirst()
            }
            return token.replacingOccurrences(of: answer, with: word)
        }.joined(separator: " ")
    }

    /// One vetted deal: which choices stay, which were swapped out and why.
    struct Vetting: Equatable, Sendable {
        var keyScore: Double
        /// The wrong choices dealt, in pool order.
        var kept: [String]
        /// Choices that scored too close to the key (or above it), with their scores.
        var swapped: [Swap]
        /// Every score asked for, by word.
        var scores: [String: Double]
        /// Enough clearly wrong choices were found.
        var complete: Bool

        struct Swap: Equatable, Sendable {
            var word: String
            var score: Double
        }

        /// One line for the readout: "Dealt mit · für · auf (in −21.3 swapped: key −19.8)".
        var readout: String {
            let swaps = swapped.map { "\($0.word) \(TutorScorer.format($0.score))" }.joined(separator: ", ")
            return "Scorer: key \(TutorScorer.format(keyScore)) · kept \(kept.joined(separator: " · "))"
                + (swapped.isEmpty ? "" : " · swapped \(swaps)")
                + (complete ? "" : " · too few, no gap")
        }
    }

    /// Vets a deal's wrong choices in pool order: the first `need` whose score trails the key's by
    /// at least ``leadThreshold`` are dealt; a closer one is swapped for the next from the pool.
    /// Scores at most `maxScored` pool words (the key comes on top). `score` gets candidate words
    /// (the caller builds the sentences) and returns one score each, in order. Deterministic:
    /// the same pool and the same scores give the same deal.
    static func vet(key: String, pool: [String], need: Int = 3, maxScored: Int = 12,
                    score: ([String]) async throws -> [Double]) async throws -> Vetting {
        var scores: [String: Double] = [:]
        var kept: [String] = []
        var swapped: [Vetting.Swap] = []
        var next = 0
        var keyScore = -Double.infinity
        var first = true
        while kept.count < need, next < min(pool.count, maxScored) {
            let batch = Array(pool[next..<min(next + (need - kept.count), pool.count, maxScored)])
            next += batch.count
            let words = first ? [key] + batch : batch
            let got = try await score(words)
            guard got.count == words.count else { throw TutorScoringError.unsupported }
            var results = Array(got)
            if first {
                keyScore = results.removeFirst()
                scores[key] = keyScore
                first = false
            }
            for (word, value) in zip(batch, results) {
                scores[word] = value
                if keyScore - value >= leadThreshold {
                    kept.append(word)
                } else {
                    swapped.append(.init(word: word, score: value))
                }
            }
        }
        return Vetting(keyScore: keyScore, kept: Array(kept.prefix(need)), swapped: swapped, scores: scores,
                       complete: kept.count >= need)
    }

    static func format(_ value: Double) -> String {
        guard value.isFinite else { return value > 0 ? "∞" : "−∞" }
        return String(format: "%.1f", value).replacingOccurrences(of: "-", with: "−")
    }
}

/// A scorer that answers from a script: the core tests, and the simulator's DEBUG screens (MLX
/// doesn't run in the simulator). `score(user, candidate)` gives each candidate's number.
@MainActor
final class ScriptedTutorScorer: TutorScoring {
    var score: (String, String) -> Double
    /// Every call, for the tests: the user turn and the candidates.
    private(set) var calls: [(user: String, candidates: [String])] = []
    var failure: TutorScoringError?

    init(score: @escaping (String, String) -> Double) {
        self.score = score
    }

    func scoreCandidates(user: String, candidates: [String], model: MLXModel) async throws -> [Double] {
        calls.append((user, candidates))
        if let failure { throw failure }
        return candidates.map { score(user, $0) }
    }
}

/// The scorer's settings (iOS keys; Android reads the same when it gets the scorer).
nonisolated enum TutorScorerPrefs {
    /// "Passt auch prüfen" on the deck's start screen and Settings ▸ Flashcards: a deck with the
    /// Schreiben face or phrase gaps loads a German tutor at Start to score answers. On by default
    /// (Kyle, 2026-12-06: every feature visible with an off switch); shown only with a German
    /// tutor on the device.
    static let key = "cards.scorer"
    static let defaultOn = true
    /// Settings ▸ Developer: show the scorer's raw numbers under the verdict and the gap choices.
    static let showScoresKey = "scorer.showScores"
    /// Settings ▸ Developer: the model the probe runs (an `MLXModel` raw value); empty = the loaded
    /// German tutor, else Gemma 4 E2B.
    static let probeModelKey = "scorer.probeModel"

    /// The order to pick a tutor to load for scoring when none is in memory: E2B first (measured
    /// 97.6%, the smallest Gemma), then E4B (99.1%, but 4 GB), then the Granites (96.1%, 90.0%).
    static let loadOrder: [MLXModel] = [.gemma4_E2B_german, .gemma4_E4B_german, .granite2B_german, .granite41_3B_german]

    /// Which tutor scores: one already in memory if it's a German tutor; else the learner's own
    /// chat tutor when it's a downloaded German tutor; else the first downloaded in `loadOrder`.
    /// Nil when no German tutor is on the device.
    static func tutor(loaded: MLXModel?, preferred: MLXModel?, downloaded: (MLXModel) -> Bool) -> MLXModel? {
        if let loaded, loadOrder.contains(loaded) { return loaded }
        if let preferred, loadOrder.contains(preferred), downloaded(preferred) { return preferred }
        return loadOrder.first(where: downloaded)
    }
}
