import SwiftUI

/// Schreiben · Write the answer in the player (docs/WRITING_RECALL.md): what each card asks, and
/// how a revealed answer becomes the mode's own pre-selected rating. The rating row stays the one
/// place the SRS moves.
extension CardDeckView {

    /// The Schreiben face's question for the current card, when the face is on.
    var currentWritePrompt: WriteRecallPrompt? {
        guard writeFace, cards.indices.contains(currentIndex) else { return nil }
        return writePrompts[currentIndex]
    }

    /// Which face this is: the card and how often the session brought it back (a card rated Again
    /// asks afresh).
    var writeFaceToken: String {
        "\(currentIndex)-\(requeueCounts[currentIndex] ?? 0)"
    }

    /// The current face's revealed answer, when there is one.
    var currentWriteAnswer: WriteFaceAnswer? {
        writeAnswerToken == writeFaceToken ? writeAnswer : nil
    }

    func noteWriteAnswer(_ answer: WriteFaceAnswer) {
        writeAnswer = answer
        writeAnswerToken = writeFaceToken
    }

    /// Look–cover–write: this showing starts with the word in view (`WriteFaceRules.looksFirst`):
    /// the setting is on, the card was never reviewed, it is the card's first showing this
    /// session, and its word wasn't covered already in the other view.
    var currentWriteLooksFirst: Bool {
        guard currentWritePrompt != nil else { return false }
        let neverReviewed = savedCards.indices.contains(currentIndex) && savedCards[currentIndex].totalReviews == 0
        return WriteFaceRules.looksFirst(settingOn: writeFaceLookFirst, neverReviewed: neverReviewed,
                                         firstShowing: (requeueCounts[currentIndex] ?? 0) == 0,
                                         covered: writeCoveredToken == writeFaceToken)
    }

    func noteWriteCovered() {
        writeCoveredToken = writeFaceToken
    }

    /// Whether the card's answer may show outside the face yet (`WriteFaceRules.answerMayShow`):
    /// the validation badge, the example row, a picture.
    var writeAnswerMayShow: Bool {
        WriteFaceRules.answerMayShow(asked: currentWritePrompt != nil, turned: isFlipped)
    }

    /// Plans every card's question for this session (`WriteRecallPlanner.prompts`, shared with
    /// Android). Pure per card, so a card asks the same thing each time it comes round.
    func prepareWritePrompts() {
        guard writeFace else { writePrompts = [:]; return }
        let validator = WiktionaryValidator.shared
        let recallCards = cards.enumerated().map { index, card in
            WriteRecallCard(
                german: card.germanWord, english: card.englishTranslation,
                article: localCards.indices.contains(index) ? localCards[index].article : card.article,
                wordType: card.wordType, example: card.exampleSentence,
                pastParticiple: card.auxiliaryVerb != nil ? card.pastParticiple : nil)
        }
        writePrompts = WriteRecallPlanner.prompts(
            for: recallCards,
            trust: { index in exampleTrust(at: index, card: cards[index]) },
            isVerb: { validator.partsOfSpeech(of: $0)?.contains("verb") == true })
    }

    /// The verb + preposition pairs the app teaches, as "freuen auf" (`PhraseGapPlanner`).
    var verbPrepositionPairs: Set<String> { WriteRecallPlanner.verbPrepositionPairs }

    /// How far this card's example can be trusted: its own deck's kind (a deck mix holds several),
    /// raised to trusted when the sentence is the bundled one for its word (`ExampleTrust.of`).
    func exampleTrust(at index: Int, card: VocabCard) -> ExampleTrust {
        let kind = savedCards.indices.contains(index) ? savedCards[index].deck?.kind : savedDeck?.kind
        return ExampleTrust.of(example: card.exampleSentence, german: card.germanWord, deckKind: kind)
    }

    /// `-cards.debugOpen writeFullscreen|writeFullscreenRevealed`: open full screen on the first
    /// card and give its face the script (WriteFaceDebug.swift).
    func runWriteFaceDebug() {
        #if DEBUG
        guard let open = WriteFaceDebugOpen.pendingFullscreen else { return }
        WriteFaceDebugOpen.pendingFullscreen = nil
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            WriteAnswerFace.debugScript = open.script
            isFullscreen = true
        }
        #endif
    }

    /// The face revealed its answer: the card turns, so the mode's rating row shows, with the
    /// checker's suggestion already chosen. Nothing is saved here: the learner still taps (or
    /// changes) the rating, and the mode's Next applies it as for any card. Ink and unsure
    /// answers choose nothing; a small slip under the mild rule chooses Hard in Anki only
    /// (`WriteFaceRules.preselect`).
    func answerWrite(_ outcome: WriteFaceOutcome) {
        let index = currentIndex
        isFlipped = true
        guard let pick = WriteFaceRules.preselect(outcome, twoButtons: !isAnkiMode) else { return }
        let knew = pick != .didntKnow
        if isLeitnerMode {
            leitnerResults[index] = knew
        } else if isAnkiMode {
            ankiRatings[index] = pick == .hard ? .hard : knew ? .good : .again
        } else if isQuizMode {
            cardResults[index] = knew
        }
    }

    // MARK: - Which cards (`WriteCardFilter`)

    var writeCardFilter: WriteCardFilter { WriteCardFilter(rawValue: writeCardsRaw) ?? .all }

    /// An order with only the cards the Schreiben filter keeps (all of them with the face off).
    func writeFiltered(_ order: [Int]) -> [Int] {
        writeCardFilter.apply(
            to: order, faceOn: writeFace,
            isPhrase: { cards.indices.contains($0) && CardKind.isPhrase(cards[$0]) },
            neverReviewed: { savedCards.indices.contains($0) && savedCards[$0].totalReviews == 0 })
    }

    /// The cards Start would deal before the filter: the due ones in Anki and Leitner, else all.
    var writeFilterBase: [Int] {
        if isAnkiMode {
            return AnkiSessionRules.dueOrder(savedCards.map(\.nextReviewDate), now: .now, shuffle: false)
        }
        if isLeitnerMode {
            return AnkiSessionRules.leitnerOrder(savedCards.map(leitnerIsDue), shuffle: false)
        }
        return Array(cards.indices)
    }

    /// How many cards Start would ask with the filter; nil when nothing is filtered.
    var writeFilteredCount: Int? {
        guard writeFace, writeCardFilter != .all else { return nil }
        return writeFiltered(writeFilterBase).count
    }

    /// The filter leaves nothing to ask (the start screen says so and Start waits).
    var writeFilterLeavesNothing: Bool {
        writeFilteredCount == 0 && !(isSRSMode && srsDueCount == 0)
    }

    /// At Start: keep only the filter's cards, in the order just dealt. A filter that leaves
    /// nothing (only reachable by a launcher that starts by itself) plays the whole deal instead.
    func applyWriteCardFilter() {
        writeCardSubset = false
        writeSubsetOrder = []
        guard writeFace, writeCardFilter != .all else { return }
        if isSRSMode {
            let kept = writeFiltered(ankiDueIndices)
            guard !kept.isEmpty else { return }
            ankiDueIndices = kept
            currentIndex = kept[0]
        } else {
            let kept = writeFiltered(cardOrder)
            guard !kept.isEmpty else { return }
            cardOrder = kept
            writeSubsetOrder = kept
            writeCardSubset = true
            cardPosition = 0
            currentIndex = kept[0]
        }
    }

    /// The start screen's "Schreiben options" (under the Schreiben switch).
    var writeOptionsSection: some View {
        WriteFaceOptionsSection(filteredCount: writeFilteredCount, totalCount: writeFilterBase.count,
                                hasSavedCards: !savedCards.isEmpty)
    }
}
