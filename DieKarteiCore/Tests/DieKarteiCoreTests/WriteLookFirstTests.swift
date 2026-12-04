import Foundation
import Testing
@testable import DieKarteiCore

/// Look–cover–write on the Schreiben face (docs/WRITING_RECALL.md ▸ Phase 2): which showing starts
/// with the word in view, and that an answer written after it is assisted (invariant 3).
@MainActor
@Suite struct WriteLookFirstTests {
    let cue = WriteRecallPlanner.prompt(
        for: WriteRecallCard(german: "Berechtigung", english: "permission", article: "die", wordType: "noun",
                             example: nil),
        trust: .trusted)

    @Test func onlyANewCardsFirstShowingLooksFirst() {
        #expect(WriteFaceRules.looksFirst(settingOn: true, neverReviewed: true, firstShowing: true, covered: false))
        #expect(!WriteFaceRules.looksFirst(settingOn: false, neverReviewed: true, firstShowing: true, covered: false))
        #expect(!WriteFaceRules.looksFirst(settingOn: true, neverReviewed: false, firstShowing: true, covered: false))
        // A card rated Again comes back to be written without the look.
        #expect(!WriteFaceRules.looksFirst(settingOn: true, neverReviewed: true, firstShowing: false, covered: false))
        // Covered in full screen: the player behind doesn't show it again.
        #expect(!WriteFaceRules.looksFirst(settingOn: true, neverReviewed: true, firstShowing: true, covered: true))
    }

    @Test func aRightAnswerAfterTheLookIsAssistedButStaysRight() {
        let typed = WriteFaceRules.revealTyped("die Berechtigung", prompt: cue, usedHint: false)
        let after = WriteFaceRules.afterLook(typed.outcome)
        #expect(after.suggestion == .didntKnow)
        #expect(after.verdict == .right && after.shownFirst && after.countsAssisted && !after.assisted)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: typed.result, usedHint: false,
                                              assisted: after.assisted, shownFirst: after.shownFirst)
        #expect(line.title == "Richtig · Right")
        #expect(line.detail?.contains("counts as Didn't know") == true)
    }

    @Test func inkAfterTheLookIsAssistedToo() {
        let ink = WriteFaceRules.afterLook(WriteFaceRules.revealInk(wrote: true, usedHint: false))
        #expect(ink.suggestion == .didntKnow && ink.verdict == nil && ink.shownFirst)
        let line = WriteFaceRules.verdictLine(prompt: cue, result: nil, usedHint: false,
                                              assisted: ink.assisted, shownFirst: true)
        #expect(line.title == "Compare your writing")
        let blank = WriteFaceRules.afterLook(WriteFaceRules.revealInk(wrote: false, usedHint: false))
        let blankLine = WriteFaceRules.verdictLine(prompt: cue, result: nil, usedHint: false,
                                                   assisted: blank.assisted, shownFirst: true)
        #expect(blankLine.title == "Shown before writing")
    }

    @Test func outcomesWithoutTheLookAreUnchanged() {
        let r = WriteFaceRules.revealTyped("die Berechtigung", prompt: cue, usedHint: false)
        #expect(r.outcome == WriteFaceOutcome(suggestion: .knew, verdict: .right, assisted: false))
        #expect(!r.outcome.shownFirst && !r.outcome.countsAssisted)
    }
}
