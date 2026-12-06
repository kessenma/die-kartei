import SwiftUI

/// The tutor as a scorer in the card player (docs/ON_DEVICE_AI.md ▸ 1): with "Passt auch prüfen"
/// on, a deck with the Schreiben face or phrase gaps loads a German tutor at Start (in the
/// background), then
/// - the Schreiben face asks it whether another word fits a trusted gap sentence too (Passt auch),
/// - the phrase gap face swaps a wrong choice that scores close to the key, before the card shows.
/// No tutor ready: everything works as before.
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
        var timeout = DeckScorer.alsoFitsTimeout
        #if DEBUG
        if scorer is DelayedScorer { timeout = 60 }  // -scorer.debugOpen passtAuchChecking
        #endif
        // The flow is shared with Android (`DeckScorer`); the dictionary is iOS's bundled Wiktionary.
        let fit = await DeckScorer.alsoFits(prompt: prompt, result: result, scorer: scorer, model: model,
                                            isGermanWord: { WiktionaryValidator.shared.partsOfSpeech(of: $0)?.isEmpty == false },
                                            timeout: timeout)
        #if DEBUG
        if let fit { print("[scorer] \(fit.readout) → \(fit.fits ? "Passt auch" : "today's verdict")") }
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
        let cards = cards
        // The run is shared with Android (`DeckScorer.vet`).
        DeckScorer.vet(state: scorerState,
                       playOrder: hasStarted ? currentPlayOrder : Array(cards.indices), current: currentIndex,
                       english: { cards[$0].englishTranslation },
                       scorer: active.scorer, model: active.model,
                       stillWanted: { phraseGaps },
                       onVetted: { index, deal, vetting in
                           #if DEBUG
                           print("[scorer] gap \(index) „\(deal.gap.tokens.joined(separator: " "))“: \(vetting.readout)")
                           #endif
                       },
                       apply: { index, question in gapQuestions[index] = question })
    }

    /// The cards in the order they'll come, starting at `current` (`DeckScorer.vetOrder`).
    static func vetOrder(playOrder: [Int], from current: Int) -> [Int] {
        DeckScorer.vetOrder(playOrder: playOrder, from: current)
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
