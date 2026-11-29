//
//  SchreibblattTableNavTests.swift
//  german-ai-flashcardsTests
//
//  "Nächste Tabelle" (Services/SchreibblattTableNav.swift): which writing table the learner is on,
//  and which one the button brings into view. On the A4 five-of-five, two pages: page 1 holds the
//  Vorlage and passes 1–3, page 2 the Vorlage again and passes 4–5.
//

import CoreGraphics
import Testing
@testable import Die_Kartei

@Suite struct SchreibblattTableNavTests {

    static let words: [SchreibblattWord] = [
        .init(german: "das Haus", english: "the house"),
        .init(german: "der Hund", english: "the dog"),
        .init(german: "das Wasser", english: "the water"),
        .init(german: "das Buch", english: "the book"),
        .init(german: "die Stadt", english: "the city"),
    ]

    private let sheet = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)

    private func pass(_ n: Int) -> SchreibblattLayout.Table {
        sheet.writingTables.first { $0.repetition == n }!
    }

    /// A screen-sized window whose top sits a little above `table`'s label.
    private func screen(at table: SchreibblattLayout.Table, height: CGFloat = 300) -> CGRect {
        CGRect(x: 0, y: table.labelFrame.minY - 10, width: sheet.paper.size.width, height: height)
    }

    @Test func writingTablesRunInPassOrder() {
        #expect(sheet.writingTables.map(\.repetition) == [1, 2, 3, 4, 5])
    }

    @Test func theStrokeOnScreenDecidesTheCurrentTable() {
        // Pass 1 and 2 both on screen; the pen just wrote in 2.
        let visible = CGRect(x: 0, y: pass(1).labelFrame.minY, width: sheet.paper.size.width,
                             height: pass(2).frame.maxY - pass(1).labelFrame.minY)
        let row = pass(2).rows[1].germanCell
        let stroke = CGRect(x: row.midX - 20, y: row.midY - 6, width: 40, height: 12)
        #expect(sheet.currentWritingTable(visible: visible, lastStroke: stroke)?.repetition == 2)
        #expect(sheet.tableAfter(visible: visible, lastStroke: stroke)?.repetition == 3)
    }

    @Test func aStrokeScrolledAwayIsIgnored() {
        let row = pass(1).rows[0].germanCell
        let stroke = CGRect(x: row.midX - 20, y: row.midY - 6, width: 40, height: 12)
        // The screen shows pass 3, nothing of pass 1.
        let visible = screen(at: pass(3), height: pass(3).frame.maxY - pass(3).labelFrame.minY + 20)
        #expect(sheet.currentWritingTable(visible: visible, lastStroke: stroke)?.repetition == 3)
        #expect(sheet.tableAfter(visible: visible, lastStroke: stroke)?.repetition == 4)
    }

    @Test func withoutAStrokeTheMostVisibleTableIsCurrent() {
        // All of pass 2 and the top sliver of pass 3.
        let visible = CGRect(x: 0, y: pass(2).labelFrame.minY, width: sheet.paper.size.width,
                             height: pass(3).frame.minY + 10 - pass(2).labelFrame.minY)
        #expect(sheet.currentWritingTable(visible: visible, lastStroke: nil)?.repetition == 2)
    }

    @Test func nextCrossesThePageBreak() {
        let visible = screen(at: pass(3), height: pass(3).frame.maxY - pass(3).labelFrame.minY + 20)
        let next = sheet.tableAfter(visible: visible, lastStroke: nil)
        #expect(next?.repetition == 4)
        #expect(next?.page == 1)
    }

    @Test func onlyTheVorlageOnScreenGoesToTheFirstPassBelow() {
        let vorlage = sheet.tables.first { $0.isVorlage && $0.page == 1 }!
        let visible = CGRect(x: 0, y: vorlage.labelFrame.minY - 10, width: sheet.paper.size.width,
                             height: vorlage.frame.maxY - vorlage.labelFrame.minY + 12)
        #expect(sheet.currentWritingTable(visible: visible, lastStroke: nil) == nil)
        #expect(sheet.tableAfter(visible: visible, lastStroke: nil)?.repetition == 4)
    }

    @Test func theLastPassHasNothingAfterIt() {
        let visible = screen(at: pass(5), height: pass(5).frame.maxY - pass(5).labelFrame.minY + 20)
        #expect(sheet.tableAfter(visible: visible, lastStroke: nil) == nil)
        #expect(sheet.isOnLastTable(visible: visible, lastStroke: nil))
        let earlier = screen(at: pass(4), height: pass(4).frame.maxY - pass(4).labelFrame.minY + 20)
        #expect(!sheet.isOnLastTable(visible: earlier, lastStroke: nil))
    }

    @Test func theRevealRectIncludesTheLabel() {
        let rect = sheet.revealRect(for: pass(2))
        #expect(rect.minY == pass(2).labelFrame.minY)
        #expect(rect.maxY == pass(2).frame.maxY)
    }

    // MARK: Written

    /// A word-sized stroke in a cell.
    private func scrawl(in cell: CGRect) -> CGRect {
        CGRect(x: cell.minX + 10, y: cell.midY - 6, width: 50, height: 12)
    }

    @Test func aTableIsWrittenOnlyWhenEveryRowIs() {
        let table = pass(2)
        let two = table.rows.prefix(2).map { scrawl(in: $0.germanCell) }
        #expect(sheet.writtenRows(of: table, ink: two) == [0, 1])
        #expect(!sheet.isWritten(table, ink: two))
        let all = table.rows.map { scrawl(in: $0.germanCell) }
        #expect(sheet.isWritten(table, ink: all))
        // The same ink is nothing to the table below.
        #expect(!sheet.isWritten(pass(3), ink: all))
    }

    @Test func dotsAloneDoNotWriteARow() {
        let table = pass(1)
        var ink = table.rows.dropLast().map { scrawl(in: $0.germanCell) }
        let last = table.rows.last!.germanCell
        ink.append(CGRect(x: last.midX, y: last.midY, width: 3, height: 3))
        #expect(!sheet.isWritten(table, ink: ink))
    }

    @Test func handwrittenEnglishNeedsBothCells() {
        let blank = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: false)
        let table = blank.writingTables[0]
        let german = table.rows.map { scrawl(in: $0.germanCell) }
        #expect(!blank.isWritten(table, ink: german))
        let both = german + table.rows.map { scrawl(in: $0.englishCell) }
        #expect(blank.isWritten(table, ink: both))
    }

    @Test func theVorlageIsNeverWritten() {
        let vorlage = sheet.tables.first(where: \.isVorlage)!
        #expect(!sheet.isWritten(vorlage, ink: vorlage.rows.map { scrawl(in: $0.germanCell) }))
    }

    // MARK: Snapping

    @Test func aFlickDownSnapsToTheNextTable() {
        let now = screen(at: pass(1), height: 600)
        let proposed = now.offsetBy(dx: 0, dy: 90)
        let origin = sheet.snapOrigin(now: now, proposed: proposed, velocityY: 1.2)
        #expect(origin?.y == pass(2).labelFrame.minY - SchreibblattLayout.snapPadding)
    }

    @Test func aSlowDragSnapsToTheNearestTable() {
        let now = screen(at: pass(2), height: 600)
        // Let go a little past pass 2's top: back to it.
        let proposed = CGRect(x: 0, y: pass(2).labelFrame.minY + 30, width: now.width, height: now.height)
        let origin = sheet.snapOrigin(now: now, proposed: proposed, velocityY: 0)
        #expect(origin?.y == pass(2).labelFrame.minY - SchreibblattLayout.snapPadding)
    }

    @Test func aTableTallerThanTheScreenDoesNotSnap() {
        let now = CGRect(x: 0, y: 0, width: 300, height: 120)
        #expect(sheet.snapOrigin(now: now, proposed: now.offsetBy(dx: 0, dy: 50), velocityY: 1) == nil)
    }

    // MARK: Einzeln

    private let single = SchreibblattLayout(
        words: Self.words, repetitions: 5, prefillEnglish: true,
        paper: SchreibblattFormat(arrangement: .single).paper(wordCount: 5, repetitions: 5))

    @Test func einzelnIsOneVorlageAndOneTableToAPage() {
        #expect(single.pageCount == 5)
        for page in 0..<single.pageCount {
            let tables = single.tables(onPage: page)
            #expect(tables.count == 2)
            #expect(tables.first?.isVorlage == true)
            #expect(tables.last?.repetition == page + 1)
            #expect(tables.allSatisfy { single.pageRect(page).contains($0.frame) })
        }
        // Rows as words, and the next page far below anything a screen shows.
        #expect(single.writingTables[0].rows.count == 5)
        #expect(single.paper.pageGap >= SchreibblattLayout.Paper.singleMinimumGap)
    }

    @Test func einzelnBesidePutsTheVorlageOnTheLeft() {
        let beside = SchreibblattLayout(
            words: Self.words, repetitions: 3, prefillEnglish: true,
            paper: SchreibblattFormat(arrangement: .singleBeside).paper(wordCount: 5, repetitions: 3))
        #expect(beside.pageCount == 3)
        let tables = beside.tables(onPage: 1)
        #expect(tables.count == 2)
        #expect(tables[0].isVorlage && tables[1].repetition == 2)
        #expect(tables[0].frame.maxX < tables[1].frame.minX)
        #expect(tables[0].frame.minY == tables[1].frame.minY)
        // A table as wide as on paper, so a row writes the same.
        #expect(abs(tables[1].frame.width - SchreibblattLayout.Paper.a4.tableWidth) < 0.01)
    }

    @Test func einzelnIsScreenOnly() {
        #expect(SchreibblattArrangement.single.isScreenOnly)
        #expect(!SchreibblattArrangement.single.isEndless)
        #expect(SchreibblattFormat(arrangement: .singleBeside).title == "Einzeln · Nebeneinander")
    }

    @Test func einzelnSnapsPageToPage() {
        let page1 = single.pageRect(1)
        let size = CGSize(width: 700, height: 900)
        let now = CGRect(origin: single.centred(page1, in: size, x: 0), size: size)
        // A flick down goes to the next page, in the middle of the screen.
        let next = single.singleSnapOrigin(now: now, proposed: now.offsetBy(dx: 0, dy: 400), velocityY: 1)
        #expect(next == single.centred(single.pageRect(2), in: size, x: now.minX))
        // A flick up, to the one before.
        let back = single.singleSnapOrigin(now: now, proposed: now.offsetBy(dx: 0, dy: -400), velocityY: -1)
        #expect(back == single.centred(single.pageRect(0), in: size, x: now.minX))
        // A slow drag that stays near: back to the same page.
        let stay = single.singleSnapOrigin(now: now, proposed: now.offsetBy(dx: 0, dy: 200), velocityY: 0)
        #expect(stay == single.centred(page1, in: size, x: now.minX))
        #expect(single.shownPage(visible: now) == 1)
    }

    @Test func einzelnZoomedInScrollsWithinThePage() {
        let page = single.pageRect(2)
        let now = CGRect(x: 0, y: page.minY + 10, width: 300, height: 200)
        let origin = single.singleSnapOrigin(now: now, proposed: now.offsetBy(dx: 0, dy: 60), velocityY: 0.1)
        #expect(origin?.y == now.minY + 60)
        // At the page's bottom edge a flick goes on to the next page's top.
        let bottom = CGRect(x: 0, y: page.maxY + SchreibblattLayout.snapPadding - 200, width: 300, height: 200)
        let on = single.singleSnapOrigin(now: bottom, proposed: bottom.offsetBy(dx: 0, dy: 80), velocityY: 1)
        #expect(on?.y == single.pageRect(3).minY - SchreibblattLayout.snapPadding)
    }
}

