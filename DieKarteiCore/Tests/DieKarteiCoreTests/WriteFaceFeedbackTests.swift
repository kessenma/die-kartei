import Foundation
import Testing
@testable import DieKarteiCore

/// Kyle's feedback on the Schreiben face (TestFlight 1.7 (10), 2026-12-04; docs/WRITING_RECALL.md
/// ▸ Decided 2026-12-04): a lowercase noun is right, the slip rule, the letter diff, plural
/// endings, the card filter, the rewrite after a miss, and the Pencil pad's place.
@MainActor
@Suite struct WriteFaceFeedbackTests {
    func noun(_ german: String, _ article: String?) -> WrittenAnswerExpected {
        WrittenAnswerCheck.expected(german: german, article: article, wordType: "noun", asksArticle: true)
    }

    func check(_ typed: String, _ expected: WrittenAnswerExpected) -> WrittenVerdict {
        WrittenAnswerCheck.check(typed, against: expected).verdict
    }

    let cue = WriteRecallPlanner.prompt(
        for: WriteRecallCard(german: "Berechtigung", english: "permission", article: "die", wordType: "noun", example: nil),
        trust: .trusted)
    let longCue = WriteRecallPlanner.prompt(
        for: WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die", wordType: "noun", example: nil),
        trust: .trusted)

    // MARK: Q1: a lowercase noun counts as right

    @Test func aLowercaseNounIsRightWithAReminder() {
        let revealed = WriteFaceRules.revealTyped("die berechtigung", prompt: cue, usedHint: false, slip: .strict)
        #expect(revealed.outcome.verdict == .capitalOnly)
        #expect(revealed.outcome.suggestion == .knew)
        #expect(WriteFaceRules.preselect(revealed.outcome, twoButtons: true) == .knew)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: revealed.result, usedHint: false, assisted: false)
        #expect(line.title == "Richtig · Right" && line.good)
        #expect(line.detail == "Nomen schreibt man groß · Nouns start with a capital letter.")
    }

    @Test func aCapitalOnAVerbGetsThePlainReminder() {
        #expect(WriteFaceRules.capitalNote(typed: "Gehen", form: "gehen") == "Mind the capital letters: gehen.")
        // With the article wrong, the article still decides; the note is the capital one.
        let revealed = WriteFaceRules.revealTyped("der berechtigung", prompt: cue, usedHint: false)
        #expect(revealed.outcome.verdict == .articleWrong && revealed.outcome.suggestion == .didntKnow)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: revealed.result, usedHint: false, assisted: false)
        #expect(line.detail?.hasPrefix("Nomen schreibt man groß") == true)
    }

    // MARK: Q3: a small slip

    @Test func theSlipRuleDecidesASmallSlip() {
        let strict = WriteFaceRules.revealTyped("die Bereitstelung", prompt: longCue, usedHint: false, slip: .strict)
        #expect(strict.outcome.verdict == .spelling && strict.outcome.suggestion == .didntKnow && !strict.outcome.hard)
        let mild = WriteFaceRules.revealTyped("die Bereitstelung", prompt: longCue, usedHint: false, slip: .mild)
        #expect(mild.outcome.suggestion == .yourCall && mild.outcome.hard)
        #expect(WriteFaceRules.preselect(mild.outcome, twoButtons: false) == .hard)
        #expect(WriteFaceRules.preselect(mild.outcome, twoButtons: true) == nil)
        let none = WriteFaceRules.revealTyped("die Bereitstelung", prompt: longCue, usedHint: false, slip: .none)
        #expect(none.outcome.suggestion == .yourCall && !none.outcome.hard)
        #expect(WriteFaceRules.preselect(none.outcome, twoButtons: false) == nil)
        // Not small slips: an umlaut, an ending, the article stay Didn't know under every rule.
        for typed in ["die Bereitstellungen", "der Bereitstellung"] {
            let r = WriteFaceRules.revealTyped(typed, prompt: longCue, usedHint: false, slip: .none)
            #expect(r.outcome.suggestion == .didntKnow, "\(typed)")
        }
        // The hint is assisted whatever the rule.
        let hinted = WriteFaceRules.revealTyped("die Bereitstelung", prompt: longCue, usedHint: true, slip: .mild)
        #expect(hinted.outcome.suggestion == .didntKnow && !hinted.outcome.hard)
        // Shown first: assisted, never Hard.
        #expect(!WriteFaceRules.afterLook(mild.outcome).hard)
    }

    @Test func theSlipRuleDefaultsToMildAndReadsTheKey() {
        let defaults = UserDefaults(suiteName: "WriteFaceFeedbackTests-\(UUID())")!
        #expect(WriteSlipRule.stored(defaults) == .mild)
        defaults.set("strict", forKey: WriteSlipRule.key)
        #expect(WriteSlipRule.stored(defaults) == .strict)
        defaults.set("nonsense", forKey: WriteSlipRule.key)
        #expect(WriteSlipRule.stored(defaults) == .mild)
    }

    // MARK: Q3: the letter diff

    @Test func theDiffMarksWrongMissingAndExtraLetters() {
        let missing = WrittenAnswerDiff.letters(typed: "Bereitstelung", expected: "Bereitstellung")
        #expect(missing.map(\.kind) == [.same, .missing, .same])
        #expect(missing.filter { $0.kind == .missing }.map(\.text) == ["l"])
        #expect(missing.filter { $0.kind != .missing }.map(\.text).joined() == "Bereitstelung")

        let wrong = WrittenAnswerDiff.letters(typed: "Berechtigumg", expected: "Berechtigung")
        #expect(wrong == [LetterDiffPart(kind: .same, text: "Berechtigu"),
                          LetterDiffPart(kind: .wrong, text: "m", expected: "n"),
                          LetterDiffPart(kind: .same, text: "g")])
        #expect(WrittenAnswerDiff.summary(wrong) == "n, not m")

        let extra = WrittenAnswerDiff.letters(typed: "Anwenndung", expected: "Anwendung")
        #expect(extra.filter { $0.kind == .extra }.map(\.text) == ["n"])
        #expect(WrittenAnswerDiff.summary(extra) == "extra n")

        // The typed letters read back in order: nothing of the learner's is dropped.
        for (typed, form) in [("Schnitstele", "Schnittstelle"), ("Strasse", "Straße"), ("berechtigung", "Berechtigung")] {
            let parts = WrittenAnswerDiff.letters(typed: typed, expected: form)
            #expect(parts.filter { $0.kind != .missing }.map(\.text).joined() == typed)
            #expect(parts.filter { $0.kind != .extra }.map { $0.kind == .wrong ? ($0.expected ?? "") : $0.text }.joined() == form)
        }
    }

    @Test func aLongPhraseStaysInFewRuns() {
        let parts = WrittenAnswerDiff.letters(typed: "eine Storung beheben", expected: "eine Störung beheben")
        #expect(parts.count == 3)
        #expect(WrittenAnswerDiff.summary(parts) == "ö, not o")
        let many = WrittenAnswerDiff.letters(typed: "abcdefgh", expected: "a1c2e3g4")
        #expect(WrittenAnswerDiff.summary(many, limit: 2).hasSuffix("and more"))
    }

    @Test func theRevealShowsTheDiffOnlyForCloseAnswers() {
        func diff(_ typed: String, _ expected: WrittenAnswerExpected) -> [LetterDiffPart]? {
            WrittenAnswerDiff.forResult(WrittenAnswerCheck.check(typed, against: expected), expected: expected)
        }
        let berechtigung = noun("Berechtigung", "die")
        #expect(diff("die Berechtigung", berechtigung) == nil)
        #expect(diff("die Erlaubnis", berechtigung) == nil)
        let lower = diff("die berechtigung", berechtigung)
        #expect(lower?.first == LetterDiffPart(kind: .same, text: "die "))
        #expect(lower?.contains(LetterDiffPart(kind: .wrong, text: "b", expected: "B")) == true)
        // The article as its own part.
        let article = diff("der Berechtigung", berechtigung)
        #expect(article?.first == LetterDiffPart(kind: .wrong, text: "der", expected: "die"))
        let noArticle = diff("Berechtigung", berechtigung)
        #expect(noArticle?.first == LetterDiffPart(kind: .missing, text: "die "))
        let ending = diff("die Berechtigungen", berechtigung)
        #expect(ending?.last == LetterDiffPart(kind: .extra, text: "en"))
    }

    // MARK: Q8: another number is another ending

    @Test func femininePluralsAndOtherPluralsAreAnEnding() {
        #expect(check("die Entwicklerinnen", noun("Entwicklerin", "die")) == .ending)
        #expect(check("die Entwicklerin", noun("Entwicklerinnen", "die")) == .ending)
        #expect(check("die Kolleginnen", noun("Kollegin", "die")) == .ending)
        #expect(check("die Ergebnisse", noun("Ergebnis", "das")) == .articleWrong)
        #expect(WrittenAnswerCheck.check("das Ergebnisse", against: noun("Ergebnis", "das")).wordVerdict == .ending)
        #expect(check("die Museen", noun("Museum", "das")) == .articleWrong)
        #expect(WrittenAnswerCheck.check("das Museen", against: noun("Museum", "das")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("das Praktika", against: noun("Praktikum", "das")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("das Themen", against: noun("Thema", "das")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("die Firmen", against: noun("Firma", "die")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("die Mütter", against: noun("Mutter", "die")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("der Gärten", against: noun("Garten", "der")).wordVerdict == .ending)
        #expect(WrittenAnswerCheck.check("die Hände", against: noun("Hand", "die")).wordVerdict == .ending)
        // Still slips, not endings: a dropped umlaut, ß as ss, another person.
        #expect(check("das Madchen", noun("Mädchen", "das")) == .umlautEszett)
        #expect(check("die Strasse", noun("Straße", "die")) == .umlautEszett)
        let schoen = WrittenAnswerCheck.expected(german: "schon", article: nil, wordType: "adverb", asksArticle: false)
        #expect(check("schön", schoen) == .umlautEszett)
        #expect(check("die Entwickler", noun("Entwicklerin", "die")) != .ending)
        #expect(WrittenVerdict.ending.suggestion == .didntKnow)
    }

    // MARK: Which cards

    @Test func theCardFilterKeepsOrderAndSaysWhenEmpty() {
        let phrases: Set<Int> = [1, 4]
        let fresh: Set<Int> = [0, 1, 2]
        let order = [4, 2, 1, 0, 3]
        #expect(WriteCardFilter.all.apply(to: order, faceOn: true, isPhrase: phrases.contains, neverReviewed: fresh.contains) == order)
        #expect(WriteCardFilter.phrases.apply(to: order, faceOn: true, isPhrase: phrases.contains, neverReviewed: fresh.contains) == [4, 1])
        #expect(WriteCardFilter.newWords.apply(to: order, faceOn: true, isPhrase: phrases.contains, neverReviewed: fresh.contains) == [2, 1, 0])
        // Face off: nothing is filtered.
        #expect(WriteCardFilter.phrases.apply(to: order, faceOn: false, isPhrase: phrases.contains, neverReviewed: fresh.contains) == order)
        #expect(WriteCardFilter.phrases.apply(to: order, faceOn: true, isPhrase: { _ in false }, neverReviewed: fresh.contains).isEmpty)
        #expect(WriteCardFilter.phrases.emptyMessage.contains("no phrase cards"))
        #expect(WriteCardFilter.countLine(1, of: 1) == "1 of 1 card")
        let defaults = UserDefaults(suiteName: "WriteFaceFeedbackTests-\(UUID())")!
        #expect(WriteCardFilter.stored(defaults) == .all)
    }

    // MARK: Q5: write it again after a miss

    @Test func theRewriteIsOfferedAfterAMissAndNeverScored() {
        let right = WriteFaceRules.revealTyped("die Berechtigung", prompt: cue, usedHint: false)
        #expect(!WriteFaceRules.offersRewrite(right.outcome, ink: false))
        let lower = WriteFaceRules.revealTyped("die berechtigung", prompt: cue, usedHint: false)
        #expect(!WriteFaceRules.offersRewrite(lower.outcome, ink: false))
        let miss = WriteFaceRules.revealTyped("der Berechtigung", prompt: cue, usedHint: false)
        #expect(WriteFaceRules.offersRewrite(miss.outcome, ink: false))
        let empty = WriteFaceRules.revealTyped("", prompt: cue, usedHint: false)
        #expect(WriteFaceRules.offersRewrite(empty.outcome, ink: false))
        #expect(WriteFaceRules.offersRewrite(WriteFaceRules.revealInk(wrote: true, usedHint: false), ink: true))
        #expect(WriteFaceRules.rewriteIsRight("die Berechtigung", prompt: cue))
        #expect(!WriteFaceRules.rewriteIsRight("der Berechtigung", prompt: cue))
    }

    // MARK: Q6: the pad's place

    @Test func thePadDefaultsTallerAndCentred() {
        let rect = WritePadFrame.defaultRect(areaWidth: 1000, areaHeight: 500)
        #expect(rect == PadRect(x: 160, y: 0, width: 680, height: 300))
        // A short area: the whole of it.
        #expect(WritePadFrame.defaultRect(areaWidth: 400, areaHeight: 200) == PadRect(x: 0, y: 0, width: 400, height: 200))
        #expect(WritePadFrame.rect(stored: nil, areaWidth: 1000, areaHeight: 500) == rect)
        #expect(WritePadFrame.rect(stored: "garbage", areaWidth: 1000, areaHeight: 500) == rect)
    }

    @Test func thePadStaysInsideAndAtLeastItsMinimum() {
        let area = (w: 800.0, h: 400.0)
        let moved = WritePadFrame.moved(PadRect(x: 100, y: 50, width: 300, height: 200), dx: 900, dy: -300,
                                        areaWidth: area.w, areaHeight: area.h)
        #expect(moved == PadRect(x: 500, y: 0, width: 300, height: 200))
        let shrunk = WritePadFrame.resized(PadRect(x: 100, y: 50, width: 300, height: 200), dw: -500, dh: -500,
                                           areaWidth: area.w, areaHeight: area.h)
        #expect(shrunk == PadRect(x: 100, y: 50, width: WritePadFrame.minWidth, height: WritePadFrame.minHeight))
        let grown = WritePadFrame.resized(PadRect(x: 100, y: 50, width: 300, height: 200), dw: 2000, dh: 2000,
                                          areaWidth: area.w, areaHeight: area.h)
        #expect(grown == PadRect(x: 100, y: 50, width: 700, height: 350))
        // An area smaller than the minimum: the pad is the area.
        #expect(WritePadFrame.clamp(PadRect(x: 30, y: 30, width: 50, height: 50), areaWidth: 150, areaHeight: 90)
                == PadRect(x: 0, y: 0, width: 150, height: 90))
    }

    @Test func thePadsPlaceRoundTripsAndFollowsTheArea() {
        let rect = PadRect(x: 200, y: 100, width: 400, height: 200)
        let frame = WritePadFrame.normalised(rect, areaWidth: 800, areaHeight: 400)
        #expect(frame == WritePadFrame(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        let back = WritePadFrame(stored: frame.stored)
        #expect(back == frame)
        #expect(back?.rect(areaWidth: 800, areaHeight: 400) == rect)
        // Rotated to a narrower, taller area: the same share of it.
        #expect(back?.rect(areaWidth: 600, areaHeight: 800) == PadRect(x: 150, y: 200, width: 300, height: 400))
        #expect(WritePadFrame(stored: "") == nil)
        #expect(WritePadFrame(stored: "0.1,0.2,0,0.4") == nil)
    }
}
