import SwiftUI
import SwiftData

extension CardDeckView {

    // MARK: - Pause / Resume

    func pauseSession() {
        // The Schreiben list: a pause is a move-on, so tapped ratings count first.
        commitWriteListChosen()
        isPaused = true
        sessionStartTime = nil
        savePauseProgress()
    }

    func resumeSession() {
        sessionStartTime = Date.now - TimeInterval(elapsedSeconds)
        isPaused = false
    }

    func startOver() {
        isPaused = false
        hasStarted = false
        currentIndex = 0
        cardOrder = []
        cardPosition = 0
        ankiDueIndices = []
        ankiDuePosition = 0
        sessionDueCount = 0
        sessionLapses = []
        requeueCounts = [:]
        isFlipped = false
        cardResults = [:]
        ankiRatings = [:]
        leitnerResults = [:]
        sessionStartTime = nil
        elapsedSeconds = 0
        savedProgress = nil
        writeList = nil
        clearPauseProgress()
    }

    // MARK: - Persistence

    func loadSavedProgress() {
        guard let deckID,
              let deck = fetchDeck(for: deckID),
              let data = deck.pausedProgressData,
              let progress = try? JSONDecoder().decode(DeckSessionProgress.self, from: data),
              progress.cardIndex < cards.count
        else { return }
        savedProgress = progress
    }

    func savePauseProgress() {
        // A review of the missed cards comes after the session was recorded; resuming it later
        // would replay it as a full session and score it again.
        guard !isReviewingMissed, let deckID, let deck = fetchDeck(for: deckID) else { return }
        let progress = DeckSessionProgress(
            cardIndex: currentIndex,
            elapsedSeconds: elapsedSeconds,
            studyModeRaw: localStyle.rawValue,
            cardResults: cardResults.isEmpty ? nil : cardResults,
            ankiRatingValues: ankiRatings.isEmpty ? nil : ankiRatings.mapValues { $0.rawValue },
            leitnerResults: leitnerResults.isEmpty ? nil : leitnerResults,
            ankiDueIndices: ankiDueIndices.isEmpty ? nil : ankiDueIndices,
            ankiDuePosition: isSRSMode ? ankiDuePosition : nil,
            cardGermanWords: cards.map { $0.germanWord },
            sessionDueCount: isSRSMode ? sessionDueCount : nil,
            sessionLapses: sessionLapses.isEmpty ? nil : sessionLapses.sorted(),
            cardPosition: isSRSMode ? nil : cardPosition,
            showGermanFirst: showGermanFirst,
            cardOrder: (isSRSMode || cardOrder.count != cards.count) ? nil : cardOrder
        )
        deck.pausedProgressData = try? JSONEncoder().encode(progress)
        deck.pausedAt = .now
        try? modelContext.save()
    }

    func clearPauseProgress() {
        guard let deckID, let deck = fetchDeck(for: deckID) else { return }
        deck.pausedProgressData = nil
        deck.pausedAt = nil
        try? modelContext.save()
    }

    func resumeFromSavedProgress(_ progress: DeckSessionProgress) {
        isReviewingMissed = false
        currentIndex = progress.cardIndex
        elapsedSeconds = progress.elapsedSeconds
        if let style = FlashcardStyle(rawValue: progress.studyModeRaw) { localStyle = style }
        cardResults = progress.cardResults ?? [:]
        if let rawRatings = progress.ankiRatingValues {
            ankiRatings = rawRatings.compactMapValues { AnkiRating(rawValue: $0) }
        }
        leitnerResults = progress.leitnerResults ?? [:]
        ankiDueIndices = progress.ankiDueIndices ?? []
        ankiDuePosition = progress.ankiDuePosition ?? 0
        // A session saved before the re-queue existed had no repeats, so its due list is its count.
        sessionDueCount = progress.sessionDueCount ?? ankiDueIndices.count
        sessionLapses = Set(progress.sessionLapses ?? [])
        requeueCounts = [:]
        if let direction = progress.showGermanFirst { showGermanFirst = direction }
        // A saved deal comes back as it was; a session saved before the order was persisted
        // resumes in deck order, at the position it had.
        if let order = progress.cardOrder, order.count == cards.count, Set(order) == Set(cards.indices) {
            cardOrder = order
        }
        // A classic session filtered for the Schreiben face resumes over the filter's cards.
        writeCardSubset = false
        if !isSRSMode, writeFace, writeCardFilter != .all {
            let kept = writeFiltered(Array(cards.indices))
            if !kept.isEmpty {
                cardOrder = kept
                writeSubsetOrder = kept
                writeCardSubset = true
            }
        }
        cardPosition = writeCardSubset ? (playOrder.firstIndex(of: progress.cardIndex) ?? 0)
            : progress.cardPosition ?? playOrder.firstIndex(of: progress.cardIndex) ?? 0
        sessionStartTime = Date.now - TimeInterval(elapsedSeconds)
        savedProgress = nil
        clearPauseProgress()
        hasStarted = true
        armWriteList()
    }

    /// Registered-object lookup by identifier — not a fetch. This used to fetch *every* deck in
    /// the store and filter in Swift, on appear, disappear and every scene change.
    private func fetchDeck(for id: PersistentIdentifier) -> SavedDeck? {
        guard let deck = modelContext.model(for: id) as? SavedDeck, !deck.isDeleted else { return nil }
        return deck
    }

    // MARK: - Pause Overlay

    @ViewBuilder
    var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text("Paused")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)

                    Text("Card \(currentIndex + 1) of \(cards.count) · \(timerDisplay)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                }

                VStack(spacing: 12) {
                    Button {
                        resumeSession()
                    } label: {
                        Label("Resume", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: 220)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        startOver()
                    } label: {
                        Label("Start Over", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: 220)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(.white)
                }
            }
            .padding(40)
        }
    }
}
