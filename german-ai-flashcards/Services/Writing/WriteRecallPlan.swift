//
//  WriteRecallPlan.swift
//  german-ai-flashcards
//
//  What the Schreiben face asks on one card: the English cue, a gap in the card's example
//  sentence, or a gap in a phrase card's own words. Pure and shared with Android (DieKarteiCore),
//  so both players ask the same thing. docs/WRITING_RECALL.md ▸ What the face asks.
//
//  In order:
//   1. A phrase card with a word worth hiding (`PhraseGapPlanner.gap`): write that word, the
//      English as the cue. The card's own text, so it is always scored.
//   2. A past-tense card whose example holds its participle once: write the participle.
//   3. A one-word card whose example holds the word once (`LueckenPlanner`): write the word into
//      the sentence, the English as the cue. Scored unless the example is ungeprüft
//      (`ExampleTrust`), then a self-check.
//   4. Otherwise the English cue: write the German, a noun with der / die / das.
//

import Foundation

/// One card's question on the Schreiben face.
nonisolated struct WriteRecallPrompt: Hashable, Sendable {
    enum Kind: String, Sendable {
        /// English (+ word type) → the German.
        case cue
        /// The card's example sentence with its word blanked.
        case sentence
        /// The phrase card's own words with one blanked.
        case phrase
    }

    var kind: Kind
    var english: String
    /// The card's word type as stored ("noun", "verb", "phrase"), for the cue line.
    var wordType: String?
    var expected: WrittenAnswerExpected
    /// The blank, for `.sentence` and `.phrase`.
    var gap: LueckenGap?
    /// How far the sentence can be trusted. The cue and a phrase's own words are the card itself.
    var trust: ExampleTrust
    /// The card's German as a whole, shown with the answer: "die Berechtigung", "abfahren".
    var cardGerman: String

    /// A typed answer may be called wrong here.
    var isScored: Bool { trust.isScored }
    var asksArticle: Bool { expected.article != nil }
    /// "B…": the first-letter hint. Using it makes the answer assisted.
    var hint: String {
        guard let first = expected.forms.first?.first else { return "" }
        return "\(first)…"
    }
}

/// A card as the planner needs it (Foundation only, so Android can build it from its records).
nonisolated struct WriteRecallCard: Sendable {
    var german: String
    var english: String
    var article: String?
    var wordType: String?
    var example: String?
    /// A past-tense card's participle; nil elsewhere.
    var pastParticiple: String? = nil
}

nonisolated enum WriteRecallPlanner {

    /// The face's question for one card. `trust` is the card's example trust (`ExampleTrust`);
    /// `phraseGap` is `PhraseGapPlanner.gap` for a phrase card, when it found one.
    static func prompt(for card: WriteRecallCard, trust: ExampleTrust,
                       phraseGap: PhraseGapPlanner.Gap? = nil) -> WriteRecallPrompt {
        let isPhrase = CardKind.isPhrase(germanWord: card.german, article: card.article, wordType: card.wordType)
        let whole = isPhrase ? CardKind.joined(card.german, article: card.article)
                             : card.german.withArticle(card.article)

        // 1. A phrase: its own words, one blanked.
        if isPhrase, let phraseGap, let gap = gap(inPhrase: phraseGap) {
            return WriteRecallPrompt(
                kind: .phrase, english: card.english, wordType: card.wordType,
                expected: WrittenAnswerExpected(forms: [gap.answer], article: nil, firstLetterFree: gap.opensSentence),
                gap: gap, trust: .trusted, cardGerman: whole)
        }

        // 2–3. The example sentence, with the participle or the word blanked.
        if !isPhrase, let example = card.example, !example.isEmpty {
            let target: String
            if let participle = card.pastParticiple, !participle.isEmpty {
                target = participle
            } else {
                target = WrittenAnswerCheck.cleaned(CardKind.split(card.german).word)
            }
            if !target.isEmpty, !target.contains(" "), let gap = LueckenPlanner.gap(in: example, for: target) {
                return WriteRecallPrompt(
                    kind: .sentence, english: card.english, wordType: card.wordType,
                    expected: WrittenAnswerExpected(forms: [gap.answer], article: nil, firstLetterFree: gap.opensSentence),
                    gap: gap, trust: trust, cardGerman: whole)
            }
        }

        // 4. The English cue.
        let isNoun = card.wordType?.lowercased() == "noun" || card.article?.isEmpty == false
        let expected = WrittenAnswerCheck.expected(german: card.german, article: card.article,
                                                   wordType: card.wordType, asksArticle: isNoun)
        return WriteRecallPrompt(kind: .cue, english: card.english, wordType: card.wordType,
                                 expected: expected, gap: nil, trust: .trusted, cardGerman: whole)
    }

    /// Every card's question for a session, by card index: what both players deal when a session
    /// starts (iOS `CardDeckView.prepareWritePrompts`, Android `CardPlayerView`). `trust` gives a
    /// card's example trust (`ExampleTrust.of`); `isVerb` is the dictionary's word-class lookup
    /// for a phrase's gap (none on Android yet, where `PhraseGapPlanner` falls back to the last word).
    @MainActor
    static func prompts(for cards: [WriteRecallCard], trust: (Int) -> ExampleTrust,
                        isVerb: (String) -> Bool) -> [Int: WriteRecallPrompt] {
        let pairs = verbPrepositionPairs
        var prompts: [Int: WriteRecallPrompt] = [:]
        for (index, card) in cards.enumerated() {
            let isPhrase = CardKind.isPhrase(germanWord: card.german, article: card.article, wordType: card.wordType)
            let phraseGap = isPhrase
                ? PhraseGapPlanner.gap(in: CardKind.joined(card.german, article: card.article), isVerb: isVerb,
                                       verbPrepositions: pairs)
                : nil
            prompts[index] = prompt(for: card, trust: trust(index), phraseGap: phraseGap)
        }
        return prompts
    }

    /// The verb + preposition pairs the app teaches, as "freuen auf" (`PhraseGapPlanner`).
    @MainActor
    static var verbPrepositionPairs: Set<String> {
        Set(VerbPrepositionService.all().map { pair in
            "\(pair.verb.split(separator: " ").last.map(String.init) ?? pair.verb) \(pair.preposition)".lowercased()
        })
    }

    /// The phrase with its hidden word as a `LueckenGap` over the phrase's own text.
    static func gap(inPhrase phrase: PhraseGapPlanner.Gap) -> LueckenGap? {
        guard phrase.tokens.indices.contains(phrase.index) else { return nil }
        let text = phrase.tokens.joined(separator: " ").precomposedStringWithCanonicalMapping
        let token = phrase.tokens[phrase.index].precomposedStringWithCanonicalMapping
        let answer = phrase.answer.precomposedStringWithCanonicalMapping
        // The hidden token's place: the tokens before it and their spaces.
        let tokenStart = phrase.tokens[..<phrase.index].reduce(0) { $0 + $1.precomposedStringWithCanonicalMapping.count + 1 }
        guard let inToken = token.range(of: answer) else { return nil }
        let offset = tokenStart + token.distance(from: token.startIndex, to: inToken.lowerBound)
        let lower = text.index(text.startIndex, offsetBy: offset)
        let upper = text.index(lower, offsetBy: answer.count)
        let span = LueckenPlanner.utf16Span(of: lower..<upper, in: text)
        return LueckenGap(sentence: text, utf16Location: span.location, utf16Length: span.length,
                          opensSentence: phrase.index == 0)
    }

    /// The rating to pre-select after a typed answer. Ungeprüft sentences only ever suggest
    /// "knew it" for the card's own word, never a miss.
    static func suggestion(for result: WrittenAnswerResult, in prompt: WriteRecallPrompt) -> WrittenSuggestion {
        let suggested = result.verdict.suggestion
        if !prompt.isScored, suggested == .didntKnow, result.verdict != .empty { return .yourCall }
        return suggested
    }
}
