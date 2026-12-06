import SwiftUI
import GermanVoice
@testable import DieKarteiCore
@testable import KarteiStore

/// What a card session runs on: a deck's cards and how an answer is saved on them.
@MainActor
struct CardPlayerDeck: Identifiable {
    let id = UUID()
    /// The deck results and a paused session are kept on.
    let deckID: UUID
    let topic: String
    let cards: [CardRecord]
    /// Leitner's session number: how many results the deck has saved (iOS `quizResults.count`).
    let leitnerSession: Int
    /// The saved result's label (Wortschatz: "3 due · 7 new · A1").
    var subDeckLabel: String? = nil
    let applyAnki: (CardRecord, AnkiRating) -> CardRecord
    let applyLeitner: (CardRecord, Bool) -> CardRecord
    /// A Default-mode answer, stamped when the session ends.
    let noteAnswer: (CardRecord, Bool) -> Void
    /// Saves a finished session's result in place of one row on `deckID`: a practice set of
    /// cards from several decks credits each deck its share (`DeckMixCredit`), as iOS's deck mix.
    /// Gets the session, the cards as played, the seconds and the study mode.
    var saveSession: ((DeckSession, [CardRecord], Int, FlashcardStyle) -> Void)? = nil

    /// One of the learner's decks, saved through `DeckLibrary`.
    static func library(_ deck: DeckRecord) -> CardPlayerDeck {
        let library = DeckLibrary.shared
        return CardPlayerDeck(deckID: deck.id, topic: deck.topic, cards: library.cards(of: deck),
                              leitnerSession: library.results(of: deck).count,
                              applyAnki: { library.rate($0, $1) },
                              applyLeitner: { library.leitner($0, correct: $1) },
                              noteAnswer: { library.note($0, knewIt: $1) })
    }
}

/// A session left half done, kept per deck on this device as iOS keeps it on the deck
/// (`SavedDeck.pausedProgressData`, which never syncs either).
@MainActor
enum PausedSessions {
    static func key(_ deck: UUID) -> String { "cards.paused.\(deck.uuidString)" }

    /// The deck's paused session, if any (the Wortschatz hub's "Paused session" row).
    static func load(_ deck: UUID) -> DeckSessionProgress? {
        guard let data = SharedDefaults.store.data(forKey: key(deck)) else { return nil }
        return try? JSONDecoder().decode(DeckSessionProgress.self, from: data)
    }

    /// The paused session, when it was paused on these cards: a Wortschatz session picks a new
    /// set each time, so another set's place doesn't apply.
    static func load(_ deck: UUID, words: [String]) -> DeckSessionProgress? {
        guard let progress = load(deck), progress.cardIndex < words.count,
              progress.cardGermanWords.map({ $0 == words }) ?? true else { return nil }
        return progress
    }

    static func save(_ progress: DeckSessionProgress, deck: UUID) {
        SharedDefaults.store.set(try? JSONEncoder().encode(progress), forKey: key(deck))
    }

    static func clear(_ deck: UUID) {
        SharedDefaults.store.removeObject(forKey: key(deck))
    }
}

/// The card player, as iOS's `CardDeckView`: a start screen (study mode, front side, shuffle,
/// a paused session to continue), then the cards with the "N / M" counter and the clock, the
/// study mode's buttons (Default ✓ ✗, Anki's four tinted ratings, Leitner's boxes), ‹ › and Next,
/// pause, and a summary with Review Missed and Try Again. The session rules are the core's
/// `DeckSession`.
struct CardPlayerView: View {
    let deck: CardPlayerDeck
    /// The launcher is its own start screen (Wortschatz): begin at once, and Done closes.
    var autoStart = false
    var initialStyle: FlashcardStyle = AnkiSessionRules.flashcardStyle()
    /// Keep a session left half done for the start screen's Continue.
    var keepsPause = true
    /// Go straight back into the paused session (the Wortschatz hub's Resume, iOS `autoResume`).
    var autoResume = false
    /// The summary's Done closes the player rather than going back to the start screen (a
    /// Schreibblatt's practice round, which has its own way on).
    var doneCloses = false
    let onClose: () -> Void

    @Environment(\.colorScheme) var scheme
    @Environment(\.scenePhase) var scenePhase
    @AppStorage(CardStudyPrefs.germanFirstKey) var germanFirst = true
    @AppStorage(CardStudyPrefs.articleQuizKey) var articleQuiz = true
    @AppStorage(CardStudyPrefs.shuffleKey) var shuffle = false
    /// Schreiben · Write the answer: each card asks for its German before it turns (off by default;
    /// the same key as iOS).
    @AppStorage(CardStudyPrefs.writeFaceKey) var writeFace = false
    /// What the Schreiben face asks on each card, by card index (`WriteRecallPlanner.prompts`).
    @State var writePrompts: [Int: WriteRecallPrompt] = [:]
    /// The face's text field has the keyboard: the rating row and arrows step aside.
    @State var writeFieldFocused = false
    /// Phrase cards show one word missing and four choices (iOS's key, on by default).
    @AppStorage(CardStudyPrefs.phraseGapsKey) var phraseGaps = true
    /// The gap each phrase card shows, by card index (`PhraseGapPlanner`), dealt once a session.
    @State var gapQuestions: [Int: PhraseGapQuestion] = [:]
    /// „Passt auch prüfen“: the tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1, iOS's key).
    @AppStorage(TutorScorerPrefs.key) var scorerOn = TutorScorerPrefs.defaultOn
    /// Settings ▸ Developer ▸ Scorer: show the numbers.
    @AppStorage(TutorScorerPrefs.showScoresKey) var showScorerNumbers = false
    /// The scorer's bookkeeping for this session (`DeckScorer`, shared with iOS).
    @State var scorerState = DeckScorerState()
    @State var tutors = TutorStore.shared
    /// PROTOTYPE (UI_POLISH.md Phase 8b): which setup screen (`cards.setupLayout` in defaults.xml).
    @AppStorage(CardSetupLayout.key) var setupLayout: CardSetupLayout = .classic
    /// The compact setup's Options row is open.
    @State var showsSetupOptions = false
    @State var cards: [CardRecord] = []
    @State var style: FlashcardStyle = .default
    @State var autoAdvance = false
    @State var examplesOnGerman = true
    @State var session: DeckSession?
    @State var flipped = false
    /// Set on the first flip of a card, so turning it back shows the article just checked. Held
    /// here, not in the face, because both faces are drawn during a flip.
    @State var revealed = false
    /// Bumped with every reset to the front that isn't a tap. The card is keyed on it, so it comes
    /// back front-up at once: `FlipCard` switches faces at the halfway point even when nothing
    /// animates, which would show a mirrored back for a moment.
    @State var flipEpoch = 0
    @State var sessionStart: Date?
    @State var elapsed = 0
    @State var isPaused = false
    @State var savedProgress: DeckSessionProgress?
    /// Cards whose answer was saved this session (a Wortschatz session left early logs them).
    @State var answered: Set<Int> = []
    /// The deck results count, Leitner's session number; one more after each saved session.
    @State var leitnerSession = 0
    /// The presentation this state belongs to (`CardPlayerDeck.id`).
    @State var loadedFor: UUID?

    var loaded: Bool { loadedFor == deck.id }

    var hasStarted: Bool { session != nil }
    var isSRS: Bool { style != .default }

    var body: some View {
        VStack(spacing: 0) {
            if loaded && cards.isEmpty {
                emptyState
            } else if let session {
                if session.isFinished {
                    summaryScreen(session)
                } else if let index = session.current, cards.indices.contains(index) {
                    ZStack {
                        cardContent(session, index: index)
                        if isPaused { pauseOverlay(index: index) }
                    }
                }
            } else if loaded {
                setupScreen
            }
        }
        .navigationTitle(hasStarted ? "" : "Flashcards")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // A 48 dp tap area each and no gap: with 16 dp gaps Pause's area covered most of
                // Close's (32 dp left), while the icons sat where they sit now.
                HStack(spacing: 0) {
                    Button { close() } label: {
                        Image(systemName: "xmark").spokenAs("Close").minimumTapTarget()
                    }
                    if let session, !session.isFinished {
                        Button { isPaused ? resume() : pause() } label: {
                            Image(systemName: isPaused ? "play.fill" : "pause.fill").spokenAs(isPaused ? "Resume" : "Pause")
                                .minimumTapTarget()
                        }
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                if hasStarted { cardOptionsMenu }
            }
        }
        .onEverySecond {
            if let sessionStart, !isPaused, session?.isFinished == false {
                elapsed = max(0, Int(Date().timeIntervalSince(sessionStart)))
            }
        }
        .onAppear { load() }
        .onDisappear { leave() }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app mid-session keeps the place, as iOS does.
            if phase != .active { keepPlace() }
        }
    }

    // MARK: - Start screen (iOS `setupScreen`)

    var hasExamples: Bool { cards.contains { $0.exampleSentence?.isEmpty == false } }

    var ankiDueCount: Int { cards.filter { AnkiSessionRules.isDue(nextReviewDate: $0.nextReviewDate, now: Date()) }.count }
    var leitnerDueCount: Int {
        cards.filter { LeitnerRules.isDue(box: $0.leitnerBox, sessionNumber: leitnerSession) }.count
    }
    var srsDueCount: Int {
        switch style {
        case .default: cards.count
        case .anki: ankiDueCount
        case .leitner: leitnerDueCount
        }
    }

    var setupScreen: some View {
        ScrollView {
            if setupLayout == .compact {
                compactSetupContent
            } else {
                classicSetupContent
            }
        }
    }

    // MARK: Compact setup (PROTOTYPE, UI_POLISH.md Phase 8b option A)

    var compactSetupContent: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                if !deck.topic.isEmpty {
                    Text(deck.topic)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Text("\(cards.count) cards ready")
                    .font(.title2)
                    .fontWeight(.semibold)
            }

            dueInfo

            startOrContinue

            FlashcardOptionsRow(
                summary: CardSetupMemory.summary(style: style, germanFirst: germanFirst,
                                                 shuffle: shuffle, autoAdvance: autoAdvance),
                isExpanded: $showsSetupOptions
            )

            if showsSetupOptions {
                VStack(spacing: 24) {
                    previewOptions
                }
            }
        }
        .padding(.top, 20)
        .padding(.bottom, 40)
        .padding(.horizontal)
        .frame(maxWidth: .infinity)
    }

    var previewOptions: some View {
        FlashcardPreviewOptionsView(
            flashcardStyle: $style,
            showGermanFirst: $germanFirst,
            showExamplesOnGermanSide: $examplesOnGerman,
            autoAdvance: $autoAdvance,
            shuffle: $shuffle,
            phraseGaps: hasPhraseCards ? $phraseGaps : nil,
            hasExamples: hasExamples,
            writeFace: $writeFace,
            scorer: scorerOptionShows ? $scorerOn : nil,
            scorerCaption: scorerCaption
        )
    }

    @ViewBuilder
    var dueInfo: some View {
        if style == .anki {
            VStack(spacing: 4) {
                Text("\(ankiDueCount) cards due for review")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if ankiDueCount == 0 {
                    Text("All caught up! Come back later.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }

        if style == .leitner { leitnerSetupInfo }
    }

    @ViewBuilder
    var startOrContinue: some View {
        if let savedProgress {
            pausedSessionPrompt(savedProgress)
        } else {
            Button { startTapped() } label: {
                Label(isSRS ? "Start Review" : "Start", decorativeSystemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSRS && srsDueCount == 0)
        }
    }

    /// Start from the setup screen: the compact layout keeps this deck's choices for next time.
    func startTapped() {
        if setupLayout == .compact {
            CardSetupMemory.remember(deck.deckID, style: style, examplesOnGerman: examplesOnGerman)
        }
        begin()
    }

    // MARK: Classic setup (today's screen)

    var classicSetupContent: some View {
            VStack(spacing: 24) {
                ZStack {
                    // The picture's opacity goes on the view, not in the colour: SkipUI paints a
                    // symbol's paths in the foreground colour and then tints the icon with it
                    // again (SrcIn), so a colour at 15 % drew at 15 % × 15 % ≈ 2 %, a blank shape
                    // (UI_POLISH.md Phase 8, `android/a50-setup.png`).
                    Image(systemName: "rectangle.stack.fill")
                        .font(.system(size: 150))
                        .foregroundStyle(Color.accentColor)
                        .opacity(0.15)
                        .accessibilityHidden(true)
                    VStack(spacing: 6) {
                        if !deck.topic.isEmpty {
                            Text(deck.topic)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        Text("\(cards.count) cards ready")
                            .font(.title2)
                            .fontWeight(.semibold)
                    }
                }

                FlashcardPreviewOptionsView(
                    flashcardStyle: $style,
                    showGermanFirst: $germanFirst,
                    showExamplesOnGermanSide: $examplesOnGerman,
                    autoAdvance: $autoAdvance,
                    shuffle: $shuffle,
                    phraseGaps: hasPhraseCards ? $phraseGaps : nil,
                    hasExamples: hasExamples,
                    writeFace: $writeFace,
                    scorer: scorerOptionShows ? $scorerOn : nil,
                    scorerCaption: scorerCaption
                )

                if style == .anki {
                    VStack(spacing: 4) {
                        Text("\(ankiDueCount) cards due for review")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if ankiDueCount == 0 {
                            Text("All caught up! Come back later.")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                if style == .leitner { leitnerSetupInfo }

                startOrContinue
            }
            .padding(.top, 20)
            .padding(.bottom, 40)
            .padding(.horizontal)
            .frame(maxWidth: .infinity)
    }

    var leitnerSetupInfo: some View {
        VStack(spacing: 8) {
            Text("\(leitnerDueCount) cards due for review")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if leitnerDueCount == 0 {
                Text("All caught up! Come back later.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            HStack(spacing: 6) {
                ForEach(LeitnerRules.boxDistribution(cards.map(\.leitnerBox)), id: \.box) { item in
                    VStack(spacing: 2) {
                        Text("\(item.count)")
                            .font(.caption2)
                            .fontWeight(.bold)
                        Text(item.box == 0 ? "New" : "B\(item.box)")
                            .font(.caption2)
                    }
                    .foregroundStyle(Self.boxColor(item.box))
                    .frame(minWidth: 32)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Self.boxColor(item.box).opacity(0.12)))
                }
            }
        }
    }

    func pausedSessionPrompt(_ progress: DeckSessionProgress) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text("You have a paused session")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Card \(progress.cardIndex + 1) of \(cards.count) · \(AnkiSessionRules.clock(progress.elapsedSeconds))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Button { continueSession(progress) } label: {
                Label("Continue", decorativeSystemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Button(role: .destructive) {
                savedProgress = nil
                PausedSessions.clear(deck.deckID)
            } label: {
                Text("Start Fresh").font(.subheadline)
            }
        }
    }

    var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "books.vertical")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("No Cards Selected")
                .font(.title2)
                .fontWeight(.semibold)
            Spacer()
        }
    }

    // MARK: - The cards (iOS `cardContent`)

    func isShowingGerman(_ flipped: Bool) -> Bool { germanFirst != flipped }

    /// Front up again without a flip (see `flipEpoch`), with the article asked afresh.
    func unflip() {
        flipped = false
        revealed = false
        flipEpoch += 1
    }

    func cardContent(_ session: DeckSession, index: Int) -> some View {
        let card = cards[index]
        return VStack(spacing: 0) {
            HStack {
                Spacer()
                Text(session.counter)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(AnkiSessionRules.clock(elapsed))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.top, 8)

            Spacer()

            let writePrompt = writeFace ? writePrompts[index] : nil
            if let writePrompt {
                // Schreiben: the card asks to be written; Aufdecken turns it (`answerWrite`). No
                // flip by hand: the flip card isn't drawn, so nothing names the answer before then.
                WriteAnswerFace(prompt: writePrompt, onTyping: { writeFieldFocused = $0 },
                                alsoFits: alsoFitsCheck(writePrompt)) { outcome in
                    answerWrite(outcome)
                }
                // A card the session brings back (rated Again) sits at a new position: asks afresh.
                .id("write-\(session.position)-\(index)")
            } else if let gap = gapQuestion(index) {
                // A phrase card with one word missing (iOS `PhraseGapCardView`, linked): a pick
                // turns it (`answerGap`).
                gapFace(gap, index: index, session: session)
            } else {
            // Both faces of the card, turned once each (no instant swap, no counter-rotated text).
            // The front keeps its question while it turns away; it shows the checked article only
            // once the card is turned back.
            // Read before the card is built: FlipCard's faces mustn't read animated state.
            let frontRevealed = revealed && !flipped
            let backRevealed = revealed
            FlipCard(isFlipped: $flipped) {
                StudyCardFace(word: card.germanWord, article: card.article, translation: card.englishTranslation,
                              forms: card.formsLine, germanFirst: germanFirst, flipped: false,
                              revealed: frontRevealed)
            } back: {
                StudyCardFace(word: card.germanWord, article: card.article, translation: card.englishTranslation,
                              forms: card.formsLine, germanFirst: germanFirst, flipped: true, revealed: backRevealed)
            }
            .id("\(session.position)-\(index)-\(germanFirst)-\(flipEpoch)")
            .onTapGesture {
                withAnimation(FlipMotion.animation) { flipped.toggle() }
                if flipped { revealed = true }
            }
            .padding(.horizontal)
            }

            // The Schreiben face names the word type in its own cue line.
            if writePrompt == nil, gapQuestion(index) == nil, let wordType = card.wordType, !wordType.isEmpty {
                // Neutral: green/blue here read as das/der next to the word (`neutralPill`).
                Text(wordType.capitalized)
                    .font(.caption)
                    .fontWeight(.medium)
                    .neutralPill()
                    .padding(.top, 8)
            }

            // The example waits with the article: it usually contains it. It keeps its slot on
            // both sides (hidden, not absent), so the column doesn't jump when the card turns.
            // A Schreiben gap already holds the sentence; on a cue it waits for Aufdecken.
            if gapQuestion(index) == nil, let sentence = card.exampleSentence, !sentence.isEmpty,
               writePrompt.map({ $0.kind == .cue }) ?? true {
                let shown = writePrompt != nil
                    ? WriteFaceRules.answerMayShow(asked: true, turned: flipped)
                    : isShowingGerman(flipped) == examplesOnGerman
                        && !(articleQuiz && germanFirst && !flipped && card.article != nil)
                HStack(spacing: 6) {
                    Text(sentence)
                        .font(.subheadline)
                        .italic()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    if examplesOnGerman || writePrompt != nil {
                        Button { GermanVoice.shared.speak(sentence, slow: false) } label: {
                            Image(systemName: "speaker.wave.2.fill").font(.caption).spokenAs("Anhören").minimumTapTarget()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(shown)
                .accessibilityHidden(!shown)
            }

            Spacer()

            // While the Schreiben field has the keyboard, the rating row and the arrows step aside
            // (nothing there to tap before Aufdecken), as on iOS.
            if !(writeFieldFocused && writePrompt != nil) {
            // The rating row holds its place on the front too, so the card doesn't move on a flip.
            Group {
                switch style {
                case .leitner: leitnerButtons(session, card: card)
                case .anki: ankiButtons(session, card: card)
                case .default: quizButtons(session)
                }
            }
            .padding(.bottom, 16)
            .opacity(flipped ? 1 : 0)
            .disabled(!flipped)
            .allowsHitTesting(flipped)
            .accessibilityHidden(!flipped)

            if style == .leitner {
                // In an HStack, or SkipUI stretches the pill across the screen after a flip back.
                HStack {
                    // Neutral on the study screen (box 1 red, box 4 green would read as die/das).
                    Text(LeitnerRules.boxLabel(card.leitnerBox))
                        .font(.caption2)
                        .fontWeight(.medium)
                        .neutralPill()
                }
                .padding(.bottom, 4)
            }

            HStack(spacing: 60) {
                Button { previous() } label: {
                    Image(systemName: "chevron.left.circle.fill").font(.system(size: 44)).spokenAs("Previous card")
                        .minimumTapTarget()
                }
                .disabled(!session.canGoBack)
                if !autoAdvance {
                    Button { advance() } label: {
                        Image(systemName: session.isLastPosition ? "checkmark.circle.fill" : "chevron.right.circle.fill")
                            .font(.system(size: 44))
                            .spokenAs(session.isLastPosition ? "Finish" : "Next card")
                            .minimumTapTarget()
                    }
                    .disabled(!session.canAdvance)
                }
            }
            .buttonStyle(.borderless)
            .padding(.bottom, 24)
            }
        }
        // A resumed or auto-started session skips `begin`, where gaps are dealt.
        .onAppear {
            if writePrompts.isEmpty { prepareWritePrompts() }
            if gapQuestions.isEmpty { prepareGapQuestions() }
            startScorerIfWanted()
        }
        .onChange(of: writeFace) { _, _ in prepareWritePrompts() }
        .onChange(of: phraseGaps) { _, _ in prepareGapQuestions() }
        // A tutor came into memory (the load at Start, or another screen's): vet the gaps ahead.
        .onChange(of: tutors.readyModel) { _, _ in vetGapsIfReady() }
    }

    // MARK: - Schreiben (iOS `CardDeckView+WriteFace`)

    /// Every card's question for this session, dealt by the shared planner so a card asks what it
    /// asks on iOS. Android has no Wiktionary lookup yet (`KasusWiktionary`), so a phrase's verb
    /// is found the planner's fallback way (its last word).
    func prepareWritePrompts() {
        guard writeFace else { writePrompts = [:]; return }
        let recallCards = cards.map { card in
            WriteRecallCard(german: card.germanWord, english: card.englishTranslation, article: card.article,
                            wordType: card.wordType, example: card.exampleSentence)
        }
        let library = DeckLibrary.shared
        let cards = self.cards
        writePrompts = WriteRecallPlanner.prompts(
            for: recallCards,
            trust: { index in
                ExampleTrust.of(example: cards[index].exampleSentence, german: cards[index].germanWord,
                                deckKind: library.deckKind(of: cards[index]))
            },
            isVerb: { KasusWiktionary.partsOfSpeech(of: $0)?.contains("verb") == true })
    }

    /// The face revealed its answer: the card turns so the rating row shows, with the checker's
    /// suggestion chosen (iOS `answerWrite`). Nothing is saved here and auto-advance doesn't fire:
    /// the learner taps the rating (or changes it) and Next applies it, the one SRS write.
    /// Ink doesn't exist here; unsure and capital-only answers choose nothing.
    func answerWrite(_ outcome: WriteFaceOutcome) {
        flipped = true
        revealed = true
        writeFieldFocused = false
        let knew: Bool
        switch outcome.suggestion {
        case .knew: knew = true
        case .didntKnow: knew = false
        case .yourCall: return
        }
        switch style {
        case .anki: _ = session?.pick(knew ? .good : .again)
        case .leitner, .default: _ = session?.mark(knew)
        }
    }

    /// ✗ / ✓ in the tint, outlined until chosen (`RatingPalette`, as on iOS).
    func quizButtons(_ session: DeckSession) -> some View {
        HStack(spacing: 40) {
            Button { mark(false) } label: {
                Image(systemName: session.pickedResult == false ? "xmark.circle.fill" : "xmark.circle")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                    .spokenAs("Didn't know")
                    .minimumTapTarget()
            }
            .accessibilityAddTraits(session.pickedResult == false ? .isSelected : .isButton)
            Button { mark(true) } label: {
                Image(systemName: session.pickedResult == true ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                    .spokenAs("Knew it")
                    .minimumTapTarget()
            }
            .accessibilityAddTraits(session.pickedResult == true ? .isSelected : .isButton)
        }
        .buttonStyle(.borderless)
    }

    func ankiButtons(_ session: DeckSession, card: CardRecord) -> some View {
        var previews: [AnkiRating: String] = [:]
        for preview in SRSScheduling.previewIntervals(for: StudyCard(card)) { previews[preview.rating] = preview.label }
        return VStack(spacing: 8) {
            Text("Only Didn't know counts as a miss. Hard, Good and Easy all mean you knew it.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            HStack(spacing: 12) {
                ForEach(AnkiRating.allCases, id: \.rawValue) { rating in
                    let selected = session.pickedRating == rating
                    let color = Self.ratingColor(rating)
                    Button { pick(rating) } label: {
                        VStack(spacing: 4) {
                            Text(rating.label)
                                .font(.subheadline)
                                .fontWeight(selected ? .bold : .medium)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(previews[rating] ?? "")
                                .font(.caption2)
                        }
                        .ratingTile(color, chosen: selected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : .isButton)
                }
            }
            .padding(.horizontal)
        }
    }

    func leitnerButtons(_ session: DeckSession, card: CardRecord) -> some View {
        HStack(spacing: 20) {
            leitnerButton(correct: false, selected: session.pickedResult == false, box: 1)
            leitnerButton(correct: true, selected: session.pickedResult == true,
                          box: LeitnerRules.nextBox(after: card.leitnerBox))
        }
        .padding(.horizontal)
    }

    func leitnerButton(correct: Bool, selected: Bool, box: Int) -> some View {
        // The tint for both, not green/red: those are das/die on the card above.
        let color = Color.accentColor
        return Button { mark(correct) } label: {
            VStack(spacing: 4) {
                Image(systemName: correct ? (selected ? "checkmark.circle.fill" : "checkmark.circle")
                                          : (selected ? "xmark.circle.fill" : "xmark.circle"))
                    .font(.system(size: 36))
                    .accessibilityHidden(true)
                Text(correct ? "Correct" : "Wrong")
                    .font(.caption)
                    .fontWeight(selected ? .bold : .medium)
                Text("→ Box \(box)")
                    .font(.caption2)
            }
            .ratingTile(color, chosen: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : .isButton)
    }

    /// iOS's text-size menu, the parts Android has: front side, the der / die / das check, and
    /// which side the examples go on.
    var cardOptionsMenu: some View {
        Menu {
            Button { germanFirst = true } label: {
                Label("German first", decorativeSystemImage: germanFirst ? "checkmark" : "textformat")
            }
            Button { germanFirst = false } label: {
                Label("English first", decorativeSystemImage: germanFirst ? "textformat.abc" : "checkmark")
            }
            Button { articleQuiz.toggle() } label: {
                Label("Ask der / die / das first", decorativeSystemImage: articleQuiz ? "checkmark" : "questionmark.circle")
            }
            Button { writeFace.toggle() } label: {
                Label("Schreiben · Write the answer", decorativeSystemImage: writeFace ? "checkmark" : "pencil.line")
            }
            Button { examplesOnGerman = true } label: {
                Label("Examples on German side", decorativeSystemImage: examplesOnGerman ? "checkmark" : "d.circle")
            }
            Button { examplesOnGerman = false } label: {
                Label("Examples on English side", decorativeSystemImage: examplesOnGerman ? "e.circle" : "checkmark")
            }
        } label: {
            Image(systemName: "textformat.size").spokenAs("Card options").minimumTapTarget()
        }
    }

    // MARK: - Pause (iOS `pauseOverlay`)

    func pauseOverlay(index: Int) -> some View {
        ZStack {
            // Swallows taps, as SwiftUI's colour does, so the card underneath can't flip.
            Color.black.opacity(0.65)
                .onTapGesture { }
            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text("Paused")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.white)
                    Text("Card \(index + 1) of \(cards.count) · \(AnkiSessionRules.clock(elapsed))")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                VStack(spacing: 12) {
                    Button { resume() } label: {
                        Label("Resume", decorativeSystemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: 220)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Button { startOver() } label: {
                        Label("Start Over", decorativeSystemImage: "arrow.counterclockwise")
                            .frame(maxWidth: 220)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(Color.white)
                }
            }
            .padding(40)
        }
    }

    // MARK: - Summary (iOS `quizSummaryScreen`)

    func summaryScreen(_ session: DeckSession) -> some View {
        let tally = session.tally
        let percentage = tally.total > 0 ? Int(Double(tally.correct) / Double(tally.total) * 100) : 0
        let isAnki = style == .anki
        return ScrollView {
            VStack(spacing: 24) {
                Image(systemName: percentage >= 80 ? "star.fill" : percentage >= 50 ? "hand.thumbsup.fill" : "book.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(percentage >= 80 ? Color.yellow : percentage >= 50 ? Color.blue : Color.orange)
                    .accessibilityHidden(true)
                    .padding(.top, 20)

                Text(session.isReviewingMissed ? "Review Complete!" : isAnki ? "Session Complete!" : "Quiz Complete!")
                    .font(.title)
                    .fontWeight(.bold)

                if isAnki {
                    VStack(spacing: 0) {
                        Text("\(tally.total)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                        Text(tally.total == 1 ? "card reviewed" : "cards reviewed")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ratingBreakdown(session.firstRatings)
                    Text("Knew \(tally.correct) of \(tally.total) · \(percentage)%")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(tally.correct) / \(tally.total)")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                    Text("\(percentage)%")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }

                Label(AnkiSessionRules.clock(elapsed), decorativeSystemImage: "clock")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                let missed = tally.missed.filter { cards.indices.contains($0) }
                if !missed.isEmpty {
                    VStack(spacing: 8) {
                        Text(isAnki ? "Didn't Know" : "Missed Words")
                            .font(.headline)
                            .padding(.bottom, 4)
                        ForEach(missed, id: \.self) { index in
                            HStack(spacing: 28) {
                                Text(cards[index].germanWord)
                                    .fontWeight(.medium)
                                    .multilineTextAlignment(.trailing)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                                Text(cards[index].englishTranslation)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(ThemeSystemColor.secondaryBackground))
                    .padding(.horizontal)
                }

                VStack(spacing: 12) {
                    Button { reviewMissed() } label: {
                        Label("Review Missed Cards", decorativeSystemImage: "arrow.counterclockwise")
                            .frame(maxWidth: 260)
                    }
                    .buttonStyle(.bordered)
                    .disabled(missed.isEmpty)
                    Button { tryAgain() } label: {
                        Label("Try Again", decorativeSystemImage: "arrow.clockwise")
                            .frame(maxWidth: 260)
                    }
                    .buttonStyle(.bordered)
                    Button { done() } label: {
                        Label("Done", decorativeSystemImage: "checkmark")
                            .frame(maxWidth: 260)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.bottom, 40)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Four ratings don't fit an n / n score: how the session split across them, as a bar and a
    /// count per button (iOS `ankiRatingBreakdown`).
    func ratingBreakdown(_ firstRatings: [Int: AnkiRating]) -> some View {
        var counts: [AnkiRating: Int] = [:]
        for rating in firstRatings.values { counts[rating, default: 0] += 1 }
        let rated = AnkiRating.allCases.filter { counts[$0, default: 0] > 0 }
        let sum = rated.reduce(0) { $0 + counts[$1, default: 0] }
        return VStack(spacing: 12) {
            GeometryReader { geo in
                let usable = max(0, geo.size.width - 2 * CGFloat(max(0, rated.count - 1)))
                HStack(spacing: 2) {
                    ForEach(rated, id: \.rawValue) { rating in
                        Self.ratingColor(rating)
                            .frame(width: sum > 0 ? usable * CGFloat(counts[rating, default: 0]) / CGFloat(sum) : 0)
                    }
                }
            }
            .frame(height: 12)
            .background(Color.secondary.opacity(0.15))
            .clipShape(Capsule())
            .accessibilityHidden(true)

            HStack(spacing: 8) {
                ForEach(AnkiRating.allCases, id: \.rawValue) { rating in
                    let n = counts[rating, default: 0]
                    VStack(spacing: 2) {
                        Text("\(n)")
                            .font(.title2)
                            .fontWeight(.bold)
                        Text(rating.label)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(n > 0 ? Self.ratingColor(rating) : Color.secondary)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Self.ratingColor(rating).opacity(n > 0 ? 0.1 : 0.04)))
                }
            }
        }
        .padding(.horizontal)
    }

    /// One hue at four strengths, shared with iOS (`RatingPalette`).
    static func ratingColor(_ rating: AnkiRating) -> Color { RatingPalette.color(rating) }

    static func boxColor(_ box: Int) -> Color {
        switch LeitnerRules.boxColor(box) {
        case "red": Color.red
        case "orange": Color.orange
        case "yellow": Color.yellow
        case "green": Color.green
        case "blue": Color.blue
        default: Color.gray
        }
    }

    // MARK: - Running the session

    func load() {
        // Once per presentation: Skip keeps a cover's state between presentations.
        guard loadedFor != deck.id else { return }
        loadedFor = deck.id
        cards = deck.cards
        // Another deck's questions don't apply (Skip keeps state between presentations).
        writePrompts = [:]
        writeFieldFocused = false
        gapQuestions = [:]
        scorerState.reset()
        scorerState.loadRequested = false
        leitnerSession = deck.leitnerSession
        style = initialStyle
        // Compact setup (PROTOTYPE, Phase 8b): this deck's last choices, where the launcher left
        // the mode to the app-wide setting.
        if setupLayout == .compact, !autoStart, initialStyle == AnkiSessionRules.flashcardStyle() {
            if let remembered = CardSetupMemory.style(deck.deckID) { style = remembered }
            if let side = CardSetupMemory.examplesOnGerman(deck.deckID) { examplesOnGerman = side }
        }
        autoAdvance = SharedDefaults.store.bool(forKey: AnkiSessionRules.autoAdvanceKey)
        session = nil
        isPaused = false
        answered = []
        savedProgress = keepsPause ? PausedSessions.load(deck.deckID, words: cards.map(\.germanWord)) : nil
        if autoResume, let savedProgress {
            continueSession(savedProgress)
        } else if autoStart, savedProgress == nil, !cards.isEmpty {
            begin()
        }
    }

    func begin() {
        session = DeckSession.start(style: style, nextReviewDates: cards.map(\.nextReviewDate),
                                    leitnerBoxes: cards.map(\.leitnerBox), leitnerSession: leitnerSession,
                                    shuffle: shuffle)
        prepareGapQuestions()
        prepareWritePrompts()
        startClock(from: 0)
        scorerState.loadRequested = false
        startScorerIfWanted()
    }

    func continueSession(_ progress: DeckSessionProgress) {
        savedProgress = nil
        PausedSessions.clear(deck.deckID)
        guard let resumed = DeckSession(resuming: progress, cardCount: cards.count) else { return }
        style = resumed.style
        if let direction = progress.showGermanFirst { germanFirst = direction }
        session = resumed
        startClock(from: progress.elapsedSeconds)
    }

    func startClock(from seconds: Int) {
        elapsed = seconds
        sessionStart = Date().addingTimeInterval(-Double(seconds))
        unflip()
        isPaused = false
    }

    func pick(_ rating: AnkiRating) {
        session?.pick(rating)
        if autoAdvance { advance() }
    }

    func mark(_ correct: Bool) {
        session?.mark(correct)
        if autoAdvance { advance() }
    }

    func advance() {
        guard var current = session else { return }
        let applied = current.advance(repeatMissed: AnkiSessionRules.repeatMissed())
        switch applied {
        case .anki(let index, let rating):
            cards[index] = deck.applyAnki(cards[index], rating)
            answered.insert(index)
        case .leitner(let index, let correct):
            cards[index] = deck.applyLeitner(cards[index], correct)
            answered.insert(index)
        case nil:
            break
        }
        session = current
        unflip()
        if current.isFinished { finish(current) }
    }

    func previous() {
        session?.previous()
        unflip()
    }

    /// The end (iOS `finishQuiz` / `finishAnkiSession` / `finishLeitnerSession`): Default stamps
    /// its answers, the session's result goes on the deck and into today's log; a Review Missed
    /// round only logs its cards and time.
    func finish(_ session: DeckSession) {
        elapsed = max(0, Int(Date().timeIntervalSince(sessionStart ?? Date())))
        let tally = session.tally
        for (index, knew) in session.defaultAnswers where cards.indices.contains(index) {
            deck.noteAnswer(cards[index], knew)
        }
        if !session.isReviewingMissed {
            if let save = deck.saveSession {
                save(session, cards, elapsed, style)
            } else {
                DeckLibrary.shared.saveResult(.cardSession(
                    deck: deck.deckID, correct: tally.correct, total: tally.total, missed: tally.missed,
                    seconds: elapsed, mode: style, ankiRatings: style == .anki ? session.firstRatings : nil,
                    subDeckLabel: deck.subDeckLabel))
            }
            leitnerSession += 1
        }
        StudyLog.shared.record(.cards(tally.total), seconds: elapsed)
        answered = []
        PausedSessions.clear(deck.deckID)
    }

    func pause() {
        isPaused = true
        sessionStart = nil
        keepPlace()
    }

    func resume() {
        sessionStart = Date().addingTimeInterval(-Double(elapsed))
        isPaused = false
    }

    func startOver() {
        PausedSessions.clear(deck.deckID)
        if autoStart {
            onClose()
            return
        }
        session = nil
        isPaused = false
        unflip()
        elapsed = 0
        sessionStart = nil
        savedProgress = nil
    }

    func reviewMissed() {
        session?.reviewMissed()
        startClock(from: 0)
    }

    func tryAgain() {
        session?.tryAgain()
        startClock(from: 0)
    }

    func done() {
        if autoStart || doneCloses {
            onClose()
            return
        }
        session = nil
        unflip()
        elapsed = 0
        sessionStart = nil
    }

    /// Mid-session: the place is kept for Continue (decks), as iOS keeps it on the deck.
    func keepPlace() {
        guard keepsPause, let session, !session.isFinished,
              let progress = session.progress(elapsedSeconds: elapsed, germanFirst: germanFirst,
                                              words: cards.map(\.germanWord)) else { return }
        PausedSessions.save(progress, deck: deck.deckID)
    }

    func close() {
        leave()
        onClose()
    }

    /// Leaving: a deck session keeps its place; one that can't (Wortschatz) logs the cards it
    /// saved and its time, as Android did before there was a pause.
    func leave() {
        guard let session, !session.isFinished else { return }
        if keepsPause {
            keepPlace()
        } else if !answered.isEmpty {
            StudyLog.shared.record(.cards(answered.count), seconds: elapsed)
            answered = []
        }
    }
}
