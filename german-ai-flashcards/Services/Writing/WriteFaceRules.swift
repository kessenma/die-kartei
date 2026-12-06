//
//  WriteFaceRules.swift
//  german-ai-flashcards
//
//  The Schreiben face's rules and words that both players share (DieKarteiCore): what an
//  Aufdecken pre-selects, the cue line, the screen-reader question, the verdict line, and when the
//  card's answer may show anywhere else on screen. iOS `WriteAnswerFace` and Android's
//  `WriteAnswerFace` draw them; neither decides anything on its own (docs/WRITING_RECALL.md).
//

import Foundation

/// How the learner answered, for the rating the player pre-selects.
nonisolated struct WriteFaceOutcome: Equatable, Sendable {
    var suggestion: WrittenSuggestion
    /// The checker's verdict for a typed answer; nil for ink or nothing written.
    var verdict: WrittenVerdict?
    /// A hint, or nothing written. (A shown-first answer is assisted too: `countsAssisted`.)
    var assisted: Bool
    /// Look–cover–write: the word was shown before it was written (`afterLook`).
    var shownFirst: Bool = false
    /// A small slip under the mild rule (`WriteSlipRule.mild`): Anki pre-selects Hard. The
    /// suggestion is `.yourCall`, so a mode with two buttons (Leitner, the quiz) and Android's
    /// player, which don't read this, choose nothing.
    var hard: Bool = false
    /// Passt auch: the tutor scored the learner's other word about as well as the card's in the
    /// gap sentence (`TutorScorer.alsoFits`). Nothing is pre-selected (`WriteFaceRules.alsoFits`).
    var alsoFits: Bool = false

    /// Assisted in the rating's sense (invariant 3): a hint, nothing written, or shown first.
    var countsAssisted: Bool { assisted || shownFirst }
}

/// One line saying what happened, in plain words. `cause` lets a player pick its own icon.
nonisolated struct WriteVerdictLine: Equatable, Sendable {
    enum Cause: Equatable, Sendable {
        case hint, shownBeforeWriting, ink, unchecked
        /// Passt auch: another word the tutor says fits the sentence too.
        case alsoFits
        case verdict(WrittenVerdict)
    }

    var title: String
    var detail: String? = nil
    var cause: Cause
    var good: Bool
}

nonisolated enum WriteFaceRules {

    /// The letters the strip under the text field types.
    static let umlautKeys = ["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"]

    // MARK: Revealing

    /// Aufdecken on a typed answer: the check, and what to pre-select. A hint or an empty field is
    /// assisted and pre-selects Didn't know (invariant 3). `result` is nil when nothing was typed.
    /// `slip` is the learner's rule for a small slip (`WriteSlipRule`, default mild).
    static func revealTyped(_ typed: String, prompt: WriteRecallPrompt, usedHint: Bool,
                            slip: WriteSlipRule = WriteSlipRule.stored()) -> (outcome: WriteFaceOutcome, result: WrittenAnswerResult?) {
        let checked = WrittenAnswerCheck.check(typed, against: prompt.expected)
        let assisted = usedHint || checked.verdict == .empty
        var suggestion = assisted ? WrittenSuggestion.didntKnow : WriteRecallPlanner.suggestion(for: checked, in: prompt)
        var hard = false
        // A small slip, scored: the learner's rule says how hard to be (Q3).
        if !assisted, checked.verdict == .spelling, prompt.isScored {
            switch slip {
            case .strict: suggestion = .didntKnow
            case .mild: suggestion = .yourCall; hard = true
            case .none: suggestion = .yourCall
            }
        }
        let outcome = WriteFaceOutcome(suggestion: suggestion, verdict: checked.verdict, assisted: assisted, hard: hard)
        return (outcome, checked.typed.isEmpty ? nil : checked)
    }

    /// The rating a mode pre-selects for an outcome: `.knew` / `.didntKnow`, Anki's Hard for a mild
    /// slip, or nil (the learner chooses). `twoButtons`: Leitner and the quiz, which have no Hard.
    static func preselect(_ outcome: WriteFaceOutcome, twoButtons: Bool) -> Preselect? {
        switch outcome.suggestion {
        case .knew: return .knew
        case .didntKnow: return .didntKnow
        case .yourCall: return outcome.hard && !twoButtons ? .hard : nil
        }
    }

    enum Preselect: Equatable, Sendable { case knew, hard, didntKnow }

    /// Passt auch (docs/ON_DEVICE_AI.md ▸ 1): the tutor scored the learner's other word about as
    /// well as the card's in a trusted gap sentence. Nothing is pre-selected and the verdict says
    /// so; the learner rates it. Only ever applied to "not the card's word", so nothing that is
    /// right today becomes wrong.
    static func alsoFits(_ outcome: WriteFaceOutcome) -> WriteFaceOutcome {
        guard outcome.verdict == .differentWord, !outcome.countsAssisted else { return outcome }
        var out = outcome
        out.suggestion = .yourCall
        out.hard = false
        out.alsoFits = true
        return out
    }

    /// After a miss, the face offers "Nochmal schreiben" (Q5, Kyle 2026-12-04): write it again with
    /// the answer in view, not scored. A typed answer that wasn't right (a capital-only slip counts as
    /// right), or ink (self-checked, so the learner decides whether it was a miss).
    static func offersRewrite(_ outcome: WriteFaceOutcome, ink: Bool) -> Bool {
        if ink { return true }
        // Passt auch: the tutor thinks the word fits, so it isn't offered as a miss to rewrite.
        if outcome.alsoFits { return false }
        if outcome.countsAssisted { return true }
        guard let verdict = outcome.verdict else { return false }
        return verdict != .right && verdict != .capitalOnly
    }

    /// The second writing, against the card: right (or right but for a capital) or not. Never scored.
    static func rewriteIsRight(_ typed: String, prompt: WriteRecallPrompt) -> Bool {
        let checked = WrittenAnswerCheck.check(typed, against: prompt.expected)
        return checked.verdict == .right || checked.verdict == .capitalOnly
    }

    /// The reminder under a right word with a capital wrong (Q1): a lowercase noun gets the rule,
    /// anything else a plain "check the capitals".
    static func capitalNote(typed: String, form: String) -> String {
        let typedWords = typed.split(separator: " "), formWords = form.split(separator: " ")
        let lowercaseNoun = zip(typedWords, formWords).contains { pair in
            guard let t = pair.0.first, let f = pair.1.first else { return false }
            return f.isUppercase && t.isLowercase
        }
        return lowercaseNoun ? "Nomen schreibt man groß · Nouns start with a capital letter."
                             : "Mind the capital letters: \(form)."
    }

    /// Aufdecken on ink: never read (invariant 4). A blank pad or the hint is Didn't know;
    /// otherwise the learner rates it.
    static func revealInk(wrote: Bool, usedHint: Bool) -> WriteFaceOutcome {
        WriteFaceOutcome(suggestion: usedHint || !wrote ? .didntKnow : .yourCall, verdict: nil,
                         assisted: usedHint || !wrote)
    }

    // MARK: Look–cover–write

    /// Whether this showing of a card starts with its word in view (look, cover, write): the
    /// setting is on, the card was never reviewed, and it is the card's first showing this session
    /// (a card rated Again comes back without the look). Not yet covered in either view of it.
    static func looksFirst(settingOn: Bool, neverReviewed: Bool, firstShowing: Bool, covered: Bool) -> Bool {
        settingOn && neverReviewed && firstShowing && !covered
    }

    /// An answer written after the word was shown is assisted (invariant 3, extended): Didn't know
    /// is pre-selected whatever was written, the checker's verdict is kept to show. The learner
    /// still taps the rating and can change it (invariant 2).
    static func afterLook(_ outcome: WriteFaceOutcome) -> WriteFaceOutcome {
        WriteFaceOutcome(suggestion: .didntKnow, verdict: outcome.verdict, assisted: outcome.assisted, shownFirst: true,
                         hard: false)
    }

    /// The look step's line under the word.
    static let lookInstruction = "A new word: look at it, then cover it and write it from memory."

    // MARK: Words on the face

    /// "Nomen, mit Artikel": what kind of answer the cue wants.
    static func cueLine(for prompt: WriteRecallPrompt) -> String {
        let type = prompt.wordType?.lowercased() ?? ""
        if prompt.asksArticle { return "Nomen, mit Artikel · noun, with der / die / das" }
        switch type {
        case "verb": return "Verb · verb"
        case "adjective": return "Adjektiv · adjective"
        case CardKind.phrase: return "Wortgruppe · phrase"
        case "noun": return "Nomen · noun"
        default: return type.isEmpty ? "Auf Deutsch · in German" : type.capitalized
        }
    }

    static func instruction(for prompt: WriteRecallPrompt) -> String {
        switch prompt.kind {
        case .cue: "Write the German, then show it."
        case .sentence, .phrase: "Write only the missing word."
        }
    }

    static func placeholder(for prompt: WriteRecallPrompt) -> String {
        prompt.asksArticle ? "der, die or das + the word" : "Write it here"
    }

    /// What a screen reader hears before Aufdecken: never the answer (invariant 6).
    static func questionLabel(for prompt: WriteRecallPrompt) -> String {
        switch prompt.kind {
        case .cue: "Write the German for: \(prompt.english). \(cueLine(for: prompt))."
        case .sentence, .phrase:
            "Fill the gap: \(sentenceEnd(prompt.gap?.blanked("blank") ?? "")) \(sentenceEnd(prompt.english))"
                + (prompt.trust == .ungeprueft ? " Unchecked sentence." : "")
        }
    }

    /// A full stop after the text unless it ends a sentence already (no "blank.." read out).
    static func sentenceEnd(_ text: String) -> String {
        guard let last = text.last else { return text }
        return ".!?…".contains(last) ? text : text + "."
    }

    /// The answer as the revealed face shows it: the card's German for a cue, the filled sentence
    /// for a gap.
    static func revealedAnswer(for prompt: WriteRecallPrompt) -> String {
        prompt.kind == .cue ? prompt.expected.display : (prompt.gap?.sentence ?? prompt.cardGerman)
    }

    /// What the Listen button says once revealed.
    static func spokenAnswer(for prompt: WriteRecallPrompt) -> String {
        prompt.kind == .sentence ? (prompt.gap?.sentence ?? prompt.cardGerman) : prompt.cardGerman
    }

    /// Plain words for what happened. Never "wrong German": the card's word is the yardstick, and
    /// an ungeprüft sentence never says wrong (invariant 5).
    static func verdictLine(prompt: WriteRecallPrompt, result: WrittenAnswerResult?, usedHint: Bool,
                            assisted: Bool, shownFirst: Bool = false,
                            slip: WriteSlipRule = WriteSlipRule.stored(),
                            alsoFits: Bool = false) -> WriteVerdictLine {
        if shownFirst {
            // The checker's words stay (right is still right); the rating is the first look's.
            var line = verdictLine(prompt: prompt, result: result, usedHint: usedHint, assisted: assisted, slip: slip)
            line.detail = "Shown first, so it counts as Didn't know this time. Change the rating if you like."
            return line
        }
        if usedHint {
            return WriteVerdictLine(title: "With the hint", detail: "A hinted answer counts as Didn't know.",
                                    cause: .hint, good: false)
        }
        guard let result else {
            if assisted {
                return WriteVerdictLine(title: "Shown before writing",
                                        detail: "Counts as Didn't know. Try it again next time.",
                                        cause: .shownBeforeWriting, good: false)
            }
            return WriteVerdictLine(title: "Compare your writing", detail: "Check it letter by letter, then rate it.",
                                    cause: .ink, good: true)
        }
        if !prompt.isScored, result.verdict != .right {
            return WriteVerdictLine(title: "The card's word is \(prompt.expected.forms.first ?? "")",
                                    detail: "This sentence is unchecked (ungeprüft), so another word may fit too. Rate it yourself.",
                                    cause: .unchecked, good: false)
        }
        if alsoFits, result.verdict == .differentWord {
            return WriteVerdictLine(title: "Passt auch · Also fits",
                                    detail: "The tutor thinks „\(result.typed)“ fits this sentence too. The card wanted \(prompt.expected.forms.first ?? ""). Rate it yourself.",
                                    cause: .alsoFits, good: true)
        }
        let article = prompt.expected.article ?? ""
        var line: WriteVerdictLine
        switch result.verdict {
        case .right: line = WriteVerdictLine(title: "Richtig · Right", cause: .verdict(result.verdict), good: true)
        case .capitalOnly:
            // Counts as right (Q1); the reminder says what to fix.
            line = WriteVerdictLine(title: "Richtig · Right",
                                    detail: capitalNote(typed: wordPart(of: result), form: result.closestForm),
                                    cause: .verdict(result.verdict), good: true)
        case .umlautEszett:
            line = WriteVerdictLine(title: "Almost: ä, ö, ü and ß are letters of their own", cause: .verdict(result.verdict), good: false)
        case .ending: line = WriteVerdictLine(title: "Right word, another ending", cause: .verdict(result.verdict), good: false)
        case .spelling:
            line = WriteVerdictLine(title: "Almost: a letter or two off", detail: slipDetail(slip),
                                    cause: .verdict(result.verdict), good: false)
        case .articleMissing:
            line = WriteVerdictLine(title: "The article is missing: \(article)", cause: .verdict(result.verdict), good: false)
        case .articleWrong:
            line = WriteVerdictLine(title: "It's \(article), not \(result.typedArticle ?? "")",
                                    cause: .verdict(result.verdict), good: false)
        case .differentWord:
            line = WriteVerdictLine(title: "Not the card's word", detail: "If yours means the same, rate it yourself.",
                                    cause: .verdict(result.verdict), good: false)
        case .unsure:
            line = WriteVerdictLine(title: "Can't check this one exactly",
                                    detail: "Compare it with the card and rate it yourself.",
                                    cause: .verdict(result.verdict), good: false)
        case .empty:
            line = WriteVerdictLine(title: "Nothing written", detail: "Counts as Didn't know.", cause: .verdict(result.verdict), good: false)
        }
        if [.articleMissing, .articleWrong].contains(result.verdict), result.wordVerdict == .capitalOnly {
            line.detail = capitalNote(typed: wordPart(of: result), form: result.closestForm)
        } else if [.articleMissing, .articleWrong].contains(result.verdict), result.wordVerdict != .right {
            line.detail = "The word itself is close but not quite: check it letter by letter."
        }
        return line
    }

    /// What the rule for a small slip did (`revealTyped`).
    static func slipDetail(_ slip: WriteSlipRule) -> String {
        switch slip {
        case .strict: "Counts as Didn't know."
        case .mild: "A small slip, not Didn't know: check the marked letters, then rate it."
        case .none: "Check the marked letters and rate it yourself."
        }
    }

    /// The typed answer without the article the checker split off.
    static func wordPart(of result: WrittenAnswerResult) -> String {
        guard result.typedArticle != nil, let space = result.typed.firstIndex(of: " ") else { return result.typed }
        return String(result.typed[result.typed.index(after: space)...])
    }

    // MARK: Keeping the answer shut (invariant 6)

    /// Whether the card's answer may show anywhere outside the face: the flip card and its speak
    /// buttons, the example row, the conjugation table, the validation badge ("Should be die")
    /// and its correction sheet, a picture and its caption. `asked`: the face is on and asks this
    /// card; `turned`: the face has been revealed (the player turned the card).
    static func answerMayShow(asked: Bool, turned: Bool) -> Bool {
        !asked || turned
    }

    /// A flip by hand (a swipe or a tap on the card, the picture viewer's Answer button) would
    /// show the answer without writing it: a card the face asks turns only through Aufdecken, in
    /// every view of it (the player, the full screen).
    static func canTurnByHand(asked: Bool) -> Bool {
        !asked
    }
}
