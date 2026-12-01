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
                    .foregroundStyle(.tertiary)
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
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.red.opacity(isWrongSelected ? 0.25 : 0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.red.opacity(isWrongSelected ? 0.6 : 0.2), lineWidth: isWrongSelected ? 2 : 1)
                )
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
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
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.green.opacity(isCorrectSelected ? 0.25 : 0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.green.opacity(isCorrectSelected ? 0.6 : 0.2), lineWidth: isCorrectSelected ? 2 : 1)
                )
            }
            .buttonStyle(.plain)
            .foregroundStyle(.green)
            .accessibilityLabel(Text("Correct, to box \(correctNextBox)"))
            .accessibilityChoice(selected: isCorrectSelected)
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    func leitnerBoxBadge(_ box: Int) -> some View {
        Text(LeitnerService.boxLabel(box))
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundStyle(leitnerBoxSwiftUIColor(box))
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(leitnerBoxSwiftUIColor(box).opacity(0.15), in: Capsule())
    }

    func leitnerBoxSwiftUIColor(_ box: Int) -> Color {
        LeitnerService.boxSwiftUIColor(box)
    }

    func leitnerAdvance() {
        if let correct = leitnerResults[currentIndex], currentIndex < savedCards.count {
            let card = savedCards[currentIndex]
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
