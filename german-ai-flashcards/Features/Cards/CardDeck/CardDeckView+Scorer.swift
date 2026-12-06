import SwiftUI

/// The tutor as a scorer in the card player (docs/ON_DEVICE_AI.md ▸ 1): with "Passt auch prüfen"
/// on, a deck with the Schreiben face or phrase gaps loads a German tutor at Start (in the
/// background), then
/// - the Schreiben face asks it whether another word fits a trusted gap sentence too (Passt auch),
/// - the phrase gap face swaps a wrong choice that scores close to the key, before the card shows.
/// No tutor ready: everything works as before.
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

extension CardDeckView {

    // MARK: Which tutor, and whether to use it

    /// The German tutor that would score in this deck: one in memory, the learner's chat tutor, or
    /// the first downloaded (`TutorScorerPrefs.tutor`). Nil: no German tutor on the device.
    var scorerTutor: MLXModel? {
        TutorScorerPrefs.tutor(loaded: mlxService.loadedModel, preferred: modelManager?.selectedChatModel,
                               downloaded: { $0.isDownloaded && DeviceCapability.mayRun($0) })
    }

    /// The start screen shows "Passt auch prüfen": a German tutor is on the device (DEBUG: or a
    /// canned scorer stands in) and the deck has something to score.
    var scorerOptionShows: Bool {
        guard deckCouldUseScorer else { return false }
        #if DEBUG
        if ScorerDebug.canned != nil { return true }
        #endif
        return scorerTutor != nil
    }

    /// The deck has the Schreiben face on, or phrase cards with gaps on.
    var deckCouldUseScorer: Bool {
        writeFace || (phraseGaps && cards.contains { CardKind.isPhrase($0) })
    }

    /// The caption under the switch: which tutor it loads.
    var scorerCaption: String {
        #if DEBUG
        if ScorerDebug.canned != nil { return "Loads Gemma 4 E2B (canned scores for this debug run) when the deck starts. It checks whether a word you write also fits the sentence, and that only one choice fits a gap." }
        #endif
        let name = scorerTutor?.displayName ?? "the tutor"
        return "Loads \(name) when the deck starts. It checks whether a word you write also fits the sentence, and that only one choice fits a gap."
    }

    /// The scorer to ask right now, with its model: the tutor in memory when it's a German tutor
    /// and the switch is on (DEBUG: a canned scorer). Nil: today's behaviour.
    var activeScorer: (scorer: any TutorScoring, model: MLXModel)? {
        guard scorerOn else { return nil }
        #if DEBUG
        if let canned = ScorerDebug.canned { return (canned, .gemma4_E2B_german) }
        #endif
        guard let model = mlxService.loadedModel, TutorScorerPrefs.loadOrder.contains(model) else { return nil }
        return (mlxService, model)
    }

    /// At Start (and on a resumed session): load the tutor in the background when the switch is on
    /// and the deck uses it. The load goes through `loadModel`, so the memory budget, the
    /// one-heavy-resident rule and "no tutor while pictures are drawn" all apply. The simulator
    /// has no MLX: nothing loads there.
    func startScorerIfWanted() {
        guard scorerOn, deckCouldUseScorer, !scorerState.loadRequested else { return }
        #if DEBUG
        if ScorerDebug.canned != nil { vetGapsIfReady(); return }
        #endif
        #if targetEnvironment(simulator)
        return
        #else
        guard let tutor = scorerTutor else { return }
        scorerState.loadRequested = true
        if mlxService.loadedModel == tutor { vetGapsIfReady(); return }
        guard !mlxService.isLoading, !mlxService.isGenerating else { return }
        #if DEBUG
        print("[scorer] loading \(tutor.rawValue) for this deck")
        #endif
        Task { @MainActor in
            await mlxService.loadModel(tutor)
            #if DEBUG
            print("[scorer] \(mlxService.loadedModel == tutor ? "ready" : "not loaded: \(mlxService.loadError ?? "?")")")
            #endif
            vetGapsIfReady()
        }
        #endif
    }

    // MARK: Passt auch (the Schreiben face)

    /// The face's question to the tutor, when one is ready: nil hands the face no scorer.
    var alsoFitsCheck: ((WrittenAnswerResult) async -> TutorScorer.AlsoFits?)? {
        guard let active = activeScorer, let prompt = currentWritePrompt else { return nil }
        return { result in await Self.alsoFits(prompt: prompt, result: result, scorer: active.scorer, model: active.model) }
    }

    /// Scores the learner's word and the card's in the gap sentence, the card's English as the user
    /// turn. Gives up after a few seconds (the verdict is then today's).
    static func alsoFits(prompt: WriteRecallPrompt, result: WrittenAnswerResult,
                         scorer: any TutorScoring, model: MLXModel) async -> TutorScorer.AlsoFits? {
        guard let word = TutorScorer.alsoFitsWord(prompt: prompt, result: result), let gap = prompt.gap else { return nil }
        let isGerman = WiktionaryValidator.shared.partsOfSpeech(of: word)?.isEmpty == false
        let candidates = [TutorScorer.sentence(gap, with: word), gap.sentence]
        let user = TutorScorer.request(english: prompt.english)
        var timeout = 4.0
        #if DEBUG
        if scorer is DelayedScorer { timeout = 60 }  // -scorer.debugOpen passtAuchChecking
        #endif
        let scores = await withTimeout(seconds: timeout) {
            try await scorer.scoreCandidates(user: user, candidates: candidates, model: model)
        }
        guard let scores, scores.count == 2 else { return nil }
        let fit = TutorScorer.alsoFits(word: word, learnerScore: scores[0], cardScore: scores[1], isGermanWord: isGerman)
        #if DEBUG
        print("[scorer] \(fit.readout) → \(fit.fits ? "Passt auch" : "today's verdict")")
        #endif
        return fit
    }

    // MARK: Vetted choices (the phrase gap face)

    /// Vets the phrase gaps not yet on screen, in play order from the current card, with the
    /// ready tutor. A vetted deal replaces the card's question before it shows; a card whose
    /// choices can't all be made clearly wrong becomes a flip card, as when the deck has too few
    /// words. A card already on screen keeps what it shows. No tutor: nothing happens.
    func vetGapsIfReady() {
        guard phraseGaps, let active = activeScorer, !scorerState.deals.isEmpty else { return }
        guard scorerState.vetTask == nil else { return }
        let order = Self.vetOrder(playOrder: hasStarted ? currentPlayOrder : Array(cards.indices), from: currentIndex)
        let pending = order.filter { scorerState.deals[$0] != nil && !scorerState.vettedGaps.contains($0) }
        guard !pending.isEmpty else { return }
        let english = Dictionary(uniqueKeysWithValues: pending.map { ($0, cards[$0].englishTranslation) })
        let state = scorerState
        // The current card isn't on screen yet: hold it until its own vetting is done (bounded by
        // the call's timeout), so its choices never change in front of the learner.
        if pending.first == currentIndex, !state.shownGaps.contains(currentIndex) { state.holding = currentIndex }
        state.vetTask = Task { @MainActor in
            defer { state.vetTask = nil; state.holding = nil }
            for index in pending {
                defer { if state.holding == index { state.holding = nil } }
                guard !Task.isCancelled, let deal = state.deals[index], !state.shownGaps.contains(index) else { continue }
                let user = TutorScorer.request(english: english[index])
                let vetting = try? await TutorScorer.vet(key: deal.gap.answer, pool: deal.pool) { words in
                    let sentences = words.map {
                        TutorScorer.phrase(tokens: deal.gap.tokens, hiddenIndex: deal.gap.index, answer: deal.gap.answer, with: $0)
                    }
                    guard let scores = await withTimeout(seconds: 6, {
                        try await active.scorer.scoreCandidates(user: user, candidates: sentences, model: active.model)
                    }) else { throw TutorScoringError.timedOut }
                    return scores
                }
                guard !Task.isCancelled, let vetting else { continue }
                state.vettedGaps.insert(index)
                state.gapReadouts[index] = vetting.readout
                #if DEBUG
                print("[scorer] gap \(index) „\(deal.gap.tokens.joined(separator: " "))“: \(vetting.readout)")
                #endif
                // Too late for a card already on screen: it keeps today's deal.
                guard !state.shownGaps.contains(index), phraseGaps else { continue }
                if vetting.complete {
                    gapQuestions[index] = deal.question(distractors: vetting.kept)
                } else {
                    gapQuestions[index] = nil
                }
            }
        }
    }

    /// The cards in the order they'll come, starting at `current` (it may be on screen already;
    /// vetting skips cards already shown).
    static func vetOrder(playOrder: [Int], from current: Int) -> [Int] {
        guard let start = playOrder.firstIndex(of: current) else { return playOrder }
        return Array(playOrder[start...]) + Array(playOrder[..<start])
    }

    /// The order this session plays: the SRS queue or the classic order.
    var currentPlayOrder: [Int] {
        isSRSMode ? ankiDueIndices : playOrder
    }

    /// The gap card is on screen: its choices stay as they are.
    func noteGapShown(_ index: Int) {
        scorerState.shownGaps.insert(index)
    }
}

/// Runs `body`, or gives up after `seconds` (nil). An error is nil too: the caller falls back.
@MainActor
func withTimeout<T: Sendable>(seconds: Double, _ body: @escaping @MainActor () async throws -> T) async -> T? {
    await withTaskGroup(of: T?.self) { group in
        group.addTask { @MainActor in try? await body() }
        group.addTask {
            try? await Task.sleep(for: .seconds(seconds))
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}

/// The scorer's raw numbers under a verdict or a gap (Settings ▸ Developer ▸ show the numbers).
struct TutorScoreReadout: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.monospaced())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.yellow.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel("Scorer numbers: \(text)")
    }
}
