//
//  SchreibblattPenRowTests.swift
//  german-ai-flashcardsTests
//
//  The row the pen is in (Services/SchreibblattPenRow.swift, docs/SCHREIBBLATT.md ▸ Bilder ▸ Which
//  row the pen is in): a stroke's row from its upper half, and the 0.7 s guardrail before the row
//  changes, as Kyle met them on his iPad: a g whose tail hangs into the next row flipped the
//  Spickzettel and the picture to the next word.
//  On the A4 five-of-five: page 1 holds the Vorlage and passes 1–3; rows are 28 pt.
//

import CoreGraphics
import Foundation
import Testing
@testable import Die_Kartei

@Suite struct SchreibblattPenRowTests {

    static let words: [SchreibblattWord] = [
        .init(german: "das Haus", english: "the house"),
        .init(german: "der Hund", english: "the dog"),
        .init(german: "die Stadt", english: "the city"),
        .init(german: "das Buch", english: "the book"),
        .init(german: "der Löffel", english: "the spoon"),
    ]

    private let sheet = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)

    private func pass(_ n: Int) -> SchreibblattLayout.Table {
        sheet.writingTables.first { $0.repetition == n }!
    }

    private func row(_ r: Int, pass n: Int = 1) -> SchreibblattLayout.Row { pass(n).rows[r] }

    private func cell(_ r: Int, pass n: Int = 1) -> SchreibblattLayout.Cell {
        SchreibblattLayout.Cell(table: pass(n).id, row: r, word: pass(n).rows[r].word)
    }

    // Strokes as a hand writes them on the row's bottom rule (sheet space).

    /// A letter on the line: `height` tall, sitting on the row's bottom rule.
    private func letter(_ r: Int, pass n: Int = 1, x: CGFloat = 20, height: CGFloat = 12) -> CGRect {
        let row = row(r, pass: n)
        return CGRect(x: row.germanCell.minX + x, y: row.frame.maxY - 1 - height, width: 9, height: height)
    }

    /// A g / y / j: a `body` on the line and a `tail` hanging below it, into the next row.
    private func descender(_ r: Int, x: CGFloat = 40, body: CGFloat = 13, tail: CGFloat = 16) -> CGRect {
        let line = row(r).frame.maxY
        return CGRect(x: row(r).germanCell.minX + x, y: line - body, width: 10, height: body + tail)
    }

    /// An umlaut's dots: tiny, just above the letter, so they may sit in the row above.
    private func dots(_ r: Int) -> CGRect {
        CGRect(x: row(r).germanCell.minX + 30, y: row(r).frame.minY - 3, width: 5, height: 3)
    }

    // MARK: - A stroke's row

    @Test func aDescenderCountsForItsOwnRowThoughItsMiddleIsInTheNext() {
        let g = descender(1)
        // The bounding box's middle is in row 2: what the old rule went by.
        #expect(sheet.cell(at: CGPoint(x: g.midX, y: g.midY))?.row == 2)
        #expect(sheet.penCell(for: g) == cell(1))
    }

    @Test func aTailUpToThreeTimesTheBodyStaysInTheRow() {
        // A small y with a long loop: body 8 pt, tail 22 pt.
        #expect(sheet.penCell(for: descender(1, body: 8, tail: 22)) == cell(1))
        // A long z or f tail from a tall letter.
        #expect(sheet.penCell(for: descender(1, body: 22, tail: 26)) == cell(1))
    }

    @Test func aLetterInTheNextRowIsThatRowsEvenTouchingTheLineAbove() {
        #expect(sheet.penCell(for: letter(2)) == cell(2))
        // A capital whose top touches row 1 by 2 pt: row 2, and it does not cross into row 1.
        let capital = letter(2, height: 27 + 2)
        #expect(sheet.penCell(for: capital) == cell(2))
        #expect(!sheet.stroke(capital, reaches: cell(1)))
        #expect(sheet.stroke(descender(1), reaches: cell(2)))
    }

    @Test func dotsAndStrokesOffTheTablesCountForNoRow() {
        #expect(sheet.penCell(for: dots(2)) == nil)
        #expect(sheet.penCell(for: CGRect(x: 2, y: row(1).frame.minY, width: 20, height: 12)) == nil)
    }

    @Test func aFlatStrokeGoesByItsMiddle() {
        // A t-bar or a dash: no height to split.
        let dash = CGRect(x: row(3).germanCell.minX + 20, y: row(3).frame.midY, width: 24, height: 0.3)
        #expect(sheet.penCell(for: dash) == cell(3))
    }

    @Test func aStrokeInTheVorlageCountsForTheVorlage() {
        let vorlage = sheet.tables.first { $0.isVorlage }!
        let stroke = CGRect(x: vorlage.rows[2].germanCell.minX + 20, y: vorlage.rows[2].frame.maxY - 13,
                            width: 9, height: 12)
        #expect(sheet.penCell(for: stroke) == SchreibblattLayout.Cell(table: vorlage.id, row: 2))
    }

    // MARK: - The guardrail

    /// Row 1 being written since t = 0.
    private func writingRow1() -> SchreibblattPenRow {
        var follow = SchreibblattPenRow()
        follow.land(letter(1), in: sheet, at: 0)
        return follow
    }

    @Test func theFirstStrokeSetsTheRowAtOnce() {
        let follow = writingRow1()
        #expect(follow.current == cell(1))
        #expect(follow.pending == nil)
    }

    @Test func theGDescenderNeverMovesTheRow() {
        var follow = writingRow1()
        follow.land(descender(1), in: sheet, at: 0.3)
        #expect(follow.current == cell(1))
        #expect(follow.pending == nil)
        follow.advance(to: 3)
        #expect(follow.current == cell(1))
    }

    @Test func aYOrJTailInTheMiddleOfAWordStays() {
        var follow = writingRow1()
        follow.land(letter(1, x: 30), in: sheet, at: 0.2)
        follow.land(descender(1, x: 42, body: 9, tail: 20), in: sheet, at: 0.4)
        follow.land(letter(1, x: 56), in: sheet, at: 0.6)
        follow.advance(to: 1.5)
        #expect(follow.current == cell(1))
    }

    @Test func umlautDotsNeitherStartNorStopASwitch() {
        var follow = writingRow1()
        // Dots drifting into row 0 start nothing.
        follow.land(dots(1), in: sheet, at: 0.3)
        #expect(follow.current == cell(1))
        #expect(follow.pending == nil)
        // A switch to row 2 under way: the ü's dots, up in row 1, do not cancel it.
        follow.land(letter(2), in: sheet, at: 1.0)
        follow.land(dots(2), in: sheet, at: 1.2)
        #expect(follow.pending?.cell == cell(2))
        follow.advance(to: 1.7)
        #expect(follow.current == cell(2))
    }

    @Test func theFirstStrokeInANewRowSwitchesAfterTheDwell() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        #expect(follow.current == cell(1))
        #expect(follow.nextDeadline == 5 + SchreibblattPenRow.dwell)
        follow.advance(to: 5.6)
        #expect(follow.current == cell(1))
        follow.advance(to: 5.7)
        #expect(follow.current == cell(2))
        #expect(SchreibblattPenRow.dwell == 0.7)
    }

    @Test func writingBackInTheOldRowCancelsTheSwitch() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        follow.land(letter(1, x: 60), in: sheet, at: 5.3)
        #expect(follow.pending == nil)
        follow.advance(to: 7)
        #expect(follow.current == cell(1))
    }

    @Test func aStrokeCrossingBothRowsCancelsTheSwitch() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        // A tall stroke counted for row 2 that reaches well up into row 1.
        let tall = CGRect(x: row(2).germanCell.minX + 50, y: row(1).frame.maxY - 8, width: 8, height: 34)
        #expect(sheet.penCell(for: tall) == cell(2))
        follow.land(tall, in: sheet, at: 5.2)
        #expect(follow.pending == nil)
        follow.advance(to: 6)
        #expect(follow.current == cell(1))
        // On its own it starts nothing either.
        follow.land(tall, in: sheet, at: 8)
        follow.advance(to: 10)
        #expect(follow.current == cell(1))
    }

    @Test func twoQuickStrokesInTheNewRowSwitchADwellAfterTheFirst() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        follow.land(letter(2, x: 32), in: sheet, at: 5.2)
        #expect(follow.pending == .init(cell: cell(2), since: 5))
        follow.advance(to: 5.69)
        #expect(follow.current == cell(1))
        follow.advance(to: 5.7)
        #expect(follow.current == cell(2))
    }

    @Test func aStrokeInAnotherTableSwitchesAtOnce() {
        var follow = writingRow1()
        follow.land(letter(3, pass: 2), in: sheet, at: 5)
        #expect(follow.current == cell(3, pass: 2))
        #expect(follow.pending == nil)
    }

    @Test func weiterDropsASwitchWaitingInTheOldTable() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        follow.leaveTable()
        follow.advance(to: 7)
        #expect(follow.current == cell(1))
    }

    @Test func aLateWakeStillSwitchesBeforeTheNextStrokeCounts() {
        // The screen woke late: the next stroke itself lets the waiting switch happen first.
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        follow.land(letter(1), in: sheet, at: 6)
        // Row 2 was confirmed at 5.7, so a stroke in row 1 at 6 is a new switch back, waiting.
        #expect(follow.current == cell(2))
        #expect(follow.pending?.cell == cell(1))
    }

    // MARK: - With „Vor der Zeile"

    /// The picture's row, as `.schreibblattLivePictures` asks: the guardrail's row and rest.
    private func pictureRow(_ follow: SchreibblattPenRow, written: Set<Int>,
                            timing: SchreibblattPictureTiming = .beforeRow) -> Int? {
        let pen = follow.current.flatMap { $0.table == pass(1).id ? $0.row : nil }
        return SchreibblattPictureTiming.row(timing, rowCount: 5, penRow: pen,
                                            penRowWritten: pen.map(written.contains) ?? false,
                                            paused: follow.rested, written: written)
    }

    @Test func theRestStillBringsTheNextRowsPicture() {
        var follow = writingRow1()
        follow.land(letter(1, x: 40), in: sheet, at: 0.5)
        #expect(follow.nextDeadline == 0.5 + SchreibblattPictureTiming.pause)
        follow.advance(to: 1.6)
        #expect(!follow.rested)
        #expect(pictureRow(follow, written: [0, 1]) == 1)
        follow.advance(to: 1.7)
        #expect(follow.rested)
        #expect(pictureRow(follow, written: [0, 1]) == 2)
    }

    @Test func theNextRowsPictureStaysWhileTheMoveIsConfirmed() {
        // Row 1 written, the pen rested: row 2's picture is up. Writing row 2 must not take it
        // back for the 0.7 s the guardrail waits, and confirming must not change it either.
        var follow = writingRow1()
        follow.advance(to: 2)
        var shown: [Int?] = [pictureRow(follow, written: [0, 1])]
        follow.land(letter(2), in: sheet, at: 3)
        shown.append(pictureRow(follow, written: [0, 1]))
        follow.land(letter(2, x: 32), in: sheet, at: 3.3)
        shown.append(pictureRow(follow, written: [0, 1]))
        follow.advance(to: 3.7)
        #expect(follow.current == cell(2))
        shown.append(pictureRow(follow, written: [0, 1]))
        #expect(shown == [2, 2, 2, 2])
    }

    @Test func theRestIsCountedFromTheNewestStrokeNotFromTheSwitch() {
        // No double wait: a word in row 2, then the pen rests. The row switches 0.7 s after its
        // first stroke, the next picture comes 1.2 s after its last.
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 10)
        follow.land(letter(2, x: 32), in: sheet, at: 10.4)
        #expect(follow.nextDeadline == 10 + SchreibblattPenRow.dwell)
        follow.advance(to: 10.7)
        #expect(follow.current == cell(2))
        #expect(follow.nextDeadline == 10.4 + SchreibblattPictureTiming.pause)
        follow.advance(to: 11.6)
        #expect(follow.rested)
        #expect(pictureRow(follow, written: [0, 1, 2]) == 3)
    }

    @Test func goingBackToFixTheRowBringsItsPictureBack() {
        var follow = writingRow1()
        follow.advance(to: 2)
        #expect(pictureRow(follow, written: [0, 1]) == 2)
        follow.land(letter(1, x: 70), in: sheet, at: 3)
        #expect(!follow.rested)
        #expect(pictureRow(follow, written: [0, 1]) == 1)
    }

    @Test func aDescenderAfterTheRestDoesNotFlickerThePicture() {
        // Rested after row 1, then a forgotten g tail in row 1: the learner is still on row 1.
        var follow = writingRow1()
        follow.advance(to: 2)
        follow.land(descender(1, x: 80), in: sheet, at: 3)
        #expect(follow.current == cell(1))
        #expect(pictureRow(follow, written: [0, 1]) == 1)
        // Beim Schreiben: the row's own picture throughout.
        #expect(pictureRow(follow, written: [0, 1], timing: .whileWriting) == 1)
    }

    @Test func beimSchreibenChangesOnlyOnceTheMoveIsConfirmed() {
        var follow = writingRow1()
        follow.land(letter(2), in: sheet, at: 5)
        #expect(pictureRow(follow, written: [0, 1], timing: .whileWriting) == 1)
        follow.advance(to: 5.7)
        #expect(pictureRow(follow, written: [0, 1], timing: .whileWriting) == 2)
    }

    @Test func theCrossfadeIsGentleAndReduceMotionShort() {
        #expect((0.35...0.45).contains(SchreibblattPenRow.crossfade))
        #expect(SchreibblattPenRow.reducedFade < SchreibblattPenRow.crossfade)
    }
}
