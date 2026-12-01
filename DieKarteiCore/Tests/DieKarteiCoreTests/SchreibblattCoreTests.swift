import Foundation
import Testing
@testable import DieKarteiCore

/// The Schreibblatt pieces Android shares with iOS: the sheet's facts and its record, the printed
/// page without Core Graphics, the checkpoint's words, and a mixed session split back per deck.
@MainActor
@Suite("Schreibblatt core")
struct SchreibblattCoreTests {
    nonisolated static let words = [
        SchreibblattWord(german: "die Gabel", english: "the fork"),
        SchreibblattWord(german: "der Löffel", english: "the spoon"),
        SchreibblattWord(german: "das Messer", english: "the knife"),
    ]

    static func sheet(_ words: [SchreibblattWord] = words, repetitions: Int = 5,
                      landscape: Bool = false) throws -> SchreibblattSheetRecord {
        var sheet = SchreibblattSheetRecord(id: UUID(), createdAt: Date(timeIntervalSinceReferenceDate: 0))
        sheet.title = SchreibblattSheetCodes.defaultTitle(for: words)
        sheet.repetitions = repetitions
        sheet.paperRaw = SchreibblattSheetCodes.paperRaw(for: landscape ? .landscape : .portrait)
        sheet.wordsData = try JSONEncoder().encode(words)
        sheet.sourceDeckIDsData = try JSONEncoder().encode([UUID()])
        return sheet
    }

    @Test("A record reads as a sheet: words, title, layout, summary, and back through its payload")
    func recordFacts() throws {
        let sheet = try Self.sheet()
        #expect(sheet.title == "Gabel +2")
        #expect(sheet.words == Self.words)
        #expect(sheet.writtenWords.count == 3)
        #expect(sheet.summary == "3 Wörter · 5×")
        #expect(sheet.canExport)
        #expect(sheet.layout.pageCount == SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true).pageCount)
        #expect(sheet.sourceDeckIDs.count == 1)
        #expect(!sheet.isPart && !sheet.isFinished)

        // The words travel as parsed JSON, so their bytes may come back re-ordered: compare payloads.
        let back = SchreibblattSheetRecord(payload: sheet.payload)
        #expect(back.payload == sheet.payload)
        #expect(back.words == Self.words)
        #expect(back.layout == sheet.layout)

        let turned = try Self.sheet(landscape: true)
        #expect(turned.format.orientation == .landscape)
        #expect(turned.layout.paper == .a4Landscape)
    }

    @Test("Finished sheets count each word once per sheet, only what was on the page")
    func writtenCounts() throws {
        var done = try Self.sheet()
        done.finishedAt = Date()
        let open = try Self.sheet()
        let counts = SchreibblattSheetCodes.writtenCounts([done, done, open])
        #expect(counts[Self.words[0].id] == 2)
        #expect(counts.count == 3)
    }

    // MARK: Printing

    /// Records what is drawn; text is 6 points a character wide at 13 points.
    final class Recorder: SchreibblattPageCanvas {
        var fills: [CGRect] = []
        var lines: [(CGPoint, CGPoint)] = []
        var boxes: [CGRect] = []
        var texts: [(String, CGPoint, CGFloat)] = []

        func fill(_ rect: CGRect, colour: SchreibblattRGB) { fills.append(rect) }
        func strokeLine(from: CGPoint, to: CGPoint, width: CGFloat, colour: SchreibblattRGB) { lines.append((from, to)) }
        func strokeRect(_ rect: CGRect, width: CGFloat, colour: SchreibblattRGB) { boxes.append(rect) }
        func text(_ string: String, at baseline: CGPoint, size: CGFloat, colour: SchreibblattRGB) {
            texts.append((string, baseline, size))
        }
        func measure(_ string: String, size: CGFloat) -> CGFloat { CGFloat(string.count) * 6 * size / 13 }
    }

    @Test("A printed page: paper, title and page number, every table on it, words page-local")
    func printsAPage() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 12, prefillEnglish: true)
        #expect(layout.pageCount >= 2)
        let page = 1
        let canvas = Recorder()
        SchreibblattPrint.draw(layout, page: page, on: canvas, title: "Besteck", lines: false)

        #expect(canvas.fills.first == CGRect(origin: .zero, size: layout.paper.size))
        let tables = layout.tables(onPage: page)
        #expect(canvas.boxes.count == tables.count)
        // Page-local: every table box sits inside the page.
        #expect(canvas.boxes.allSatisfy { $0.minY >= 0 && $0.maxY <= layout.paper.size.height })
        #expect(canvas.texts.first?.0 == "Besteck")
        #expect(canvas.texts.contains { $0.0 == "2 / \(layout.pageCount)" })
        // The Vorlage prints both columns; a writing table only the English.
        #expect(canvas.texts.filter { $0.0 == "die Gabel" }.count == 1)
        #expect(canvas.texts.filter { $0.0 == "the fork" }.count == tables.count)
        // Rules between rows, plus one divider per table.
        #expect(canvas.lines.count == tables.count * (Self.words.count - 1) + tables.count)
    }

    @Test("Notebook lines rule the page; the tables keep a white ground over them")
    func notebookLines() {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true)
        let ys = layout.notebookLineYs(page: 0)
        #expect(!ys.isEmpty)
        #expect(ys == ys.sorted())
        let canvas = Recorder()
        SchreibblattPrint.draw(layout, page: 0, on: canvas, title: nil, lines: true)
        #expect(canvas.fills.count == 1 + layout.tables(onPage: 0).count)
        #expect(canvas.lines.count >= ys.count)
    }

    @Test("Text shrinks to fit its cell, then is cut with an ellipsis")
    func fitsText() {
        let measure = { (s: String, size: CGFloat) in CGFloat(s.count) * 6 * size / 13 }
        #expect(SchreibblattPrint.fit("Gabel", width: 100, size: 13, measure: measure).size == 13)
        let shrunk = SchreibblattPrint.fit(String(repeating: "x", count: 20), width: 100, size: 13, measure: measure)
        #expect(shrunk.size < 13 && shrunk.size >= 7)
        #expect(shrunk.width <= 100)
        let cut = SchreibblattPrint.fit(String(repeating: "x", count: 80), width: 100, size: 13, measure: measure)
        #expect(cut.size == 7)
        #expect(cut.text.hasSuffix("…"))
        #expect(cut.width <= 100)
        #expect(SchreibblattTextFit.englishColumnWidth(longestEnglish: 40, prefillEnglish: false) == 76)
        #expect(SchreibblattRGB(red: 1, green: 0, blue: 0).argb == Int(0xFFFF0000))
    }

    // MARK: Checkpoint and finish

    @Test("The checkpoint's heading: a sheet on its own, a part, the whole set, back from the cards")
    func checkpointSummary() {
        let single = SchreibblattParts.checkpointSummary(isPart: false, partLabel: "", sheetWords: 4, parts: [], practised: false)
        #expect(single == .init(title: "Fertig", subtitle: "4 words written", progress: nil))
        let parts: [SchreibblattParts.PartWords] = [.init(words: 10, isFinished: true), .init(words: 9, isFinished: false)]
        let part = SchreibblattParts.checkpointSummary(isPart: true, partLabel: "Teil 1 von 2", sheetWords: 10,
                                                       parts: parts, practised: false)
        #expect(part.title == "Teil 1 von 2 geschafft")
        #expect(part.subtitle == "10 of 19 words written · 1 of 2 parts")
        #expect(part.progress == 0.5)
        let all = SchreibblattParts.checkpointSummary(isPart: true, partLabel: "Teil 2 von 2", sheetWords: 9,
                                                      parts: parts.map { .init(words: $0.words, isFinished: true) },
                                                      practised: false)
        #expect(all.title == "Alle Teile geschafft")
        #expect(SchreibblattParts.checkpointSummary(isPart: true, partLabel: "", sheetWords: 9, parts: parts,
                                                    practised: true).title == "Karten geübt")
        let finish = SchreibblattParts.finishSummary(isPart: true, words: 19, parts: 2, repetitions: 5)
        #expect(finish.title == "Alle Teile geschafft!")
        #expect(finish.subtitle == "19 words in 2 parts, each written 5 times")
        #expect(SchreibblattParts.finishSummary(isPart: false, words: 1, parts: 1, repetitions: 1).subtitle
                == "1 word, each written once")
    }

    // MARK: A mixed session, per deck

    @Test("A mixed session is split per deck: plain marks, SRS lapses, places in each deck")
    func deckMixShares() {
        let deckA = UUID(), deckB = UUID()
        let cards = (0..<5).map { _ in UUID() }
        // Cards 0, 1, 2 from A (in that deck's order 2, 0, 1); 3 from B; 4 from a holder deck.
        let deckOf: [Int: UUID] = [0: deckA, 1: deckA, 2: deckA, 3: deckB]
        let positions: [UUID: [UUID: Int]] = [
            deckA: [cards[2]: 0, cards[0]: 1, cards[1]: 2],
            deckB: [cards[3]: 0],
        ]
        let plain = DeckMixCredit.shares(
            studied: Set(0..<5), missed: [1, 3], knew: [0: true, 1: false, 2: true, 3: false, 4: true],
            isSRS: false, cardIDs: cards, deckOf: { deckOf[$0] }, positions: { positions[$0] ?? [:] })
        let a = plain.first { $0.deckID == deckA }
        let b = plain.first { $0.deckID == deckB }
        #expect(plain.count == 2)
        #expect(a == .init(deckID: deckA, correct: 2, total: 3, missedPositions: [2]))
        #expect(b == .init(deckID: deckB, correct: 0, total: 1, missedPositions: [0]))

        let srs = DeckMixCredit.shares(
            studied: [0, 2], missed: [2], knew: [:], isSRS: true, cardIDs: cards,
            deckOf: { deckOf[$0] }, positions: { positions[$0] ?? [:] })
        #expect(srs == [.init(deckID: deckA, correct: 1, total: 2, missedPositions: [0])])
    }
}
