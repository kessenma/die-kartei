//
//  DeckScorer.swift
//  german-ai-flashcards
//
//  The tutor as a scorer inside a card deck (docs/ON_DEVICE_AI.md ▸ 1), shared with Android
//  (DieKarteiCore): the session's state (`DeckScorerState`), Passt auch's call
//  (`DeckScorer.alsoFits`), the vetting run over the phrase gaps not yet on screen
//  (`DeckScorer.vet`), and `withTimeout`. The decision rules are `TutorScorer`'s; the deck screens
//  (iOS `CardDeckView+Scorer`, Android `CardPlayerView`) decide when to ask.
//

import Foundation
import Observation
#if os(Android)
import SkipFuse   // Android: @Observable through Skip's registrar, so Compose sees the changes
#endif

/// One deck session's scorer bookkeeping.
@MainActor
@Observable
final class DeckScorerState {
    /// Every phrase card's deal (`PhraseGapPlanner.deals`), for vetting.
    var deals: [Int: PhraseGapPlanner.Deal] = [:]
    /// Gap cards already on screen: their choices never change after that.
    var shownGaps: Set<Int> = []
    /// Gap cards vetted (or given up on) this session.
    var vettedGaps: Set<Int> = []
    /// The numbers behind each vetted deal (Settings ▸ Developer ▸ show the scorer's numbers).
    var gapReadouts: [Int: String] = [:]
    var vetTask: Task<Void, Never>?
    /// The current card, held back while its choices are vetted (the tutor was ready before it
    /// showed): a moment's spinner instead of choices that might change.
    var holding: Int?
    /// The tutor load this session started, so it starts once.
    var loadRequested = false

    func reset() {
        vetTask?.cancel()
        vetTask = nil
        holding = nil
        deals = [:]
        shownGaps = []
        vettedGaps = []
        gapReadouts = [:]
    }
}

@MainActor
enum DeckScorer {
    /// Passt auch gives up after this long (the verdict is then today's).
    static let alsoFitsTimeout: Double = 4
    /// One vetting call gives up after this long (the card keeps today's deal).
    static let vetTimeout: Double = 6

    // MARK: Passt auch (the Schreiben face)

    /// Scores the learner's word and the card's in the gap sentence, the card's English as the user
    /// turn. Nil when the scorer isn't asked (`TutorScorer.alsoFitsWord`), fails or is too slow.
    /// `isGermanWord` is the platform's dictionary check (iOS: the bundled Wiktionary).
    static func alsoFits(prompt: WriteRecallPrompt, result: WrittenAnswerResult,
                         scorer: any TutorScoring, model: MLXModel,
                         isGermanWord: (String) -> Bool,
                         timeout: Double = alsoFitsTimeout) async -> TutorScorer.AlsoFits? {
        guard let word = TutorScorer.alsoFitsWord(prompt: prompt, result: result), let gap = prompt.gap else { return nil }
        let isGerman = isGermanWord(word)
        let candidates = [TutorScorer.sentence(gap, with: word), gap.sentence]
        let user = TutorScorer.request(english: prompt.english)
        let scores = await withTimeout(seconds: timeout) {
            try await scorer.scoreCandidates(user: user, candidates: candidates, model: model)
        }
        guard let scores, scores.count == 2 else { return nil }
        return TutorScorer.alsoFits(word: word, learnerScore: scores[0], cardScore: scores[1], isGermanWord: isGerman)
    }

    // MARK: Vetted choices (the phrase gap face)

    /// The cards in the order they'll come, starting at `current` (it may be on screen already;
    /// vetting skips cards already shown).
    static func vetOrder(playOrder: [Int], from current: Int) -> [Int] {
        guard let start = playOrder.firstIndex(of: current) else { return playOrder }
        return Array(playOrder[start...]) + Array(playOrder[..<start])
    }

    /// Vets the phrase gaps not yet on screen, in play order from the current card, with a ready
    /// scorer, as one task kept in `state.vetTask` (nothing starts while one runs). A vetted deal
    /// goes to `apply` before the card shows: its new question, or nil when its choices can't all
    /// be made clearly wrong (the card becomes a flip card, as when the deck has too few words). A
    /// card already on screen keeps what it shows. `english` gives each card's English;
    /// `stillWanted` is checked before each `apply` (gaps still on); `onVetted` hears every
    /// result (logs).
    static func vet(state: DeckScorerState, playOrder: [Int], current: Int, english: (Int) -> String?,
                    scorer: any TutorScoring, model: MLXModel,
                    stillWanted: @escaping () -> Bool,
                    onVetted: @escaping (Int, PhraseGapPlanner.Deal, TutorScorer.Vetting) -> Void = { _, _, _ in },
                    apply: @escaping (Int, PhraseGapQuestion?) -> Void) {
        guard !state.deals.isEmpty, state.vetTask == nil else { return }
        let order = vetOrder(playOrder: playOrder, from: current)
        let pending = order.filter { state.deals[$0] != nil && !state.vettedGaps.contains($0) }
        guard !pending.isEmpty else { return }
        let englishByCard = Dictionary(uniqueKeysWithValues: pending.map { ($0, english($0)) })
        // The current card isn't on screen yet: hold it until its own vetting is done (bounded by
        // the call's timeout), so its choices never change in front of the learner.
        if pending.first == current, !state.shownGaps.contains(current) { state.holding = current }
        state.vetTask = Task { @MainActor in
            defer { state.vetTask = nil; state.holding = nil }
            for index in pending {
                defer { if state.holding == index { state.holding = nil } }
                guard !Task.isCancelled, let deal = state.deals[index], !state.shownGaps.contains(index) else { continue }
                let user = TutorScorer.request(english: englishByCard[index] ?? nil)
                let vetting = try? await TutorScorer.vet(key: deal.gap.answer, pool: deal.pool) { words in
                    let sentences = words.map {
                        TutorScorer.phrase(tokens: deal.gap.tokens, hiddenIndex: deal.gap.index, answer: deal.gap.answer, with: $0)
                    }
                    guard let scores = await withTimeout(seconds: vetTimeout, {
                        try await scorer.scoreCandidates(user: user, candidates: sentences, model: model)
                    }) else { throw TutorScoringError.timedOut }
                    return scores
                }
                guard !Task.isCancelled, let vetting else { continue }
                state.vettedGaps.insert(index)
                state.gapReadouts[index] = vetting.readout
                onVetted(index, deal, vetting)
                // Too late for a card already on screen: it keeps today's deal.
                guard !state.shownGaps.contains(index), stillWanted() else { continue }
                apply(index, vetting.complete ? deal.question(distractors: vetting.kept) : nil)
            }
        }
    }
}

/// Runs `body`, or gives up after `seconds` (nil). An error is nil too: the caller falls back.
@MainActor
func withTimeout<T: Sendable>(seconds: Double, _ body: @escaping @MainActor () async throws -> T) async -> T? {
    await withTaskGroup(of: T?.self) { group in
        group.addTask { @MainActor in try? await body() }
        group.addTask {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}
