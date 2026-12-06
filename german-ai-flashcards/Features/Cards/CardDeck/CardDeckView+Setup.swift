import SwiftUI

extension CardDeckView {

    @ViewBuilder
    var setupScreen: some View {
        ScrollView {
            if setupLayout == .compact {
                compactSetupContent
            } else {
                classicSetupContent
            }
        }
        .defaultScrollAnchor(Self.debugSetupAnchor)
        .navigationDestination(isPresented: $showWordTable) {
            DeckWordTableView(
                title: topic.isEmpty ? "Flashcards" : topic,
                cards: localCards.isEmpty ? cards : localCards,
                savedCards: savedCards
            )
        }
        .sheet(isPresented: $showValidationInfo) {
            ValidationInfoSheet()
        }
        .sheet(isPresented: $showCorrectionSheet) {
            ValidationReviewView(
                cards: $localCards,
                validationResults: $localValidationResults,
                onApplyCorrection: { index, article in applyCorrection(at: index, newArticle: article) }
            )
        }
    }

    /// `-cards.debugSetupScroll bottom` (DEBUG): the start screen opens scrolled to its end, so the
    /// options under the switches can be screenshotted on a simulator that can't scroll.
    static var debugSetupAnchor: UnitPoint? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "cards.debugSetupScroll") == "bottom" ? .bottom : nil
        #else
        nil
        #endif
    }

    // MARK: - Compact setup (PROTOTYPE, UI_POLISH.md Phase 8b option A)

    /// The deck, Start, and an "Options" row over today's choices, which are remembered per deck
    /// (`CardSetupMemory`). `-cards.setupLayout compact`.
    @ViewBuilder
    var compactSetupContent: some View {
        VStack(spacing: 20) {
            if onward != nil, finishedARound {
                VStack(spacing: 8) {
                    onwardButton
                    Text("Or practice these cards again below.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 6) {
                if !topic.isEmpty {
                    Text(topic)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Text("\(cards.count) cards ready")
                    .font(.title2)
                    .fontWeight(.semibold)
            }

            pictureReportBanner

            srsDueInfo

            if let progress = savedProgress {
                pausedSessionPrompt(progress)
            } else {
                startButton
            }

            FlashcardOptionsRow(
                summary: CardSetupMemory.summary(style: localStyle, germanFirst: showGermanFirst,
                                                 shuffle: shuffleCards, autoAdvance: localAutoAdvance),
                isExpanded: $showsSetupOptions
            )

            if showsSetupOptions {
                VStack(spacing: 24) {
                    previewOptions
                    cardSettingsButton
                }
            }

            if !localValidationResults.isEmpty {
                validationSummary
            }

            illustrateDeckRow

            if let savedDeck { MacPictureHandoffRow(deck: savedDeck) }   // MAC-PICTURES

            if let savedDeck { DeckSourceDocumentRow(deck: savedDeck) }
        }
        .padding(.top, 20)
        .padding(.bottom, 120)
        .padding(.horizontal)
    }

    /// Compact setup: the deck's last choices replace the app-wide study mode on open.
    func applyRememberedSetup() {
        // Only where the launcher left the mode to the app-wide setting (a due-cards review that
        // asks for Anki keeps Anki).
        guard setupLayout == .compact, flashcardStyle == AnkiSessionRules.flashcardStyle() else { return }
        if let style = CardSetupMemory.style(deckUUID) { localStyle = style }
        if let side = CardSetupMemory.examplesOnGerman(deckUUID) { showExamplesOnGermanSide = side }
    }

    @ViewBuilder
    var pictureReportBanner: some View {
        if let deckUUID,
           DeckIllustrationService.shared.illustratingDeckUUID != deckUUID,
           let report = PictureRunReports.shared.report(for: deckUUID) {
            PictureRunReportBanner(
                report: report,
                retryHint: "Illustrate this deck",
                onDismiss: { PictureRunReports.shared.clear(deckUUID) }
            )
            .padding(.horizontal)
        }
    }

    var previewOptions: some View {
        FlashcardPreviewOptionsView(
            flashcardStyle: $localStyle,
            showGermanFirst: $showGermanFirst,
            showExamplesOnGermanSide: $showExamplesOnGermanSide,
            autoAdvance: $localAutoAdvance,
            shuffle: $shuffleCards,
            phraseGaps: cards.contains { CardKind.isPhrase($0) } ? $phraseGaps : nil,
            writeAfterMiss: CardStudyPrefs.writeAfterMissAvailable ? $writeAfterMiss : nil,
            hasExamples: hasExamples,
            cards: cards,
            onShowWords: { showWordTable = true },
            writeFace: $writeFace,
            writeOptions: AnyView(writeOptionsSection),
            scorer: scorerOptionShows ? $scorerOn : nil,
            scorerCaption: scorerCaption
        )
    }

    @ViewBuilder
    var cardSettingsButton: some View {
        if modelManager != nil {
            Button {
                showCardSettings = true
            } label: {
                Label("Card settings…", systemImage: "slider.horizontal.3")
                    .font(.subheadline)
            }
        }
    }

    @ViewBuilder
    var srsDueInfo: some View {
        if isAnkiMode {
            let dueCount = savedCards.filter { card in
                guard let next = card.nextReviewDate else { return true }
                return next <= .now
            }.count

            VStack(spacing: 4) {
                Text("\(dueCount) cards due for review")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if dueCount == 0 {
                    Text("All caught up! Come back later.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }

        if isLeitnerMode {
            leitnerSetupInfo
        }
    }

    // MARK: - Classic setup (today's screen)

    @ViewBuilder
    var classicSetupContent: some View {
            VStack(spacing: 24) {
                // Back here from a finished round's Done: the launcher's way on comes first, and
                // going again is everything below it.
                if onward != nil, finishedARound {
                    VStack(spacing: 8) {
                        onwardButton
                        Text("Or practice these cards again below.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                ZStack {
                    Image(systemName: "rectangle.stack.fill")
                        .font(.system(size: 150))
                        .foregroundStyle(.tint.opacity(0.15))

                    VStack(spacing: 6) {
                        if !topic.isEmpty {
                            Text(topic)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }

                        Text("\(cards.count) cards ready")
                            .font(.title2)
                            .fontWeight(.semibold)
                    }
                }

                // Up top rather than beside the Illustrate button: a run that stopped on an empty
                // OpenRouter account should be the first thing seen, and a revoked key hides the
                // button's whole row.
                if let deckUUID,
                   DeckIllustrationService.shared.illustratingDeckUUID != deckUUID,
                   let report = PictureRunReports.shared.report(for: deckUUID) {
                    PictureRunReportBanner(
                        report: report,
                        retryHint: "Illustrate this deck",
                        onDismiss: { PictureRunReports.shared.clear(deckUUID) }
                    )
                    .padding(.horizontal)
                }

                if !localValidationResults.isEmpty {
                    validationSummary
                }

                FlashcardPreviewOptionsView(
                    flashcardStyle: $localStyle,
                    showGermanFirst: $showGermanFirst,
                    showExamplesOnGermanSide: $showExamplesOnGermanSide,
                    autoAdvance: $localAutoAdvance,
                    shuffle: $shuffleCards,
                    phraseGaps: cards.contains { CardKind.isPhrase($0) } ? $phraseGaps : nil,
                    writeAfterMiss: CardStudyPrefs.writeAfterMissAvailable ? $writeAfterMiss : nil,
                    hasExamples: hasExamples,
                    cards: cards,
                    onShowWords: { showWordTable = true },
                    writeFace: $writeFace,
                    writeOptions: AnyView(writeOptionsSection),
                    scorer: scorerOptionShows ? $scorerOn : nil,
                    scorerCaption: scorerCaption
                )

                if modelManager != nil {
                    Button {
                        showCardSettings = true
                    } label: {
                        Label("Card settings…", systemImage: "slider.horizontal.3")
                            .font(.subheadline)
                    }
                }

                illustrateDeckRow

                if let savedDeck { MacPictureHandoffRow(deck: savedDeck) }   // MAC-PICTURES

                if let savedDeck { DeckSourceDocumentRow(deck: savedDeck) }

                if isAnkiMode {
                    let dueCount = savedCards.filter { card in
                        guard let next = card.nextReviewDate else { return true }
                        return next <= .now
                    }.count

                    VStack(spacing: 4) {
                        Text("\(dueCount) cards due for review")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if dueCount == 0 {
                            Text("All caught up! Come back later.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if isLeitnerMode {
                    leitnerSetupInfo
                }

                if let progress = savedProgress {
                    pausedSessionPrompt(progress)
                } else {
                    startButton
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 120)
            .padding(.horizontal)
    }

    // MARK: - Illustrate this deck

    /// The picture controls for this deck: the style the next pictures are drawn in, an offer to
    /// draw the cards that don't have one yet, and a redraw for decks that are already illustrated
    /// but in a style the learner has since changed their mind about.
    ///
    /// Unlike before, this stays on screen once every card has a picture — a style you can't apply
    /// to a finished deck isn't much of a setting.
    @ViewBuilder
    var illustrateDeckRow: some View {
        let service = DeckIllustrationService.shared
        if PictureEngine.isReady,
           let deckUUID,
           savedDeck?.isBrowsableContent == true,
           !savedCards.isEmpty {

            let missingCount = savedCards.filter { $0.imageFileName == nil }.count
            let drawnCount = savedCards.count - missingCount

            VStack(spacing: 12) {
                CardImageStyleRow(mlxService: mlxService)
                    .frame(maxWidth: 320)

                if service.illustratingDeckUUID == deckUUID {
                    ProgressView(value: service.progress)
                    HStack {
                        Text("Picture \(min(service.completedCount + 1, service.totalCount)) of \(service.totalCount)…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Stop") { service.stop() }
                            .font(.caption)
                    }
                    // The run is the app's, not this screen's: say so, since staying put is what
                    // a progress bar on the screen you started it from suggests.
                    Label("Keeps drawing in the background. Start studying, close this deck or switch apps; the pictures land on their cards as they finish, and a note says when they're done.",
                          systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                } else {
                    if missingCount > 0 {
                        Button {
                            launchIllustration(deckUUID: deckUUID, redrawAll: false)
                        } label: {
                            Label("Illustrate this deck", systemImage: "photo.on.rectangle.angled")
                                .font(.subheadline)
                        }
                        .buttonStyle(.bordered)
                        .disabled(service.isRunning)

                        Text("Draws a picture for each of the \(missingCount) cards without one, \(PictureEngine.drawnWherePhrase)\(PictureEngine.costPhrase(pictures: missingCount)). It draws in the background, so you can start studying or leave this screen.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if drawnCount > 0 {
                        Button {
                            confirmingRedraw = true
                        } label: {
                            Label("Redraw in this style", systemImage: "arrow.triangle.2.circlepath")
                                .font(.subheadline)
                        }
                        .buttonStyle(.bordered)
                        .disabled(service.isRunning)

                        Text("Replaces all \(savedCards.count) pictures using the style above.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal)
            .alert("Redraw every picture?", isPresented: $confirmingRedraw) {
                Button("Cancel", role: .cancel) {}
                Button("Redraw", role: .destructive) {
                    launchIllustration(deckUUID: deckUUID, redrawAll: true)
                }
            } message: {
                Text("The \(drawnCount) pictures this deck already has are replaced with new ones in your current style. You can stop partway; whatever has been redrawn stays.")
            }
        }
    }

    private func launchIllustration(deckUUID: UUID, redrawAll: Bool) {
        DeckIllustrationService.launch(
            deckUUID: deckUUID,
            topic: topic,
            modelContext: modelContext,
            mlxService: mlxService,
            redrawAll: redrawAll
        )
    }

    @ViewBuilder
    private func pausedSessionPrompt(_ progress: DeckSessionProgress) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text("You have a paused session")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Card \(progress.cardIndex + 1) of \(cards.count) · \(formattedElapsed(progress.elapsedSeconds))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                resumeFromSavedProgress(progress)
            } label: {
                Label("Continue", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button(role: .destructive) {
                savedProgress = nil
                clearPauseProgress()
            } label: {
                Text("Start Fresh")
                    .font(.subheadline)
            }
        }
    }

    /// Starts a fresh session from the top: deck order for plain/quiz play, the due set for SRS,
    /// either one dealt at random when Shuffle is on. Shared by the Start button and `autoStart`
    /// launches.
    func beginSession() {
        sessionStartTime = .now
        elapsedSeconds = 0
        isReviewingMissed = false
        // Which cards and in what order: shared with Android (`AnkiSessionRules`).
        cardOrder = AnkiSessionRules.classicOrder(count: cards.count, shuffle: shuffleCards)
        cardPosition = 0
        currentIndex = cardOrder.first ?? 0
        if isAnkiMode {
            ankiDueIndices = AnkiSessionRules.dueOrder(savedCards.map(\.nextReviewDate), now: .now, shuffle: shuffleCards)
            ankiDuePosition = 0
            if !ankiDueIndices.isEmpty {
                currentIndex = ankiDueIndices[0]
            }
        } else if isLeitnerMode {
            ankiDueIndices = AnkiSessionRules.leitnerOrder(savedCards.map(leitnerIsDue), shuffle: shuffleCards)
            ankiDuePosition = 0
            if !ankiDueIndices.isEmpty {
                currentIndex = ankiDueIndices[0]
            }
        } else {
            ankiDueIndices = []
            ankiDuePosition = 0
        }
        applyWriteCardFilter()
        resetSessionTally()
        prepareGapQuestions()
        prepareWritePrompts()
        hasStarted = true
        armWriteList()
        scorerState.loadRequested = false
        startScorerIfWanted()
    }

    @ViewBuilder
    private var startButton: some View {
        Button {
            if setupLayout == .compact {
                CardSetupMemory.remember(deckUUID, style: localStyle, examplesOnGerman: showExamplesOnGermanSide)
            }
            beginSession()
        } label: {
            Label(isSRSMode ? "Start Review" : "Start", systemImage: "play.fill")
                .font(.headline)
                .frame(maxWidth: 200)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isSRSMode && srsDueCount == 0 || writeFilterLeavesNothing)
        if writeFilterLeavesNothing {
            Label(writeCardFilter.emptyMessage, systemImage: "exclamationmark.circle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
    }

    private func formattedElapsed(_ seconds: Int) -> String {
        AnkiSessionRules.clock(seconds)
    }

    @ViewBuilder
    var emptyLibraryState: some View {
        Spacer()
        VStack(spacing: 16) {
            Image(systemName: "books.vertical")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No Cards Selected")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Go to the Library tab to pick a deck to study.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        Spacer()
    }
}
