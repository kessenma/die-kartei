//
//  WriteListTests.swift
//  german-ai-flashcardsTests
//
//  Schreiben as a list (iPad; docs/WRITING_RECALL.md ▸ Liste): the state machine behind the rows
//  (`WriteListRound`: commit on move-on, the learner always taps, misses come back at the end,
//  unrated rows asked at the end, nothing applied twice across a pause) and the row geometry
//  (`WriteListLayout`).
//

import CoreGraphics
import Foundation
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct WriteListRoundTests {

    private let inkWritten = WriteFaceRules.revealInk(wrote: true, usedHint: false)
    private let inkBlank = WriteFaceRules.revealInk(wrote: false, usedHint: false)
    private let inkHinted = WriteFaceRules.revealInk(wrote: true, usedHint: true)

    private func round(_ mode: WriteListMode = .anki, cards: [Int] = [0, 1, 2, 3], repeatMissed: Bool = true) -> WriteListRound {
        WriteListRound(mode: mode, cards: cards, repeatMissed: repeatMissed)
    }

    @Test func aTappedChipCountsOnlyOnceTheLearnerMovesOn() {
        var list = round()
        let r1 = list.noteWriting(0, wrote: true)
        #expect(r1.isEmpty)
        let r2 = list.reveal(0, outcome: inkWritten)
        #expect(r2.isEmpty)
        let r3 = list.choose(.knew, for: 0)
        #expect(r3)
        #expect(!list.state(0).isCommitted, "a tap alone doesn't apply")
        // Changeable until then.
        let r4 = list.choose(.hard, for: 0)
        #expect(r4)
        let commits = list.noteWriting(1, wrote: true)
        #expect(commits == [WriteListCommit(row: 0, card: 0, chip: .hard, cameBack: false)])
        #expect(list.state(0).committed == .hard)
        let r5 = list.choose(.easy, for: 0)
        #expect(!r5, "an applied row can't change")
        #expect(list.active == 1)
    }

    @Test func everyMoveOnCounts() {
        // The hint, the eye and typing in another row all move on.
        for move in 0..<3 {
            var list = round()
            _ = list.reveal(0, outcome: inkWritten)
            list.choose(.knew, for: 0)
            let commits: [WriteListCommit]
            switch move {
            case 0: commits = list.useHint(1)
            case 1: commits = list.reveal(1, outcome: inkBlank)
            default: commits = list.work(in: 1)
            }
            #expect(commits.map(\.row) == [0], "move \(move)")
        }
        // Working in the same row is not moving on.
        var list = round()
        _ = list.reveal(0, outcome: inkWritten)
        list.choose(.knew, for: 0)
        let r6 = list.work(in: 0)
        #expect(r6.isEmpty)
        // Ink taken away doesn't move on either.
        let r7 = list.noteWriting(1, wrote: false)
        #expect(r7.isEmpty)
        #expect(list.state(0).isOpen)
    }

    @Test func aSuggestionIsNeverAppliedAndIsAskedAtTheEnd() {
        var list = round(cards: [0, 1])
        _ = list.reveal(0, outcome: inkBlank)
        #expect(list.state(0).suggested == .missed, "an empty reveal suggests Didn't know")
        #expect(list.state(0).chosen == nil)
        _ = list.reveal(1, outcome: inkHinted)
        #expect(list.state(1).suggested == .missed, "a hint suggests Didn't know")
        // Moving on and the end apply nothing without a tap.
        let r8 = list.work(in: 1)
        #expect(r8.isEmpty)
        let r9 = list.commitChosen()
        #expect(r9.isEmpty)
        #expect(list.unrated.map(\.id) == [0, 1])
        #expect(!list.canFinish)
        #expect(!list.isFinished)
        list.choose(.missed, for: 0)
        list.choose(.knew, for: 1)
        #expect(list.unrated.isEmpty)
        #expect(list.canFinish)
    }

    @Test func inkSuggestsNothingAndTypedAnswersSuggestTheCheckersRating() {
        var list = round()
        _ = list.reveal(0, outcome: inkWritten)
        #expect(list.state(0).suggested == nil, "ink is self-checked")
        let right = WriteFaceOutcome(suggestion: .knew, verdict: .right, assisted: false)
        _ = list.reveal(1, outcome: right)
        #expect(list.state(1).suggested == .knew)
        let mildSlip = WriteFaceOutcome(suggestion: .yourCall, verdict: .spelling, assisted: false, hard: true)
        _ = list.reveal(2, outcome: mildSlip)
        #expect(list.state(2).suggested == .hard, "Anki's Hard for a mild slip")
        var leitner = round(.leitner)
        _ = leitner.reveal(0, outcome: mildSlip)
        #expect(leitner.state(0).suggested == nil, "two buttons have no Hard")
        let r10 = leitner.choose(.hard, for: 0)
        #expect(!r10)
        let r11 = leitner.choose(.easy, for: 0)
        #expect(!r11)
        let r12 = leitner.choose(.knew, for: 0)
        #expect(r12)
    }

    @Test func onlyARevealedRowCanBeRated() {
        var list = round()
        let r13 = list.choose(.knew, for: 0)
        #expect(!r13)
        _ = list.noteWriting(0, wrote: true)
        let r14 = list.choose(.knew, for: 0)
        #expect(!r14)
        let r15 = list.reveal(0, outcome: inkWritten)
        #expect(r15.isEmpty)
        let r16 = list.reveal(0, outcome: inkBlank)
        #expect(r16.isEmpty, "a second reveal changes nothing")
        #expect(list.state(0).outcome == inkWritten)
        let r17 = list.noteWriting(0, wrote: false)
        #expect(r17.isEmpty)
        #expect(list.state(0).wrote, "a revealed row's ink is locked")
    }

    @Test func aMissComesBackAtTheEndAtMostTwice() {
        var list = round(cards: [5, 6])
        _ = list.reveal(0, outcome: inkWritten)
        list.choose(.missed, for: 0)
        let first = list.work(in: 1)
        #expect(first == [WriteListCommit(row: 0, card: 5, chip: .missed, cameBack: true)])
        #expect(list.rows.map(\.card) == [5, 6, 5])
        #expect(list.rows.map(\.pass) == [0, 0, 1])
        #expect(list.startsReturns(at: 2))
        #expect(!list.startsReturns(at: 1))
        #expect(list.lapses == [5])
        // Missed again on its return: back once more, then no more (`AnkiSessionRules.maxRequeues`).
        _ = list.reveal(1, outcome: inkWritten); list.choose(.knew, for: 1)
        var both = list.reveal(2, outcome: inkWritten)  // moving on applies row 1
        list.choose(.missed, for: 2)
        both += list.commitChosen()
        #expect(both.map(\.cameBack) == [false, true])
        #expect(list.rows.map(\.card) == [5, 6, 5, 5])
        _ = list.reveal(3, outcome: inkWritten); list.choose(.missed, for: 3)
        let r18 = list.commitChosen()
        #expect(r18 == [WriteListCommit(row: 3, card: 5, chip: .missed, cameBack: false)])
        #expect(list.isFinished)
        #expect(list.requeueCounts[5] == 2)
    }

    @Test func returnsFollowTheModeAndTheSetting() {
        var leitner = round(.leitner, cards: [0])
        _ = leitner.reveal(0, outcome: inkWritten); leitner.choose(.missed, for: 0)
        let r19 = leitner.commitChosen()
        #expect(r19.first?.cameBack == true, "Leitner re-queues a wrong card too")

        var classic = round(.classic, cards: [0])
        _ = classic.reveal(0, outcome: inkWritten); classic.choose(.missed, for: 0)
        let r20 = classic.commitChosen()
        #expect(r20.first?.cameBack == false)
        #expect(classic.lapses.isEmpty, "the quiz counts its misses from its results")
        #expect(classic.isFinished)

        var off = round(cards: [0], repeatMissed: false)
        _ = off.reveal(0, outcome: inkWritten); off.choose(.missed, for: 0)
        let r21 = off.commitChosen()
        #expect(r21.first?.cameBack == false)
        #expect(off.lapses == [0], "still a miss of the session")
        #expect(off.rows.count == 1)
    }

    /// A whole round with pauses in between: every row is applied exactly once, whatever order the
    /// learner works in and however often the round is paused.
    @Test func everyRowIsAppliedExactlyOnce() {
        var list = round(cards: Array(0..<6))
        var applied: [Int: Int] = [:]
        func apply(_ commits: [WriteListCommit]) { for c in commits { applied[c.row, default: 0] += 1 } }
        // Out of order: 2, 0, 5, then a pause, 1, 3, 4.
        for row in [2, 0, 5] {
            apply(list.noteWriting(row, wrote: true))
            apply(list.reveal(row, outcome: inkWritten))
            list.choose(row == 5 ? .missed : .knew, for: row)
        }
        apply(list.commitChosen())  // pause
        apply(list.commitChosen())  // pause again
        for row in [1, 3, 4] {
            apply(list.reveal(row, outcome: inkWritten))
            list.choose(.good, for: row)
        }
        apply(list.commitChosen())
        // Card 5's return.
        let back = list.rows.last!
        #expect(back.card == 5 && back.pass == 1)
        apply(list.reveal(back.id, outcome: inkWritten))
        list.choose(.knew, for: back.id)
        apply(list.commitChosen())
        #expect(list.isFinished)
        #expect(applied.count == list.rows.count)
        #expect(applied.values.allSatisfy { $0 == 1 })
    }

    /// What a pause saves: applied rows first, so a resume (from `done` on) asks only the rest.
    @Test func thePausedQueueResumesAfterTheAppliedRows() {
        var list = round(cards: [7, 8, 9])
        var applied: [WriteListCommit] = []
        applied += list.reveal(1, outcome: inkWritten); list.choose(.knew, for: 1)
        applied += list.reveal(2, outcome: inkWritten); list.choose(.missed, for: 2)
        applied += list.reveal(0, outcome: inkBlank)  // shown, only suggested
        applied += list.commitChosen()
        #expect(applied.map(\.row) == [1, 2])
        let saved = list.savedOrder
        #expect(saved.cards == [8, 9, 7, 9])
        #expect(saved.done == 2)
        #expect(list.firstOpenCard == 7)
        // Resumed from there, the list asks card 7 and card 9's return; 8 and 9 aren't asked again.
        let resumed = WriteListRound(mode: .anki, cards: Array(saved.cards[saved.done...]), repeatMissed: true,
                                     lapses: list.lapses, requeueCounts: list.requeueCounts, totalCards: 3)
        #expect(resumed.rows.map(\.card) == [7, 9])
        #expect(resumed.rows.map(\.pass) == [0, 0])
        #expect(resumed.doneCards == 2, "8 and 9 were rated; 9 still comes back")
    }

    @Test func theHeaderCountsCardsRatedOnce() {
        var list = round(cards: [0, 1])
        #expect(list.totalCards == 2 && list.doneCards == 0)
        _ = list.reveal(0, outcome: inkWritten); list.choose(.missed, for: 0)
        _ = list.work(in: 1)
        #expect(list.doneCards == 1, "a card that comes back was rated")
        #expect(list.remainingCards == 2, "and still has a row to go")
        _ = list.reveal(1, outcome: inkWritten); list.choose(.knew, for: 1)
        _ = list.commitChosen()
        #expect(list.doneCards == 2)
        #expect(list.remainingCards == 1)
        // Resumed with cards done before the list: they count.
        let resumed = WriteListRound(mode: .anki, cards: [4, 5], repeatMissed: true, totalCards: 10)
        #expect(resumed.doneCards == 8)
    }

    @Test func aCardTheOneCardPlayerRequeuedComesInAsAReturn() {
        let list = WriteListRound(mode: .anki, cards: [3, 4, 3], repeatMissed: true)
        #expect(list.rows.map(\.pass) == [0, 0, 1])
        #expect(list.startsReturns(at: 2))
        #expect(list.totalCards == 2)
    }

    @Test func chipsAreTheModesOwn() {
        #expect(WriteListChip.chips(for: .anki) == [.missed, .hard, .knew, .easy])
        #expect(WriteListChip.chips(for: .leitner) == [.missed, .knew])
        #expect(WriteListChip.chips(for: .classic) == [.missed, .knew])
        #expect(WriteListChip.allCases.map { $0.label(in: .anki) } == ["Didn't know", "Hard", "Good", "Easy"])
        #expect(WriteListChip.missed.label(in: .leitner) == "Wrong")
        #expect(WriteListChip.knew.label(in: .leitner) == "Correct")
        #expect(WriteListChip.missed.label(in: .classic).hasPrefix("✗"))
        #expect(WriteListChip.knew.label(in: .classic).hasPrefix("✓"))
        #expect(WriteListChip.allCases.map(\.ankiRating) == [.again, .hard, .good, .easy])
        #expect(WriteListChip(nil) == nil)
        #expect(WriteListChip(.didntKnow) == .missed)
    }
}

extension WriteListChip {
    /// Test shorthand: Anki's Good.
    static var good: WriteListChip { .knew }
}

@MainActor
@Suite struct WriteListLayoutTests {

    @Test func rowsAre124PointsAndTallerForPhrasesAndSentences() {
        #expect(WriteListLayout.height(tall: false) == 124)
        #expect(WriteListLayout.height(tall: true) > 124)
        #expect(!WriteListLayout.isTall(kind: .cue, isPhrase: false))
        #expect(WriteListLayout.isTall(kind: .cue, isPhrase: true))
        #expect(WriteListLayout.isTall(kind: .sentence, isPhrase: false))
        #expect(WriteListLayout.isTall(kind: .phrase, isPhrase: true))
        #expect(WriteListLayout.foldedHeight(tall: false) < WriteListLayout.height(tall: false))
    }

    /// The bands the layout counts are the ones the paper rules: `PencilBlankPaper` draws a line
    /// every `lineSpacing` from one spacing down to one spacing above the bottom.
    @Test func theBandsMatchThePapersLines() {
        for tall in [false, true] {
            let strip = CGSize(width: 476, height: WriteListLayout.height(tall: tall))
            let sheet = WriteListLayout.sheetSize(strip: strip)
            var lines = 0
            var y = WriteListLayout.lineSpacing
            while y <= sheet.height - WriteListLayout.lineSpacing { lines += 1; y += WriteListLayout.lineSpacing }
            #expect(WriteListLayout.bandCount(stripHeight: strip.height) == lines + 1, "tall \(tall)")
            #expect(abs(strip.width / sheet.width - WriteListLayout.zoom) < 0.01)
        }
        #expect(WriteListLayout.bandCount(stripHeight: 124) == 3)
        #expect(WriteListLayout.band(atY: 0, stripHeight: 124) == 0)
        #expect(WriteListLayout.band(atY: 50, stripHeight: 124) == 1)
        #expect(WriteListLayout.band(atY: 500, stripHeight: 124) == 2)
        #expect(WriteListLayout.band(atY: -5, stripHeight: 124) == 0)
    }

    @Test func theGermanGoesUnderTheInkLinedUpWithIt() {
        let strip = CGSize(width: 476, height: 124)
        // Ink in the middle band (paper points 32…50 → screen 45…70), starting 20 points in.
        let ink = CGRect(x: 14, y: 32, width: 150, height: 18)
        let slot = WriteListLayout.answerSlot(inkBounds: ink, stripSize: strip, answerWidth: 180)
        #expect(slot.band == 2)
        #expect(abs(slot.x - 14 * WriteListLayout.zoom) < 0.01)
        // Ink in the top band: the German in the middle one.
        let high = WriteListLayout.answerSlot(inkBounds: CGRect(x: 10, y: 6, width: 80, height: 18),
                                              stripSize: strip, answerWidth: 100)
        #expect(high.band == 1)
        // Ink in the last band, or reaching into the next one: under the strip.
        #expect(WriteListLayout.answerSlot(inkBounds: CGRect(x: 10, y: 62, width: 80, height: 20),
                                           stripSize: strip, answerWidth: 100).band == nil)
        #expect(WriteListLayout.answerSlot(inkBounds: CGRect(x: 10, y: 10, width: 80, height: 60),
                                           stripSize: strip, answerWidth: 100).band == nil)
        // No ink (typed, or a blank row): under the strip at the inset.
        let none = WriteListLayout.answerSlot(inkBounds: nil, stripSize: strip, answerWidth: 100)
        #expect(none.band == nil && none.x == 12)
        // Ink far right: the German stays inside the strip.
        let right = WriteListLayout.answerSlot(inkBounds: CGRect(x: 300, y: 32, width: 30, height: 18),
                                               stripSize: strip, answerWidth: 200)
        #expect(right.x + 200 <= strip.width)
    }

    @Test func foldedInkShrinksToItsLineAndKeepsItsShape() {
        let big = WriteListLayout.foldedInkSize(ink: CGSize(width: 200, height: 40), maxWidth: 200, maxHeight: 40)
        #expect(big.width <= 200 && big.height <= 40)
        #expect(abs(big.width / big.height - 5) < 0.01)
        let small = WriteListLayout.foldedInkSize(ink: CGSize(width: 20, height: 10), maxWidth: 200, maxHeight: 60)
        #expect(small == CGSize(width: 20 * WriteListLayout.zoom, height: 10 * WriteListLayout.zoom), "never grown")
        #expect(WriteListLayout.foldedInkSize(ink: .zero, maxWidth: 100, maxHeight: 40) == .zero)
    }

    @Test func theStripTakesWhatTheCueAndTheRowEndLeave() {
        let narrow: CGFloat = 788 - 236 - 76
        #expect(WriteListLayout.stripWidth(rowWidth: 788) == narrow)
        let widest: CGFloat = WriteListLayout.maxRowWidth - 236 - 76
        #expect(WriteListLayout.stripWidth(rowWidth: 2000) == widest)
        let least: CGFloat = 160
        #expect(WriteListLayout.stripWidth(rowWidth: 300) == least)
    }
}

@MainActor
@Suite struct WriteFaceLayoutTests {

    @Test func theListIsAnIPadChoiceOffByDefault() {
        #expect(WriteFaceLayout.key == "cards.writeFaceLayout")
        let defaults = UserDefaults(suiteName: "WriteFaceLayoutTests")!
        defaults.removePersistentDomain(forName: "WriteFaceLayoutTests")
        #expect(WriteFaceLayout.stored(defaults) == .oneCard)
        defaults.set("list", forKey: WriteFaceLayout.key)
        #expect(WriteFaceLayout.stored(defaults) == .list)
        defaults.set("nonsense", forKey: WriteFaceLayout.key)
        #expect(WriteFaceLayout.stored(defaults) == .oneCard)

        #expect(WriteFaceLayout.usesList(layout: .list, iPad: true, faceOn: true, rated: true))
        #expect(!WriteFaceLayout.usesList(layout: .oneCard, iPad: true, faceOn: true, rated: true))
        #expect(!WriteFaceLayout.usesList(layout: .list, iPad: false, faceOn: true, rated: true), "iPhone and Mac keep one card")
        #expect(!WriteFaceLayout.usesList(layout: .list, iPad: true, faceOn: false, rated: true))
        #expect(!WriteFaceLayout.usesList(layout: .list, iPad: true, faceOn: true, rated: false),
                "a loose set of cards with no ratings keeps one card")
        #expect(WriteFaceLayout.allCases.map(\.label) == ["Eine Karte · One card", "Liste · List"])
    }

    #if DEBUG
    @Test func theListsDebugScreensExist() {
        let list: [WriteFaceDebugOpen] = [.writeList, .writeListWriting, .writeListRevealed, .writeListEnd, .writeListUnrated]
        for open in list {
            #expect(open.isList)
            #expect(WriteFaceDebugOpen(argument: open.rawValue) == open)
        }
        #expect(WriteFaceDebugOpen.writeList.listScript == nil)
        #expect(WriteFaceDebugOpen.writeListEnd.listScript?.finish == true)
        #expect(WriteFaceDebugOpen.writeListWriting.listScript?.steps.last?.reveal == false)
        #expect(!WriteFaceDebugOpen.writeFace.isList)
    }
    #endif
}
