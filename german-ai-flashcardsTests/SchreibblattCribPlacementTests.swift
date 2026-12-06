//
//  SchreibblattCribPlacementTests.swift
//  german-ai-flashcardsTests
//
//  The Spickzettel's default place (`SchreibblattCribPlacement`, docs/SCHREIBBLATT.md ▸ Spickzettel):
//  free space that covers no table when there is any at the current fit, else the corner covering
//  the fewest rows and least ink. A crib the learner dragged keeps its place (the view's job).
//

import CoreGraphics
import Foundation
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct SchreibblattCribPlacementTests {

    typealias Placement = SchreibblattCribPlacement

    static let words: [SchreibblattWord] = [
        .init(german: "das Haus", english: "the house"),
        .init(german: "der Hund", english: "the dog"),
        .init(german: "die Stadt", english: "the city"),
        .init(german: "das Buch", english: "the book"),
        .init(german: "der Löffel", english: "the spoon"),
    ]

    /// A crib with a picture (310 wide, title + picture + five words).
    static let panel = CGSize(width: 310, height: 300)

    private func table(_ frame: CGRect, rows: Int = 5, vorlage: Bool = false) -> Placement.Table {
        let h = frame.height / CGFloat(rows)
        return .init(frame: frame,
                     rows: (0..<rows).map { CGRect(x: frame.minX, y: frame.minY + h * CGFloat($0), width: frame.width, height: h) },
                     isVorlage: vorlage)
    }

    /// The layout's tables on a screen at `zoom`, scrolled to the top, as the view maps them.
    private func onScreen(_ layout: SchreibblattLayout, zoom: CGFloat, offset: CGPoint = .zero) -> [Placement.Table] {
        let viewport = PencilBoard.Viewport(offset: offset, zoom: zoom, size: .zero)
        return layout.tables.map { t in
            .init(frame: viewport.onScreen(t.frame.union(t.labelFrame)), rows: t.rows.map { viewport.onScreen($0.frame) },
                  isVorlage: t.isVorlage)
        }
    }

    @Test func topRightWhenItIsFree() {
        let area = CGSize(width: 800, height: 1000)
        // One table at the left: the top right is free.
        let origin = Placement.origin(panel: Self.panel, area: area, margin: 12,
                                      tables: [table(CGRect(x: 20, y: 100, width: 300, height: 200))], ink: [])
        #expect(origin == CGPoint(x: 800 - 12 - 310, y: 12))
    }

    @Test func freeSpaceBelowATableBeatsCoveringIt() {
        let area = CGSize(width: 800, height: 1000)
        let wide = table(CGRect(x: 40, y: 60, width: 720, height: 300))
        let origin = Placement.origin(panel: Self.panel, area: area, margin: 12, tables: [wide], ink: [])
        let r = CGRect(origin: origin, size: Self.panel)
        #expect(!r.intersects(wide.frame))
        // As near the top right as it can be: right edge, just under the table.
        #expect(origin == CGPoint(x: 800 - 12 - 310, y: 360 + Placement.gap))
    }

    @Test func noFreeSpaceTakesTheCornerOverTheVorlageNotTheRowsToWrite() {
        // An upright page fitted to its width: tables across, top to bottom, nothing free.
        let area = CGSize(width: 750, height: 1100)
        let vorlage = table(CGRect(x: 50, y: 100, width: 650, height: 200), vorlage: true)
        let first = table(CGRect(x: 50, y: 330, width: 650, height: 200))
        let second = table(CGRect(x: 50, y: 560, width: 650, height: 200))
        let third = table(CGRect(x: 50, y: 790, width: 650, height: 200))
        let ink = [CGRect(x: 230, y: 340, width: 150, height: 20), CGRect(x: 230, y: 380, width: 150, height: 20)]
        let origin = Placement.origin(panel: Self.panel, area: area, margin: 12,
                                      tables: [vorlage, first, second, third], ink: ink)
        // Top right: the Vorlage's German (the crib shows the same words), not table 3's rows.
        #expect(origin == CGPoint(x: 750 - 12 - 310, y: 12))
    }

    @Test func noFreeSpaceAvoidsTheCornerWithInk() {
        let area = CGSize(width: 700, height: 700)
        // Four writing tables filling the screen; ink only in the top right one.
        let tables = [CGRect(x: 0, y: 0, width: 350, height: 350), CGRect(x: 350, y: 0, width: 350, height: 350),
                      CGRect(x: 0, y: 350, width: 350, height: 350), CGRect(x: 350, y: 350, width: 350, height: 350)]
            .map { table($0) }
        let ink = [CGRect(x: 420, y: 20, width: 200, height: 30)]
        let origin = Placement.origin(panel: Self.panel, area: area, margin: 12, tables: tables, ink: ink)
        #expect(origin != CGPoint(x: 700 - 12 - 310, y: 12))
        // Bottom right is next in line and covers no ink.
        #expect(origin == CGPoint(x: 700 - 12 - 310, y: 700 - 12 - 300))
    }

    @Test func landscapeTwoByTwoNeverCoversTableOnesInk() throws {
        // Querformat, two by two, on an iPad Pro 13 upright in full screen (962 × 1310 pt of canvas
        // beside the dock), the page fitted to its width: the old top-right spot covered table 1.
        let paper = SchreibblattFormat(orientation: .landscape).paper(wordCount: 5, repetitions: 5)
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true, paper: paper)
        let area = CGSize(width: 962, height: 1310)
        let zoom = area.width / paper.size.width
        let tables = onScreen(layout, zoom: zoom)
        let first = try #require(layout.writingTable(pass: 1))
        let viewport = PencilBoard.Viewport(offset: .zero, zoom: zoom, size: area)
        let ink = [first.rows[0].germanCell, first.rows[1].germanCell].map { viewport.onScreen($0.insetBy(dx: 10, dy: 6)) }
        let origin = Placement.origin(panel: Self.panel, area: area, margin: 12, tables: tables, ink: ink)
        let r = CGRect(origin: origin, size: Self.panel)
        #expect(!ink.contains { $0.intersects(r) })
        #expect(!viewport.onScreen(first.frame).intersects(r))
        // There is free paper at this fit, so it covers no table at all.
        #expect(!tables.contains { $0.frame.intersects(r) })
        #expect(r.minX >= 12 && r.maxX <= area.width - 12 && r.minY >= 12 && r.maxY <= area.height - 12)
    }

    @Test func aPanelBiggerThanTheScreenStaysAtTheMargin() {
        let origin = Placement.origin(panel: CGSize(width: 900, height: 900), area: CGSize(width: 400, height: 400),
                                      margin: 12, tables: [], ink: [])
        #expect(origin == CGPoint(x: 12, y: 12))
    }
}
