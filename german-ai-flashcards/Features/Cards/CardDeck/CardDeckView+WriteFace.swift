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
    /// answers choose nothing.
    func answerWrite(_ outcome: WriteFaceOutcome) {
        let index = currentIndex
        isFlipped = true
        let knew: Bool
        switch outcome.suggestion {
        case .knew: knew = true
        case .didntKnow: knew = false
        case .yourCall: return
        }
        if isLeitnerMode {
            leitnerResults[index] = knew
        } else if isAnkiMode {
            ankiRatings[index] = knew ? .good : .again
        } else if isQuizMode {
            cardResults[index] = knew
        }
    }
}
