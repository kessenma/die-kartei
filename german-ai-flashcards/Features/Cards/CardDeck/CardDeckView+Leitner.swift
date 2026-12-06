import SwiftUI
import SwiftData

extension CardDeckView {

    var leitnerSessionNumber: Int {
        guard let deckID, let deck = modelContext.model(for: deckID) as? SavedDeck else {
            return 0
        }
        return deck.quizResults.count
    }

    /// The Leitner due check for this session's cards. Boxes are scheduled per deck, so a deck
    /// mix counts each card against its own deck's session number.
    var leitnerIsDue: (SavedCard) -> Bool {
        if isDeckMix {
            return { LeitnerService.isDue(box: $0.leitnerBox, sessionNumber: $0.deck?.quizResults.count ?? 0) }
        }
        let session = leitnerSessionNumber
        return { LeitnerService.isDue(box: $0.leitnerBox, sessionNumber: session) }
    }

    var srsDueCount: Int {
        if isAnkiMode {
            return savedCards.filter { card in
                guard let next = card.nextReviewDate else { return true }
                return next <= .now
            }.count
        } else if isLeitnerMode {
            return savedCards.filter(leitnerIsDue).count
        }
        return cards.count
    }

    @ViewBuilder
    var leitnerSetupInfo: some View {
        let dueCards = savedCards.filter(leitnerIsDue)
        let distribution = LeitnerService.boxDistribution(savedCards)

        VStack(spacing: 8) {
            Text("\(dueCards.count) cards due for review")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if dueCards.isEmpty {
                Text("All caught up! Come back later.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                ForEach(distribution, id: \.box) { item in
                    VStack(spacing: 2) {
                        Text("\(item.count)")
                            .font(.caption2)
                            .fontWeight(.bold)
                        Text(item.box == 0 ? "New" : "B\(item.box)")
                            .font(.caption2)
                    }
                    .foregroundStyle(leitnerBoxSwiftUIColor(item.box))
                    .frame(minWidth: 32)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(leitnerBoxSwiftUIColor(item.box).opacity(0.12))
                    )
                }
            }
        }
    }

    @ViewBuilder
    var leitnerRatingButtons: some View {
        let isCorrectSelected = leitnerResults[currentIndex] == true
        let isWrongSelected = leitnerResults[currentIndex] == false
        let correctNextBox = currentIndex < savedCards.count
            ? LeitnerRules.nextBox(after: savedCards[currentIndex].leitnerBox)
            : 1

        HStack(spacing: 20) {
            Button {
                if leitnerResults[currentIndex] != false { askToWrite(currentIndex) }
                leitnerResults[currentIndex] = false
                if localAutoAdvance { leitnerAdvance() }
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: isWrongSelected ? "xmark.circle.fill" : "xmark.circle")
                        .font(.system(size: 36))
                    Text("Wrong")
                        .font(.caption)
                        .fontWeight(isWrongSelected ? .bold : .medium)
                    Text("→ Box 1")
                        .font(.caption2)
                }
                // The screen's tint, not red/green: those are die/das on the card above.
                .ratingTile(brandAccent, chosen: isWrongSelected)
            }
            .buttonStyle(.plain)
            // Read as words: the symbol alone says "Close", and "→" as "right arrow".
            .accessibilityLabel("Wrong, back to box 1")
            .accessibilityChoice(selected: isWrongSelected)

            Button {
                leitnerResults[currentIndex] = true
                if localAutoAdvance { leitnerAdvance() }
            } label: {
                let nextBox = currentIndex < savedCards.count
                    ? LeitnerRules.nextBox(after: savedCards[currentIndex].leitnerBox)
                    : 1

                VStack(spacing: 4) {
                    Image(systemName: isCorrectSelected ? "checkmark.circle.fill" : "checkmark.circle")
                        .font(.system(size: 36))
                    Text("Correct")
                        .font(.caption)
                        .fontWeight(isCorrectSelected ? .bold : .medium)
                    Text("→ Box \(nextBox)")
                        .font(.caption2)
                }
                // The screen's tint, not red/green: those are die/das on the card above.
                .ratingTile(brandAccent, chosen: isCorrectSelected)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Correct, to box \(correctNextBox)"))
            .accessibilityChoice(selected: isCorrectSelected)
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    func leitnerBoxBadge(_ box: Int) -> some View {
        // Neutral on the study screen: box 1 red and box 4 green would read as die/das next to the
        // card. The setup screen's box distribution keeps its colours.
        Text(LeitnerService.boxLabel(box))
            .font(.caption2)
            .fontWeight(.medium)
            .neutralPill()
    }

    func leitnerBoxSwiftUIColor(_ box: Int) -> Color {
        LeitnerService.boxSwiftUIColor(box)
    }

    /// The one write for a Leitner answer: the box moves, and a Wortschatz card's first answer
    /// counts as a new word. Next (`leitnerAdvance`) and the Schreiben list's commits both come here.
    func applyLeitnerResult(_ correct: Bool, toCard index: Int) {
        guard savedCards.indices.contains(index) else { return }
        let card = savedCards[index]
        let firstRating = card.totalReviews == 0
        if correct {
            LeitnerService.markCorrect(card)
        } else {
            LeitnerService.markWrong(card)
        }
        try? modelContext.save()
        if firstRating, isWortschatzSession {
            StudyLogService.recordNewWords(1, in: modelContext)
        }
    }

    func leitnerAdvance() {
        if let correct = leitnerResults[currentIndex], currentIndex < savedCards.count {
            applyLeitnerResult(correct, toCard: currentIndex)
            // A wrong answer comes back a few cards later; clear the stale result so the button
            // isn't pre-selected on its return (see `ankiAdvance`).
            if !correct, requeue(currentIndex) {
                leitnerResults[currentIndex] = nil
            }
        }

        if ankiDuePosition < ankiDueIndices.count - 1 {
            isFlipped = false
            ankiDuePosition += 1
            currentIndex = ankiDueIndices[ankiDuePosition]
        } else {
            finishLeitnerSession()
        }
    }

    func finishLeitnerSession() {
        let total = sessionDueCount
        let missed = sessionLapses.sorted()
        let correct = max(0, total - missed.count)
        if isReviewingMissed {
            recordMissedReview(cards: total)
        } else {
            onQuizComplete?(correct, total, missed, elapsedSeconds, .leitner, nil)
            creditDeckMix(mode: .leitner)
        }
        clearPauseProgress()
        showQuizSummary = true
    }
}
