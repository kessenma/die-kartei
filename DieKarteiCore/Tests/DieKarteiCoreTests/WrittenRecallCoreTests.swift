import Foundation
import Testing
@testable import DieKarteiCore

/// Written recall's pure parts (docs/WRITING_RECALL.md): the answer checker, the Lückentext
/// planner (UTF-16 safe), the example trust rule and what the Schreiben face asks.
@MainActor
@Suite struct WrittenAnswerCheckTests {
    private func noun(_ german: String, _ article: String?) -> WrittenAnswerExpected {
        WrittenAnswerCheck.expected(german: german, article: article, wordType: "noun", asksArticle: true)
    }
    private func check(_ typed: String, _ expected: WrittenAnswerExpected) -> WrittenVerdict {
        WrittenAnswerCheck.check(typed, against: expected).verdict
    }

    // MARK: Normalising

    @Test func normalisingFoldsQuotesSpacesAndFinalPunctuation() {
        #expect(WrittenAnswerCheck.normalize("  die   Berechtigung. ") == "die Berechtigung")
        #expect(WrittenAnswerCheck.normalize("geht’s?") == "geht's")
        #expect(WrittenAnswerCheck.normalize("„gut“") == "\"gut\"")
        #expect(WrittenAnswerCheck.normalize("die\u{00A0}Tür") == "die Tür")
        #expect(WrittenAnswerCheck.normalize("Haus\n") == "Haus")
    }

    @Test func normalisingComposesUmlautsAndKeepsCaseAndEszett() {
        let decomposed = "Ma\u{0308}dchen"
        #expect(decomposed.unicodeScalars.count == 8)
        let n = WrittenAnswerCheck.normalize(decomposed)
        #expect(n.unicodeScalars.count == 7)
        #expect(n == "Mädchen")
        #expect(WrittenAnswerCheck.normalize("Straße") == "Straße")
        #expect(WrittenAnswerCheck.normalize("BERECHTIGUNG") == "BERECHTIGUNG")
    }

    // MARK: Nouns and articles

    @Test func aNounWithItsArticleIsRight() {
        let e = noun("Berechtigung", "die")
        #expect(e.display == "die Berechtigung")
        #expect(check("die Berechtigung", e) == .right)
        #expect(check("Die Berechtigung", e) == .right)
        #expect(check(" die  Berechtigung ", e) == .right)
    }

    @Test func aMissingArticleIsNotAWrongWord() {
        let result = WrittenAnswerCheck.check("Berechtigung", against: noun("Berechtigung", "die"))
        #expect(result.verdict == .articleMissing)
        #expect(result.wordVerdict == .right)
        #expect(result.verdict.suggestion == .didntKnow)
    }

    @Test func anotherArticleIsArticleWrong() {
        let result = WrittenAnswerCheck.check("der Berechtigung", against: noun("Berechtigung", "die"))
        #expect(result.verdict == .articleWrong)
        #expect(result.wordVerdict == .right)
        #expect(result.typedArticle == "der")
        #expect(check("eine Berechtigung", noun("Berechtigung", "die")) == .articleWrong)
    }

    @Test func aDifferentWordWinsOverTheArticle() {
        #expect(check("die Erlaubnis", noun("Berechtigung", "die")) == .differentWord)
        #expect(check("Erlaubnis", noun("Berechtigung", "die")) == .differentWord)
    }

    @Test func anArticleBakedIntoTheWordIsReadFromIt() {
        let e = WrittenAnswerCheck.expected(german: "der Absender", article: nil, wordType: "noun", asksArticle: true)
        #expect(e.forms == ["Absender"])
        #expect(e.article == "der")
        #expect(check("der Absender", e) == .right)
    }

    @Test func noArticleIsAskedWhenTheFaceDoesNotAsk() {
        let e = WrittenAnswerCheck.expected(german: "Berechtigung", article: "die", wordType: "noun", asksArticle: false)
        #expect(e.article == nil)
        #expect(check("Berechtigung", e) == .right)
        // An article written anyway is set aside, not counted against the word.
        #expect(check("die Berechtigung", e) == .right)
    }

    @Test func sheetNotationIsNotPartOfTheAnswer() {
        #expect(noun("Tisch, -e", "der").forms == ["Tisch"])
        #expect(noun("Kenntnisse (Pluralform)", "die").forms == ["Kenntnisse"])
        #expect(noun("Berufserfahrung —", "die").forms == ["Berufserfahrung"])
        #expect(noun("der Kieselstein/ die Kieselsteine (pl)", nil).forms == ["Kieselstein"])
    }

    // MARK: The word's own slips

    @Test func capitalOnly() {
        let r = WrittenAnswerCheck.check("die berechtigung", against: noun("Berechtigung", "die"))
        #expect(r.verdict == .capitalOnly)
        // Counts as right since Kyle's feedback (Q1, 2026-12-04); the reveal reminds.
        #expect(r.verdict.suggestion == .knew)
        let verb = WrittenAnswerCheck.expected(german: "gehen", article: nil, wordType: "verb", asksArticle: false)
        #expect(check("Gehen", verb) == .capitalOnly)
    }

    @Test func umlautsAndEszettAreLettersOfTheirOwn() {
        #expect(check("die Strasse", noun("Straße", "die")) == .umlautEszett)
        #expect(check("das Madchen", noun("Mädchen", "das")) == .umlautEszett)
        #expect(check("das Maedchen", noun("Mädchen", "das")) == .umlautEszett)
        let schoen = WrittenAnswerCheck.expected(german: "schön", article: nil, wordType: "adjective", asksArticle: false)
        #expect(check("schon", schoen) == .umlautEszett)
        #expect(WrittenVerdict.umlautEszett.suggestion == .didntKnow)
        // A decomposed ä typed (some keyboards, Scribble) is the same letter.
        #expect(check("das Ma\u{0308}dchen", noun("Mädchen", "das")) == .right)
    }

    @Test func anotherEndingIsAnEndingMiss() {
        #expect(check("die Berechtigungen", noun("Berechtigung", "die")) == .ending)
        let verb = WrittenAnswerCheck.expected(german: "beheben", article: nil, wordType: "verb", asksArticle: false)
        #expect(check("behebt", verb) == .ending)
    }

    @Test func aTypoInALongWordIsSpellingButShortWordsAreDifferentWords() {
        #expect(check("die Bereitstelung", noun("Bereitstellung", "die")) == .spelling)
        #expect(check("der Fisch", noun("Tisch", "der")) == .differentWord)
        #expect(check("das Haus", noun("Maus", "die")) == .differentWord)
    }

    @Test func emptyIsEmpty() {
        let r = WrittenAnswerCheck.check("   ", against: noun("Haus", "das"))
        #expect(r.verdict == .empty)
        #expect(r.verdict.suggestion == .didntKnow)
    }

    // MARK: Alternatives

    @Test func alternativesFromTheGermanSide() {
        #expect(WrittenAnswerCheck.alternatives("Bub / Junge") == ["Bub", "Junge"])
        #expect(WrittenAnswerCheck.alternatives("Samstag; Sonnabend") == ["Samstag", "Sonnabend"])
        let e = noun("Samstag; Sonnabend", "der")
        #expect(check("der Sonnabend", e) == .right)
        #expect(check("der Samstag", e) == .right)
        let r = WrittenAnswerCheck.check("der Sonabend", against: e)
        #expect(r.closestForm == "Sonnabend")
    }

    @Test func principalPartsAreNotAlternatives() {
        #expect(WrittenAnswerCheck.alternatives("binden / band / hat gebunden") == ["binden"])
        let e = WrittenAnswerCheck.expected(german: "binden / band / hat gebunden", article: nil, wordType: "verb", asksArticle: false)
        #expect(e.forms == ["binden"])
        #expect(check("band", e) == .differentWord)
    }

    @Test func aBracketedPartIsOptional() {
        let e = WrittenAnswerCheck.expected(german: "(sich) erinnern", article: nil, wordType: "verb", asksArticle: false)
        #expect(e.forms == ["sich erinnern", "erinnern"])
        #expect(check("erinnern", e) == .right)
        #expect(check("sich erinnern", e) == .right)
    }

    // MARK: Phrases

    @Test func aPhraseNeverGetsAnArticle() {
        let e = WrittenAnswerCheck.expected(german: "der Meinung sein", article: nil, wordType: "phrase", asksArticle: true)
        #expect(e.article == nil)
        #expect(e.isPhrase)
        #expect(e.forms == ["der Meinung sein"])
        #expect(check("der Meinung sein", e) == .right)
        // "der" is the phrase's own word, not an article to split off.
        #expect(check("die Meinung sein", e) == .ending)
        // An older card stored split ("Meinung sein" + der) still reads as the phrase.
        let old = WrittenAnswerCheck.expected(german: "Meinung sein", article: "der", wordType: nil, asksArticle: true)
        #expect(old.isPhrase && old.article == nil && old.forms == ["der Meinung sein"])
    }

    @Test func aPhraseIsCheckedWordByWord() {
        let e = WrittenAnswerCheck.expected(german: "eine Störung beheben", article: nil, wordType: "phrase", asksArticle: false)
        #expect(check("eine Störung beheben", e) == .right)
        #expect(check("Eine Störung beheben", e) == .right)
        #expect(check("eine Storung beheben", e) == .umlautEszett)
        #expect(check("eine Störung behebt", e) == .ending)
        #expect(check("einen Fehler beheben", e) == .differentWord)
        #expect(check("eine Störung", e) == .differentWord)
    }

    @Test func placeholdersMakeItUnsure() {
        let e = WrittenAnswerCheck.expected(german: "jdm. etw. geben", article: nil, wordType: "phrase", asksArticle: false)
        #expect(check("jdm. etw. geben", e) == .right)
        #expect(check("ihm das Buch geben", e) == .unsure)
        #expect(WrittenVerdict.unsure.suggestion == .yourCall)
    }
}

@MainActor
@Suite struct LueckenPlannerTests {
    @Test func theWordOnceIsTheGap() throws {
        let gap = try #require(LueckenPlanner.gap(in: "Die Bereitstellung der Software erfolgt automatisch.", for: "Bereitstellung"))
        #expect(gap.answer == "Bereitstellung")
        #expect(gap.before == "Die ")
        #expect(gap.after == " der Software erfolgt automatisch.")
        #expect(gap.utf16Location == 4 && gap.utf16Length == 14)
        #expect(gap.blanked() == "Die _____ der Software erfolgt automatisch.")
        #expect(!gap.opensSentence)
    }

    @Test func aPrintedArticleStaysPrinted() throws {
        let gap = try #require(LueckenPlanner.gap(in: "Wir planen die Bereitstellung für Montag.", for: "Bereitstellung"))
        #expect(gap.before.hasSuffix("die "))
        #expect(gap.answer == "Bereitstellung")
    }

    @Test func compoundsNeverMatch() {
        #expect(LueckenPlanner.gap(in: "Ich mache meine Hausaufgabe.", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Wir treffen uns am Rathaus.", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Die Haus-Tür ist offen.", for: "Haus") == nil)
        // The word as a word, with a compound elsewhere giving it away: no gap either.
        #expect(LueckenPlanner.gap(in: "Das Haus steht neben dem Rathaus.", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Das Haus ist alt.", for: "Haus") != nil)
    }

    @Test func zeroOrTwoHitsAreRejected() {
        #expect(LueckenPlanner.gap(in: "Er geht nach Hause.", for: "gehen") == nil)
        #expect(LueckenPlanner.gap(in: "Das Haus und noch ein Haus.", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Ich arbeite bei der Arbeit.", for: "Arbeit") == nil)
        #expect(LueckenPlanner.gap(in: "Das Essen ist gut, wir essen gern.", for: "Essen") == nil)
    }

    @Test func caseMustMatchExceptAtTheStartOfASentence() throws {
        #expect(LueckenPlanner.gap(in: "Ich mag das essen nicht.", for: "Essen") == nil)
        let opening = try #require(LueckenPlanner.gap(in: "Gehen ist gesund.", for: "gehen"))
        #expect(opening.answer == "Gehen")
        #expect(opening.opensSentence)
        let quoted = try #require(LueckenPlanner.gap(in: "Er sagt: „Schwimmen macht Spaß.“", for: "schwimmen"))
        #expect(quoted.opensSentence && quoted.answer == "Schwimmen")
        #expect(LueckenPlanner.gap(in: "Wir sind Gehen gewohnt.", for: "gehen") == nil)
    }

    @Test func eszettIsNotSs() {
        #expect(LueckenPlanner.gap(in: "Die Strasse ist lang.", for: "Straße") == nil)
        #expect(LueckenPlanner.gap(in: "Die Straße ist lang.", for: "Strasse") == nil)
        #expect(LueckenPlanner.gap(in: "Die Straße ist lang.", for: "Straße")?.answer == "Straße")
    }

    @Test func composedAndDecomposedUmlautsAreTheSameLetter() throws {
        let decomposedSentence = "Das Ma\u{0308}dchen liest ein Buch."
        let gap = try #require(LueckenPlanner.gap(in: decomposedSentence, for: "Mädchen"))
        #expect(gap.answer == "Mädchen")
        // The sentence is NFC'd, so the offsets count the composed ä once.
        #expect(gap.utf16Location == 4 && gap.utf16Length == 7)
        let other = try #require(LueckenPlanner.gap(in: "Das Mädchen liest ein Buch.", for: "Ma\u{0308}dchen"))
        #expect(other == gap)
    }

    @Test func utf16OffsetsAndStringIndicesAgree() throws {
        let sentence = "Über die Brücke 🚲 fährt die Ärztin schnell."
        let gap = try #require(LueckenPlanner.gap(in: sentence, for: "Ärztin"))
        let ns = NSString(string: gap.sentence)
        #expect(ns.substring(with: NSRange(location: gap.utf16Location, length: gap.utf16Length)) == "Ärztin")
        let swiftRange = try #require(Range(NSRange(location: gap.utf16Location, length: gap.utf16Length), in: gap.sentence))
        #expect(swiftRange == gap.range)
        let span = LueckenPlanner.utf16Span(of: gap.range, in: gap.sentence)
        #expect(span.location == gap.utf16Location && span.length == gap.utf16Length)
    }

    @Test func aSpanThroughACharacterIsRefused() {
        let text = "Ma\u{0308}dchen 🚲"
        // Inside the combining mark's character, inside the emoji's surrogate pair, out of bounds.
        #expect(LueckenPlanner.stringRange(utf16Location: 2, utf16Length: 1, in: text) == nil)
        #expect(LueckenPlanner.stringRange(utf16Location: 9, utf16Length: 1, in: text) == nil)
        #expect(LueckenPlanner.stringRange(utf16Location: 0, utf16Length: 99, in: text) == nil)
        #expect(LueckenPlanner.stringRange(utf16Location: 0, utf16Length: 3, in: text) != nil)
    }

    @Test func somethingMustBeLeftAroundTheGap() {
        #expect(LueckenPlanner.gap(in: "Haus.", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Haus", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "", for: "Haus") == nil)
        #expect(LueckenPlanner.gap(in: "Das Haus.", for: "") == nil)
    }

    @Test func aParticipleGap() {
        #expect(LueckenPlanner.gap(in: "Der Zug ist um 10 Uhr abgefahren.", for: "abgefahren")?.answer == "abgefahren")
        #expect(LueckenPlanner.gap(in: "Ich habe es ihm gesagt'", for: "gesagt") == nil)
    }
}

@MainActor
@Suite struct ExampleTrustTests {
    @Test func deckKindsSortIntoThreeLevels() {
        #expect(ExampleTrust.level(deckKind: .goetheSRS) == .trusted)
        #expect(ExampleTrust.level(deckKind: .goethe) == .trusted)
        #expect(ExampleTrust.level(deckKind: .verbPrepositionSRS) == .trusted)
        for kind in [DeckKind.document, .classNotes, .job] {
            #expect(ExampleTrust.level(deckKind: kind) == .teacher)
        }
        for kind in [DeckKind.generated, .story, .conversation, .phrase, .paper, .grammar, .pastTense, .pastTenseSRS] {
            #expect(ExampleTrust.level(deckKind: kind) == .ungeprueft)
        }
    }

    @Test func aBundledMatchWinsOverTheDeck() {
        #expect(ExampleTrust.level(deckKind: .generated, bundled: .goethe) == .trusted)
        #expect(ExampleTrust.level(deckKind: .pastTenseSRS, bundled: .tatoeba) == .trusted)
        #expect(ExampleTrust.level(deckKind: .pastTenseSRS, bundled: .olderPastTense) == .ungeprueft)
        #expect(ExampleTrust.level(deckKind: .generated, bundled: .verbPreposition) == .trusted)
    }

    @Test func onlyUngeprueftIsUnscored() {
        #expect(ExampleTrust.trusted.isScored && ExampleTrust.teacher.isScored && !ExampleTrust.ungeprueft.isScored)
        #expect(ExampleTrust.ungeprueft.label.hasPrefix("ungeprüft"))
    }
}

@MainActor
@Suite struct WriteRecallPlannerTests {
    @Test func aNounWithoutAnExampleIsAnEnglishCueWithItsArticle() {
        let p = WriteRecallPlanner.prompt(for: WriteRecallCard(german: "Berechtigung", english: "permission", article: "die", wordType: "noun"),
                                          trust: .teacher)
        #expect(p.kind == .cue)
        #expect(p.asksArticle)
        #expect(p.expected.display == "die Berechtigung")
        #expect(p.cardGerman == "die Berechtigung")
        #expect(p.hint == "B…")
        #expect(p.isScored)
    }

    @Test func aVerbCueAsksNoArticle() {
        let p = WriteRecallPlanner.prompt(for: WriteRecallCard(german: "beheben", english: "to fix", article: nil, wordType: "verb"),
                                          trust: .trusted)
        #expect(p.kind == .cue && !p.asksArticle)
    }

    @Test func anExampleWithTheWordOnceBecomesTheGap() throws {
        let card = WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die", wordType: "noun",
                                   example: "Die Bereitstellung der Software erfolgt automatisch.")
        let p = WriteRecallPlanner.prompt(for: card, trust: .teacher)
        #expect(p.kind == .sentence)
        #expect(!p.asksArticle)
        #expect(p.expected.forms == ["Bereitstellung"])
        #expect(try #require(p.gap).blanked() == "Die _____ der Software erfolgt automatisch.")
        #expect(p.isScored)
    }

    @Test func anUngeprueftExampleIsASelfCheck() {
        let card = WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die", wordType: "noun",
                                   example: "Die Bereitstellung der Software erfolgt automatisch.")
        let p = WriteRecallPlanner.prompt(for: card, trust: .ungeprueft)
        #expect(p.kind == .sentence && !p.isScored)
        let wrong = WrittenAnswerCheck.check("Installation", against: p.expected)
        #expect(wrong.verdict == .differentWord)
        #expect(WriteRecallPlanner.suggestion(for: wrong, in: p) == .yourCall)
        let right = WrittenAnswerCheck.check("Bereitstellung", against: p.expected)
        #expect(WriteRecallPlanner.suggestion(for: right, in: p) == .knew)
        let empty = WrittenAnswerCheck.check("", against: p.expected)
        #expect(WriteRecallPlanner.suggestion(for: empty, in: p) == .didntKnow)
    }

    @Test func anExampleWithoutTheExactFormFallsBackToTheCue() {
        let card = WriteRecallCard(german: "gehen", english: "to go", article: nil, wordType: "verb",
                                   example: "Ich gehe nach Hause.")
        #expect(WriteRecallPlanner.prompt(for: card, trust: .trusted).kind == .cue)
    }

    @Test func aPastTenseCardAsksForItsParticiple() {
        let card = WriteRecallCard(german: "abfahren", english: "to depart", article: nil, wordType: "verb",
                                   example: "Der Zug ist um 10 Uhr abgefahren.", pastParticiple: "abgefahren")
        let p = WriteRecallPlanner.prompt(for: card, trust: .trusted)
        #expect(p.kind == .sentence)
        #expect(p.expected.forms == ["abgefahren"])
        #expect(p.cardGerman == "abfahren")
    }

    @Test func aPhraseCardBlanksItsOwnWord() throws {
        let card = WriteRecallCard(german: "eine Störung beheben", english: "to fix a fault", article: nil, wordType: "phrase")
        let phraseGap = PhraseGapPlanner.gap(in: card.german, isVerb: { _ in false })
        let p = WriteRecallPlanner.prompt(for: card, trust: .ungeprueft, phraseGap: phraseGap)
        #expect(p.kind == .phrase)
        #expect(p.isScored)
        #expect(p.expected.forms == ["beheben"])
        let gap = try #require(p.gap)
        #expect(gap.blanked() == "eine Störung _____")
        #expect(!p.asksArticle)
    }

    @Test func aPhraseWithoutAGapIsWrittenWhole() {
        let card = WriteRecallCard(german: "der Meinung sein", english: "to be of the opinion", article: nil, wordType: "phrase")
        let p = WriteRecallPlanner.prompt(for: card, trust: .trusted)
        #expect(p.kind == .cue)
        #expect(!p.asksArticle)
        #expect(p.expected.forms == ["der Meinung sein"])
    }

    @Test func aPhraseGapWithPunctuationKeepsIt() throws {
        let card = WriteRecallCard(german: "Ich freue mich auf den Urlaub.", english: "I look forward to the holiday.",
                                   article: nil, wordType: "phrase")
        let phraseGap = try #require(PhraseGapPlanner.gap(in: card.german, isVerb: { _ in false }))
        let p = WriteRecallPlanner.prompt(for: card, trust: .trusted, phraseGap: phraseGap)
        let gap = try #require(p.gap)
        #expect(gap.answer == phraseGap.answer)
        #expect(gap.blanked().hasSuffix(".") || gap.blanked().contains("_____"))
    }
}

/// What the face does on Aufdecken and when the answer may show elsewhere (`WriteFaceRules`):
/// one set of rules for iOS, the full screen and Android.
@MainActor
@Suite struct WriteFaceRulesTests {
    private let cue = WriteRecallPlanner.prompt(
        for: WriteRecallCard(german: "Berechtigung", english: "permission", article: "die", wordType: "noun"),
        trust: .trusted)
    private var unchecked: WriteRecallPrompt {
        WriteRecallPlanner.prompt(
            for: WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die", wordType: "noun",
                                 example: "Nach der Bereitstellung prüfen wir die Anwendung."),
            trust: .ungeprueft)
    }

    @Test func aRightAnswerPreSelectsKnew() {
        let r = WriteFaceRules.revealTyped("die Berechtigung", prompt: cue, usedHint: false)
        #expect(r.outcome == WriteFaceOutcome(suggestion: .knew, verdict: .right, assisted: false))
        #expect(r.result?.verdict == .right)
    }

    @Test func aWrongArticlePreSelectsDidntKnowAndSaysWhich() throws {
        let r = WriteFaceRules.revealTyped("der Berechtigung", prompt: cue, usedHint: false)
        #expect(r.outcome.suggestion == .didntKnow)
        #expect(!r.outcome.assisted)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: r.result, usedHint: false, assisted: false)
        #expect(line.title == "It's die, not der")
        #expect(!line.good)
    }

    @Test func theHintOrAnEmptyFieldIsAssisted() {
        let hinted = WriteFaceRules.revealTyped("die Berechtigung", prompt: cue, usedHint: true)
        #expect(hinted.outcome == WriteFaceOutcome(suggestion: .didntKnow, verdict: .right, assisted: true))
        let empty = WriteFaceRules.revealTyped("   ", prompt: cue, usedHint: false)
        #expect(empty.outcome.suggestion == .didntKnow)
        #expect(empty.outcome.assisted)
        #expect(empty.result == nil)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: empty.result, usedHint: false, assisted: true)
        #expect(line.title == "Shown before writing")
    }

    @Test func inkIsNeverReadOnlyCounted() {
        #expect(WriteFaceRules.revealInk(wrote: true, usedHint: false)
                == WriteFaceOutcome(suggestion: .yourCall, verdict: nil, assisted: false))
        #expect(WriteFaceRules.revealInk(wrote: false, usedHint: false).suggestion == .didntKnow)
        #expect(WriteFaceRules.revealInk(wrote: true, usedHint: true).suggestion == .didntKnow)
    }

    @Test func anUngeprueftSentenceNeverSaysWrong() {
        let p = unchecked
        #expect(p.kind == .sentence)
        let other = WriteFaceRules.revealTyped("Installation", prompt: p, usedHint: false)
        #expect(other.outcome.suggestion == .yourCall)
        let line = WriteFaceRules.verdictLine(prompt: p, result: other.result, usedHint: false, assisted: false)
        #expect(line.title == "The card's word is Bereitstellung")
        #expect(!line.title.lowercased().contains("wrong"))
        let right = WriteFaceRules.revealTyped("Bereitstellung", prompt: p, usedHint: false)
        #expect(right.outcome.suggestion == .knew)
    }

    @Test func theQuestionNeverNamesTheAnswer() {
        for prompt in [cue, unchecked] {
            let asked = WriteFaceRules.questionLabel(for: prompt) + WriteFaceRules.cueLine(for: prompt)
                + WriteFaceRules.instruction(for: prompt) + WriteFaceRules.placeholder(for: prompt)
            #expect(!asked.contains("Berechtigung"))
            #expect(!asked.contains("Bereitstellung"))
        }
        #expect(WriteFaceRules.revealedAnswer(for: cue) == "die Berechtigung")
        #expect(WriteFaceRules.spokenAnswer(for: unchecked) == "Nach der Bereitstellung prüfen wir die Anwendung.")
    }

    /// The full-screen leak: a card the face asks may not show its answer side, badge, example or
    /// picture, nor turn by a swipe, until Aufdecken.
    @Test func theAnswerStaysShutUntilAufdecken() {
        #expect(!WriteFaceRules.answerMayShow(asked: true, turned: false))
        #expect(WriteFaceRules.answerMayShow(asked: true, turned: true))
        #expect(WriteFaceRules.answerMayShow(asked: false, turned: false))
        #expect(!WriteFaceRules.canTurnByHand(asked: true))
        #expect(WriteFaceRules.canTurnByHand(asked: false))
    }

    @Test func theStripTypesEveryUmlautAndEszett() {
        #expect(Set(WriteFaceRules.umlautKeys) == ["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"])
    }
}
