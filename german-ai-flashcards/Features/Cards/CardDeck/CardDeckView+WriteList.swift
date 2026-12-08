import SwiftUI

/// Schreiben as a list (iPad, `cards.writeFaceLayout = list`; docs/WRITING_RECALL.md ▸ Liste):
/// the player's side. `WriteListRound` decides when a row's chip counts; this applies each commit
/// through the same calls as the one-card face's Next (`applyAnkiRating`, `applyLeitnerResult`,
/// `cardResults`), keeps the session's queue in step so a pause resumes where the list stopped,
/// and ends the round with the mode's own finish.
extension CardDeckView {

    var writeListMode: WriteListMode { isAnkiMode ? .anki : isLeitnerMode ? .leitner : .classic }

    /// The list runs for this session: an iPad, the face on, the layout set to the list, and a
    /// session that rates (a saved deck, or Anki / Leitner).
    var writeListEligible: Bool {
        WriteFaceLayout.usesList(layout: WriteFaceLayout(rawValue: writeLayoutRaw) ?? .oneCard,
                                 iPad: CardStudyPrefs.writeFacePencilAvailable, faceOn: writeFace,
                                 rated: isSRSMode || isQuizMode)
    }

    /// Builds the list from where the session stands (a new deal, a resume, Try Again, the
    /// missed cards): the cards still ahead, each with its question. Falls back to the one card
    /// when any of them has no question.
    func armWriteList() {
        writeList = nil
        writeListCaptions = [:]
        writeListPrefix = []
        guard writeListEligible else { return }
        if writePrompts.isEmpty { prepareWritePrompts() }
        let ahead: [Int]
        if isSRSMode {
            let position = min(max(0, ankiDuePosition), ankiDueIndices.count)
            writeListPrefix = Array(ankiDueIndices[..<position])
            ahead = Array(ankiDueIndices[position...])
        } else {
            // A resumed classic session: the cards already marked are done.
            ahead = playOrder.filter { cardResults[$0] == nil }
        }
        guard !ahead.isEmpty, ahead.allSatisfy({ writePrompts[$0] != nil }) else {
            writeListPrefix = []
            return
        }
        writeList = WriteListRound(mode: writeListMode, cards: ahead, repeatMissed: repeatMissed,
                                   lapses: sessionLapses, requeueCounts: requeueCounts,
                                   totalCards: isSRSMode ? sessionDueCount : playOrder.count)
        isFlipped = false
        mirrorWriteList()
    }

    /// The face was switched off mid-list: tapped ratings count, and the one-card player goes on
    /// from the first row not rated.
    func leaveWriteList() {
        guard writeList != nil else { return }
        commitWriteListChosen()
        if let card = writeList?.firstOpenCard { currentIndex = card }
        writeList = nil
        isFlipped = false
    }

    /// A pause or leaving: tapped ratings count (a move-on); rows with only a suggestion don't.
    func commitWriteListChosen() {
        guard var list = writeList, !showQuizSummary else { return }
        let commits = list.commitChosen()
        writeList = list
        applyWriteListCommits(commits)
    }

    /// The rows' ratings, applied exactly as the one-card player's Next applies them.
    func applyWriteListCommits(_ commits: [WriteListCommit]) {
        guard !commits.isEmpty else { return }
        for commit in commits {
            writeListCaptions[commit.row] = writeListChipCaption(card: commit.card, chip: commit.chip)
            switch writeListMode {
            case .anki:
                let rating = commit.chip.ankiRating
                ankiRatings[commit.card] = rating
                applyAnkiRating(rating, toCard: commit.card)
                // As in `ankiAdvance`: a card that comes back asks afresh.
                if commit.cameBack { ankiRatings[commit.card] = nil }
            case .leitner:
                let correct = !commit.chip.isMiss
                leitnerResults[commit.card] = correct
                applyLeitnerResult(correct, toCard: commit.card)
                if commit.cameBack { leitnerResults[commit.card] = nil }
            case .classic:
                cardResults[commit.card] = !commit.chip.isMiss
            }
        }
        mirrorWriteList()
    }

    /// The session's queue as the one-card player keeps it, so a pause (or a hard kill) resumes at
    /// the first row not applied and nothing is applied twice.
    func mirrorWriteList() {
        guard let list = writeList else { return }
        sessionLapses = list.lapses
        requeueCounts = list.requeueCounts
        let (order, done) = list.savedOrder
        if isSRSMode {
            ankiDueIndices = writeListPrefix + order
            ankiDuePosition = min(writeListPrefix.count + done, ankiDueIndices.count)
        } else {
            let open = Array(order[done...])
            let openSet = Set(open)
            let newOrder = playOrder.filter { !openSet.contains($0) } + open
            cardOrder = newOrder
            cardPosition = max(0, newOrder.count - open.count)
        }
        if let card = list.firstOpenCard { currentIndex = card }
    }

    /// "Runde abschließen": the tapped ratings count; the round ends unless a missed card came back.
    func finishWriteList() {
        guard var list = writeList else { return }
        let commits = list.commitChosen()
        writeList = list
        applyWriteListCommits(commits)
        guard writeList?.isFinished == true else { return }
        switch writeListMode {
        case .anki: finishAnkiSession()
        case .leitner: finishLeitnerSession()
        case .classic: finishQuiz()
        }
    }

    /// The small line under a chip: Anki's interval, Leitner's box, nothing in the quiz.
    func writeListChipCaption(card: Int, chip: WriteListChip) -> String {
        guard savedCards.indices.contains(card) else { return "" }
        switch writeListMode {
        case .anki:
            let rating = chip.ankiRating
            return SpacedRepetitionService.previewIntervals(for: savedCards[card])
                .first { $0.rating == rating }?.label ?? ""
        case .leitner:
            return chip.isMiss ? "→ Box 1" : "→ Box \(LeitnerRules.nextBox(after: savedCards[card].leitnerBox))"
        case .classic:
            return ""
        }
    }

    /// The list screen with the player's header and, once the round is done, its summary.
    var writeListScreen: some View {
        WriteListView(
            round: Binding(get: { writeList ?? .empty }, set: { writeList = $0 }),
            prompts: writePrompts,
            accent: brandAccent,
            header: writeListHeader,
            timer: timerDisplay,
            captions: { card, chip in writeListChipCaption(card: card, chip: chip) },
            committedCaptions: writeListCaptions,
            finished: showQuizSummary,
            onCommits: { applyWriteListCommits($0) },
            onFinish: { finishWriteList() }
        ) {
            writeListSummary
        }
    }

    /// "Liste · 3 von 12 bewertet".
    var writeListHeader: String {
        guard let list = writeList else { return "Liste" }
        return "Liste · \(list.doneCards) von \(list.totalCards) bewertet"
    }

    // MARK: - The round's summary, at the end of the list

    @ViewBuilder
    var writeListSummary: some View {
        let tally = quizSummaryTally
        let knew = tally.correct, missed = tally.missed.count
        VStack(alignment: .leading, spacing: 12) {
            BiText("Runde fertig · Round done")
                .font(.title2.weight(.bold))
            Text("**\(tally.total) \(tally.total == 1 ? "Karte" : "Karten")** · \(knew) gewusst, \(missed) nicht gewusst. \(timerDisplay)")
                .font(.subheadline)
            Text(writeListSummaryLine(missed: missed))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { writeListSummaryButtons(missed: missed) }
                VStack(alignment: .leading, spacing: 10) { writeListSummaryButtons(missed: missed) }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            shape.fill(Color.writeListCue)
                .overlay(shape.stroke(brandAccent.opacity(0.35)))
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func writeListSummaryButtons(missed: Int) -> some View {
        onwardButton
        Button {
            doneWithRound()
        } label: {
            BiText("Fertig · Done").font(.headline)
        }
        .buttonStyle(DoneButtonStyle(prominent: onward == nil))
        .controlSize(.large)
        Button {
            resetQuiz()
        } label: {
            BiText("Noch eine Runde · Another round").font(.headline)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        if missed > 0 {
            Button {
                reviewMissed()
            } label: {
                BiText("Nur die verpassten · Just the missed").font(.headline)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    /// One plain line on what the ratings did: each row counted once, misses came back, and in
    /// Anki when the cards are due again.
    func writeListSummaryLine(missed: Int) -> String {
        var line = "Each row got one rating: the one you tapped on it."
        if missed > 0, writeListMode.bringsMissesBack, repeatMissed {
            line += missed == 1 ? " The card you didn't know came back at the end, as in the one-card view."
                                : " Cards you didn't know came back at the end, as in the one-card view."
        }
        if isAnkiMode, let next = writeListNextReviewLine { line += " " + next }
        return line
    }

    /// "Next review: 2 tomorrow, 10 in 2–6 days." for the session's cards (Anki).
    var writeListNextReviewLine: String? {
        let cards = Set((writeList?.rows ?? []).map(\.card)).filter(savedCards.indices.contains)
        guard !cards.isEmpty else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = cards.compactMap { index -> Int? in
            guard let next = savedCards[index].nextReviewDate else { return nil }
            return calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: next)).day
        }
        guard !days.isEmpty else { return nil }
        var parts: [String] = []
        let soon = days.filter { $0 <= 0 }.count
        let tomorrow = days.filter { $0 == 1 }.count
        let later = days.filter { $0 > 1 }
        if soon > 0 { parts.append("\(soon) today") }
        if tomorrow > 0 { parts.append("\(tomorrow) tomorrow") }
        if let low = later.min(), let high = later.max() {
            parts.append(low == high ? "\(later.count) in \(low) days" : "\(later.count) in \(low)–\(high) days")
        }
        return "Next review: " + parts.joined(separator: ", ") + "."
    }
}
