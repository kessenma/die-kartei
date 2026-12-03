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

    /// Plans every card's question for this session (`WriteRecallPlanner`). Pure per card, so a
    /// card asks the same thing each time it comes round.
    func prepareWritePrompts() {
        guard writeFace else { writePrompts = [:]; return }
        let validator = WiktionaryValidator.shared
        let isVerb: (String) -> Bool = { validator.partsOfSpeech(of: $0)?.contains("verb") == true }
        let pairs = verbPrepositionPairs
        var prompts: [Int: WriteRecallPrompt] = [:]
        for (index, card) in cards.enumerated() {
            let article = localCards.indices.contains(index) ? localCards[index].article : card.article
            let isPhrase = CardKind.isPhrase(germanWord: card.germanWord, article: article, wordType: card.wordType)
            let phraseGap = isPhrase
                ? PhraseGapPlanner.gap(in: CardKind.joined(card.germanWord, article: article), isVerb: isVerb,
                                       verbPrepositions: pairs)
                : nil
            let recallCard = WriteRecallCard(
                german: card.germanWord, english: card.englishTranslation, article: article,
                wordType: card.wordType, example: card.exampleSentence,
                pastParticiple: card.auxiliaryVerb != nil ? card.pastParticiple : nil)
            prompts[index] = WriteRecallPlanner.prompt(for: recallCard, trust: exampleTrust(at: index, card: card),
                                                       phraseGap: phraseGap)
        }
        writePrompts = prompts
    }

    /// The verb + preposition pairs the app teaches, as "freuen auf" (`PhraseGapPlanner`).
    var verbPrepositionPairs: Set<String> {
        Set(VerbPrepositionService.all().map { pair in
            "\(pair.verb.split(separator: " ").last.map(String.init) ?? pair.verb) \(pair.preposition)".lowercased()
        })
    }

    /// How far this card's example can be trusted: its own deck's kind (a deck mix holds several),
    /// raised to trusted when the sentence is the bundled one for its word (`ExampleTrust`).
    func exampleTrust(at index: Int, card: VocabCard) -> ExampleTrust {
        guard let example = card.exampleSentence, !example.isEmpty else { return .ungeprueft }
        let kind = savedCards.indices.contains(index) ? savedCards[index].deck?.kind : savedDeck?.kind
        let bundled = ExampleTrust.bundledSource(german: card.germanWord, example: example)
        return ExampleTrust.level(deckKind: kind ?? .generated, bundled: bundled)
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
