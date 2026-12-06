import SwiftUI
@testable import DieKarteiCore
@testable import KarteiStore

// The tutor as a scorer in Android's card player (docs/ON_DEVICE_AI.md ▸ 1), as iOS's
// `CardDeckView+Scorer`: with „Passt auch prüfen“ on, a deck with the Schreiben face or phrase gaps
// loads a German tutor at Start (in the background), then
// - the Schreiben face asks it whether another word fits a trusted gap sentence too (Passt auch),
// - the phrase gap face swaps a wrong choice that scores close to the key, before the card shows.
// No tutor ready: everything works as before. The flow is the core's `DeckScorer`; the rules are
// `TutorScorer`'s. Also the phrase gap face itself (iOS `PhraseGapCardView`, linked), which the
// vetting needs.

extension CardPlayerView {

    // MARK: Which tutor, and whether to use it

    /// The German tutor that would score in this deck: one in memory, the learner's chosen tutor,
    /// or the first on the phone (`TutorScorerPrefs.tutor`). Nil: no German tutor on the phone.
    var scorerTutor: MLXModel? {
        let advice = DeviceCapability.tutorAdvice
        return TutorScorerPrefs.tutor(loaded: tutors.readyModel, preferred: tutors.selected, downloaded: { model in
            tutors.isOnDevice(model) && !advice.refusesLoad(model, optedIn: tutors.allowsOversizedModels)
        })
    }

    /// The deck has the Schreiben face on, or phrase cards with gaps on.
    var deckCouldUseScorer: Bool {
        writeFace || (phraseGaps && hasPhraseCards)
    }

    var hasPhraseCards: Bool {
        cards.contains { CardKind.isPhrase(germanWord: $0.germanWord, article: $0.article, wordType: $0.wordType) }
    }

    /// The start screen shows „Passt auch prüfen“: a German tutor is on the phone and the deck has
    /// something to score.
    var scorerOptionShows: Bool { deckCouldUseScorer && scorerTutor != nil }

    /// The caption under the switch: which tutor it loads.
    var scorerCaption: String {
        let name = scorerTutor?.displayName ?? "the tutor"
        return "Loads \(name) when the deck starts. It checks whether a word you write also fits the sentence, and that only one choice fits a gap."
    }

    /// The scorer to ask right now: the tutor in memory when it's a German tutor and the switch is
    /// on. Nil: today's behaviour.
    var activeScorer: (scorer: any TutorScoring, model: MLXModel)? {
        guard scorerOn, let model = tutors.readyModel, TutorScorerPrefs.loadOrder.contains(model) else { return nil }
        return (tutors, model)
    }

    /// At Start (and on a resumed session): load the tutor in the background when the switch is on
    /// and the deck uses it. Through `TutorStore.loadTutor`, so the phone's memory check applies
    /// and only one tutor is ever in memory.
    func startScorerIfWanted() {
        guard scorerOn, deckCouldUseScorer, !scorerState.loadRequested, let tutor = scorerTutor else { return }
        scorerState.loadRequested = true
        if tutors.readyModel == tutor { vetGapsIfReady(); return }
        guard tutors.state != .loading, tutors.activeGenerations == 0 else { return }
        logger.info("scorer: loading \(tutor.rawValue) for this deck")
        let start = Date()
        Task { @MainActor in
            await tutors.loadTutor(tutor)
            let seconds = String(format: "%.1f", Date().timeIntervalSince(start))
            logger.info("scorer: \(tutors.readyModel == tutor ? "ready in \(seconds) s" : "not loaded: \(tutors.loadFailure ?? "?")")")
            vetGapsIfReady()
        }
    }

    // MARK: Passt auch (the Schreiben face)

    /// The face's question to the tutor, when one is ready: nil hands the face no scorer.
    func alsoFitsCheck(_ prompt: WriteRecallPrompt) -> ((WrittenAnswerResult) async -> TutorScorer.AlsoFits?)? {
        guard let active = activeScorer else { return nil }
        return { result in
            let fit = await DeckScorer.alsoFits(prompt: prompt, result: result, scorer: active.scorer, model: active.model,
                                                isGermanWord: { ScorerWords.isGerman($0) })
            if let fit { logger.info("scorer: \(fit.readout) → \(fit.fits ? "Passt auch" : "today's verdict")") }
            return fit
        }
    }

    // MARK: Phrase gaps (iOS `CardDeckView+CardContent`)

    /// The gap the current card shows, when it is a phrase card with one and gaps are on.
    func gapQuestion(_ index: Int) -> PhraseGapQuestion? {
        guard phraseGaps else { return nil }
        return gapQuestions[index]
    }

    /// Deals every phrase card's gap for this session (`PhraseGapPlanner`), seeded by the deck's
    /// topic as on iOS. Android has no Wiktionary yet, so a phrase's verb is found the planner's
    /// fallback way.
    func prepareGapQuestions() {
        scorerState.reset()
        guard phraseGaps, hasPhraseCards else { gapQuestions = [:]; return }
        let words = cards.map { PhraseGapPlanner.DeckWord(german: $0.germanWord, wordType: $0.wordType) }
        // The deals keep every candidate, so the scorer can swap a choice that may be right too;
        // without a tutor each card gets the first three, as always.
        let deals = PhraseGapPlanner.deals(
            for: words,
            isVerb: { KasusWiktionary.partsOfSpeech(of: $0)?.contains("verb") == true },
            verbPrepositions: PhraseGapPlanner.taughtVerbPrepositions(),
            seed: PhraseGapPlanner.seed(topic: deck.topic)
        )
        scorerState.deals = deals
        gapQuestions = deals.compactMapValues { $0.question() }
        vetGapsIfReady()
    }

    /// Vets the phrase gaps not yet on screen with the ready tutor (`DeckScorer.vet`): a vetted
    /// deal replaces the card's question before it shows; one that can't get three clearly wrong
    /// choices becomes a flip card. No tutor: nothing happens.
    func vetGapsIfReady() {
        guard phraseGaps, let active = activeScorer, !scorerState.deals.isEmpty else { return }
        let cards = cards
        let order = session?.order ?? Array(cards.indices)
        DeckScorer.vet(state: scorerState, playOrder: order, current: session?.current ?? order.first ?? 0,
                       english: { cards.indices.contains($0) ? cards[$0].englishTranslation : nil },
                       scorer: active.scorer, model: active.model,
                       stillWanted: { phraseGaps },
                       onVetted: { index, deal, vetting in
                           logger.info("scorer: gap \(index) „\(deal.gap.tokens.joined(separator: " "))“: \(vetting.readout)")
                       },
                       apply: { index, question in gapQuestions[index] = question })
    }

    /// A gap answered (iOS `answerGap`): the card counts as turned, so the rating row shows, and
    /// the answer becomes the mode's own result. Default and Leitner take it as right or wrong;
    /// Anki takes a wrong answer as Didn't know and leaves Hard / Good / Easy to the learner after
    /// a right one. Auto-advance moves on only after a right answer, once the phrase was seen.
    func answerGap(_ correct: Bool, index: Int) {
        flipped = true
        revealed = true
        switch style {
        case .anki: if !correct { _ = session?.pick(.again) }
        case .leitner, .default: _ = session?.mark(correct)
        }
        guard correct, autoAdvance, style != .anki else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard session?.current == index, flipped else { return }
            advance()
        }
    }

    /// The gap face, or a moment's „checking“ while its choices are vetted.
    @ViewBuilder
    func gapFace(_ gap: PhraseGapQuestion, index: Int, session: DeckSession) -> some View {
        if scorerState.holding == index {
            // The tutor is checking this card's choices (a fraction of a second).
            VStack(spacing: 10) {
                ProgressView()
                Text("Prüfe die Auswahl … · Checking the choices")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 200)
        } else {
            VStack(spacing: 6) {
                PhraseGapCardView(question: gap, english: cards[index].englishTranslation) { _, correct in
                    answerGap(correct, index: index)
                }
                // A card the session brings back (rated Again) asks afresh.
                .id("gap-\(session.position)-\(index)")
                // On screen: the scorer leaves its choices alone from now on.
                .onAppear { scorerState.shownGaps.insert(index) }
                if showScorerNumbers, let readout = scorerState.gapReadouts[index] {
                    TutorScoreReadout(text: readout)
                        .padding(.horizontal)
                }
            }
        }
    }
}

/// Is a typed word German? Passt auch only counts a word the app knows (iOS: the bundled
/// Wiktionary, `WiktionaryValidator`). Android doesn't ship that 42 MB dictionary yet
/// (`KasusWiktionary` answers nil), so it falls back to the Goethe A1–B1 lists the app ships: their
/// words and every word of their example sentences (so common inflected forms count too).
@MainActor
enum ScorerWords {
    static func isGerman(_ word: String) -> Bool {
        if let parts = KasusWiktionary.partsOfSpeech(of: word) { return !parts.isEmpty }
        return known.contains(word.lowercased())
    }

    static let known: Set<String> = {
        var out: Set<String> = []
        struct Entry: Decodable { var word: String; var example: String? }
        for name in ["a1_vocabulary", "a2_vocabulary", "b1_vocabulary"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let entries = try? JSONDecoder().decode([Entry].self, from: data) else { continue }
            for entry in entries {
                for text in [entry.word, entry.example ?? ""] {
                    for token in text.split(whereSeparator: { !($0.isLetter || $0 == "-") }) where token.count >= 2 {
                        out.insert(token.lowercased())
                    }
                }
            }
        }
        return out
    }()
}
