import Foundation
import Testing
@testable import DieKarteiCore

/// Schreibblatt ▸ Abruf: the Vorlage's German blank (`SchreibblattLayout.hideGerman`), the learner's
/// own marks (`SchreibblattRecallMarks`) and their misses in Braucht Übung (`SchreibblattRecall`,
/// `SchreibblattPractice.Reason.recallMisses`). docs/SCHREIBBLATT.md ▸ Abruf.
@MainActor
@Suite struct SchreibblattRecallTests {
    static let words = [
        SchreibblattWord(german: "das Haus", english: "the house"),
        SchreibblattWord(german: "der Hund", english: "the dog"),
        SchreibblattWord(german: "die Straße", english: "the street"),
    ]

    @Test func anAbrufSheetPrintsNoGermanAnywhere() {
        let recall = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true, hideGerman: true)
        let plain = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true)
        #expect(recall.tables.flatMap(\.rows).allSatisfy { !$0.showsGerman })
        #expect(recall.tables.filter(\.isVorlage).flatMap(\.rows).allSatisfy { $0.showsEnglish })
        #expect(plain.tables.filter(\.isVorlage).flatMap(\.rows).allSatisfy { $0.showsGerman })
        // Same geometry: only what is printed differs, so ink sits on the same rules.
        #expect(recall.tables.map(\.frame) == plain.tables.map(\.frame))
        #expect(recall.pageCount == plain.pageCount)
    }

    @Test func theKnobIsFrozenOnTheRecord() throws {
        var sheet = SchreibblattSheetRecord(id: UUID(), createdAt: Date(timeIntervalSinceReferenceDate: 0))
        sheet.wordsData = try JSONEncoder().encode(Self.words)
        // Off: nothing new in the payload, so older sheets and goldens read the same.
        #expect(sheet.payload["hideGerman"] == nil && sheet.payload["recallMarksData"] == nil)
        #expect(!sheet.layout.hideGerman)
        sheet.hideGerman = true
        var marks = SchreibblattRecallMarks()
        marks.set(false, table: 2, row: 1)
        sheet.recallMarksData = marks.encoded
        let back = SchreibblattSheetRecord(payload: sheet.payload)
        #expect(back.hideGerman && back.layout.hideGerman)
        #expect(back.recallMarks == marks)
        #expect(back.payload == sheet.payload)
    }

    @Test func marksCountMissesPerWordOverTables() {
        var marks = SchreibblattRecallMarks()
        marks.set(true, table: 1, row: 0)
        marks.set(false, table: 1, row: 2)
        marks.set(false, table: 2, row: 2)
        marks.set(false, table: SchreibblattRecallMarks.paperTable, row: 1)
        #expect(marks.missesByRow == [2: 2, 1: 1])
        #expect(marks.checkedCount(table: 1) == 2)
        marks.set(nil, table: 2, row: 2)
        #expect(marks.missesByRow == [2: 1, 1: 1])
        #expect(SchreibblattRecallMarks.decode(marks.encoded) == marks)
        #expect(SchreibblattRecallMarks().encoded == nil)
        #expect(SchreibblattRecallMarks.decode(nil).isEmpty)
    }

    @Test func missesRankWordsInBrauchtUebung() {
        let day = Date(timeIntervalSinceReferenceDate: 817_000_000)
        var a = SchreibblattRecallMarks()
        a.set(false, table: 1, row: 2)
        var b = SchreibblattRecallMarks()
        b.set(false, table: 1, row: 2)
        b.set(true, table: 1, row: 0)
        let stats = SchreibblattRecall.missStats(sheets: [(Self.words, a, day), (Self.words, b, day.addingTimeInterval(60))])
        #expect(stats.count == 1)
        #expect(stats.first?.key == SchreibblattPractice.joinKey("die Straße") && stats.first?.timesMissed == 2)
        #expect(stats.first?.lastMissedAt == day.addingTimeInterval(60))

        func card(_ german: String) -> SchreibblattPractice.CardFacts {
            SchreibblattPractice.CardFacts(id: UUID(), german: german, english: "", deckID: UUID(), deckTitle: "D",
                                           deckCreatedAt: day, sortOrder: 0, lapses: 0, repetitions: 0, interval: 0,
                                           lastReviewWasCorrect: nil, lastReviewedAt: nil, nextReviewDate: nil)
        }
        let ranked = SchreibblattPractice.ordered(
            SchreibblattPractice.candidates(cards: [card("das Haus"), card("die Straße")], recallStats: stats, now: day),
            by: .uebung)
        #expect(ranked.first?.word.german == "die Straße")
        #expect(ranked.first?.reasons == [.recallMisses(2)])
        #expect(ranked.first?.detail == "missed on recall sheets 2×")
    }

    // MARK: - The Lösung table

    static let five = [
        SchreibblattWord(german: "das Haus", english: "the house"),
        SchreibblattWord(german: "der Hund", english: "the dog"),
        SchreibblattWord(german: "die Stadt", english: "the city"),
        SchreibblattWord(german: "das Buch", english: "the book"),
        SchreibblattWord(german: "der Löffel", english: "the spoon"),
    ]

    @Test func eachPassAfterTheFirstComesInItsOwnOrder() {
        let orders = SchreibblattRecall.passOrders(wordCount: 5, passes: 4, seed: 7)
        #expect(orders.count == 4)
        #expect(orders[0] == [0, 1, 2, 3, 4])
        for order in orders { #expect(order.sorted() == [0, 1, 2, 3, 4]) }
        for pass in 1..<orders.count { #expect(orders[pass] != orders[pass - 1]) }
        // Frozen: the same seed lays out the same sheet, every time and on every platform.
        #expect(SchreibblattRecall.passOrders(wordCount: 5, passes: 4, seed: 7) == orders)
        #expect(SchreibblattRecall.passOrders(wordCount: 5, passes: 4, seed: 8) != orders)
        // Two words can only swap; one word has one order.
        let two = SchreibblattRecall.passOrders(wordCount: 2, passes: 3, seed: 1)
        #expect(two == [[0, 1], [1, 0], [0, 1]])
        #expect(SchreibblattRecall.passOrders(wordCount: 1, passes: 3, seed: 1) == [[0], [0], [0]])
        #expect(SchreibblattRecall.passOrders(wordCount: 0, passes: 3, seed: 1).isEmpty)
        // Pinned, so a change to the generator (which would move every written sheet's rows) fails here.
        #expect(orders == [[0, 1, 2, 3, 4], [4, 1, 3, 0, 2], [2, 0, 3, 1, 4], [2, 4, 3, 1, 0]])
    }

    @Test func theLoesungTableHasNoVorlageAndFourColumns() {
        let layout = SchreibblattLayout(words: Self.five, repetitions: 3, prefillEnglish: false,
                                        hideGerman: true, recallSeed: 7)
        #expect(layout.isRecallTable)
        #expect(layout.tables.count == 3 && layout.tables.allSatisfy { !$0.isVorlage && $0.isRecall })
        // Three passes of five fit one A4 page, as in the design.
        #expect(layout.pageCount == 1)
        #expect(layout.prefillEnglish, "the English is what the German is recalled from")
        let orders = SchreibblattRecall.passOrders(wordCount: 5, passes: 3, seed: 7)
        for table in layout.tables {
            let pass = table.repetition ?? 0
            #expect(table.label == "\(pass) · Durchgang \(pass) von 3")
            #expect(table.note == (pass == 1 ? nil : "neue Reihenfolge · new order"))
            #expect(table.rows.map { $0.word } == orders[pass - 1])
            let header = try! #require(table.columnHeader)
            #expect(header.minY == table.frame.minY && table.rows.first?.frame.minY == header.maxY)
            #expect(table.strip?.minY == table.frame.maxY)
            for row in table.rows {
                #expect(row.showsEnglish && !row.showsGerman)
                #expect(row.english == Self.five[row.word].english && row.german == Self.five[row.word].german)
                let solution = try! #require(row.solutionCell)
                let marks = try! #require(row.marksCell)
                // English | German | Lösung | marks: side by side, filling the row.
                #expect(row.englishCell.maxX == row.germanCell.minX)
                #expect(row.germanCell.maxX == solution.minX && solution.maxX == marks.minX)
                #expect(marks.maxX == row.frame.maxX && row.englishCell.minX == row.frame.minX)
                #expect(row.germanCell.width > solution.width, "the German, written by hand, gets the most room")
            }
        }
    }

    @Test func aPointInAShuffledRowNamesItsWord() {
        let layout = SchreibblattLayout(words: Self.five, repetitions: 2, prefillEnglish: true,
                                        hideGerman: true, recallSeed: 7)
        let table = layout.tables[1]
        let row = table.rows[0]
        let cell = layout.cell(at: CGPoint(x: row.germanCell.midX, y: row.germanCell.midY))
        #expect(cell == SchreibblattLayout.Cell(table: table.id, row: 0, word: row.word))
        // The column headings are not a row.
        let header = table.columnHeader!
        #expect(layout.cell(at: CGPoint(x: header.midX, y: header.midY)) == nil)
    }

    @Test func olderAbrufSheetsKeepTheirBlankVorlage() {
        // Seed 0: made before the Lösung table. Byte for byte the old layout, so its ink stays put.
        let old = SchreibblattLayout(words: Self.five, repetitions: 3, prefillEnglish: true, hideGerman: true)
        let seeded = SchreibblattLayout(words: Self.five, repetitions: 3, prefillEnglish: true, hideGerman: true,
                                        recallSeed: 0)
        #expect(old == seeded && !old.isRecallTable)
        #expect(old.tables.contains { $0.isVorlage })
        #expect(old.tables.allSatisfy { $0.solutionDividerX == nil && $0.columnHeader == nil })
        // A seed on a copying sheet changes nothing.
        let copying = SchreibblattLayout(words: Self.five, repetitions: 3, prefillEnglish: true)
        #expect(SchreibblattLayout(words: Self.five, repetitions: 3, prefillEnglish: true, recallSeed: 7) == copying)
    }

    @Test func theSeedIsFrozenOnTheRecordAndLeftOutWhenZero() throws {
        var sheet = SchreibblattSheetRecord(id: UUID(), createdAt: Date(timeIntervalSinceReferenceDate: 0))
        sheet.wordsData = try JSONEncoder().encode(Self.five)
        sheet.hideGerman = true
        #expect(sheet.payload["recallSeed"] == nil)
        #expect(!sheet.isRecallTable && sheet.layout.tables.contains { $0.isVorlage })
        sheet.recallSeed = 7
        let back = SchreibblattSheetRecord(payload: sheet.payload)
        #expect(back.recallSeed == 7 && back.isRecallTable)
        #expect(back.layout == sheet.layout && back.layout.isRecallTable)
        #expect(back.payload == sheet.payload)
        // The words on the page and the paper follow the format's recall paper.
        #expect(back.writtenWords.count == 5 && !back.paper.hasVorlage)
    }

    @Test func everyFormatLaysOutALoesungTable() {
        for arrangement in SchreibblattArrangement.allCases {
            for orientation in SchreibblattOrientation.allCases {
                let format = SchreibblattFormat(orientation: orientation, arrangement: arrangement)
                let paper = format.paper(wordCount: 5, repetitions: 4, recall: true)
                let layout = SchreibblattLayout(words: Self.five, repetitions: 4, prefillEnglish: true,
                                                paper: paper, hideGerman: true, recallSeed: 3)
                #expect(layout.writingTables.count == 4, "\(format.title)")
                #expect(layout.tables.allSatisfy { !$0.isVorlage })
                // Every table, its strip included, stays on its page.
                for table in layout.tables {
                    let page = layout.pageRect(table.page)
                    #expect(page.contains(table.labelFrame.union(table.frame).union(table.strip ?? table.frame)),
                            "\(format.title): table \(table.id) runs off its page")
                }
            }
        }
        // The largest selection the picker allows fits one Lösung table on a page.
        let rows = SchreibblattLayout.maxWordCount()
        #expect(SchreibblattLayout.maxWordCount(paper: SchreibblattLayout.Paper.a4.recall) >= rows)
    }

    @Test func peekingBeforeWritingCountsAsAMiss() throws {
        var marks = SchreibblattRecallMarks()
        marks.peek(table: 1, row: 3, written: false)
        #expect(marks.isShown(table: 1, row: 3) && !marks.isShown(table: 1, row: 2))
        #expect(marks.mark(table: 1, row: 3) == false)
        // After writing it, a peek only shows the Lösung.
        marks.peek(table: 1, row: 1, written: true)
        #expect(marks.mark(table: 1, row: 1) == nil && marks.isShown(table: 1, row: 1))
        // The learner can still change the pre-mark.
        marks.set(true, table: 1, row: 3)
        marks.peek(table: 1, row: 3, written: false)
        #expect(marks.mark(table: 1, row: 3) == true)

        marks.setShown(true, table: 2)
        #expect(marks.isShown(table: 2) && marks.isShown(table: 2, row: 4))
        marks.markRestRight(table: 2, rows: [0, 1, 2])
        marks.set(false, table: 2, row: 4)
        marks.markRestRight(table: 2, rows: [0, 1, 2, 3, 4])
        #expect(marks.mark(table: 2, row: 4) == false && marks.mark(table: 2, row: 3) == true)
        #expect(marks.checkedCount(table: 2) == 5)
        marks.setShown(false, table: 2)
        #expect(!marks.isShown(table: 2) && marks.mark(table: 2, row: 0) == true)

        // Round trip; and the marks of an older sheet (no uncovered tables) still read.
        #expect(SchreibblattRecallMarks.decode(marks.encoded) == marks)
        let older = try #require(#"{"marks":{"1:2":false}}"#.data(using: .utf8))
        let read = SchreibblattRecallMarks.decode(older)
        #expect(read.mark(table: 1, row: 2) == false && read.shownTables == nil && !read.isShown(table: 1))
        var shownOnly = SchreibblattRecallMarks()
        shownOnly.setShown(true, table: 1)
        #expect(shownOnly.encoded != nil, "an uncovered table with no marks yet is kept")
        shownOnly.setShown(false, table: 1)
        #expect(shownOnly.encoded == nil)
    }

    @Test func theLineUnderATableSaysWhatIsLeft() {
        #expect(SchreibblattRecall.status(rows: 5, written: 0, shown: false, right: 0, wrong: 0)
                == .init(text: "Write all 5, then show the answers.", action: .reveal(prominent: false)))
        #expect(SchreibblattRecall.status(rows: 5, written: 4, shown: false, right: 0, wrong: 0)
                == .init(text: "4 of 5 written", action: .reveal(prominent: true)))
        #expect(SchreibblattRecall.status(rows: 5, written: 5, shown: true, right: 3, wrong: 1)
                == .init(text: "3 ✓ · 1 ✗ · 1 open. A ✗ goes to Braucht Übung.", action: .restRight))
        #expect(SchreibblattRecall.status(rows: 5, written: 5, shown: true, right: 4, wrong: 1)
                == .init(text: "4 ✓ · 1 ✗. A ✗ goes to Braucht Übung.", action: nil))
    }

    @Test func theCheckpointGridNamesTheMisses() {
        var marks = SchreibblattRecallMarks()
        for pass in 1...3 { for row in 0..<5 { marks.set(true, table: pass, row: row) } }
        marks.set(false, table: 1, row: 2)
        marks.set(false, table: 1, row: 4)
        marks.set(false, table: 2, row: 4)
        marks.set(nil, table: 3, row: 0)
        let summary = SchreibblattRecall.summary(words: Self.five, marks: marks, passes: 3)
        #expect(summary.columns == [1, 2, 3])
        #expect(summary.words[2].marks == [false, true, true])
        #expect(summary.words[0].marks == [true, true, nil])
        #expect(summary.missed.map { $0.word.german } == ["der Löffel", "die Stadt"])
        #expect(summary.unmarked == 1)
        #expect(summary.brauchtUebung == "2 words go to Braucht Übung: der Löffel (missed 2×) and die Stadt (1×).")
        #expect(summary.whereToFind.contains("Neues Blatt ▸ Wörter wählen ▸ Braucht Übung"))

        // Checked on paper: one column.
        var paper = SchreibblattRecallMarks()
        paper.set(false, table: SchreibblattRecallMarks.paperTable, row: 1)
        let onPaper = SchreibblattRecall.summary(words: Self.five, marks: paper, passes: 3)
        #expect(onPaper.columns == [0] && SchreibblattRecall.Summary.title(column: 0) == "Papier")
        #expect(onPaper.brauchtUebung == "1 word goes to Braucht Übung: der Hund (missed 1×).")
        #expect(SchreibblattRecall.summary(words: Self.five, marks: .init(), passes: 2).brauchtUebung
                == "No misses, so nothing goes to Braucht Übung.")

        #expect(SchreibblattRecall.checkpointSubtitle(words: 5, passes: 3, shuffled: true)
                == "5 words, 3 passes, marked by you. Each pass in a new order.")
        #expect(SchreibblattRecall.retryTitle("Stadt") == "Nochmal: Stadt")
        #expect(SchreibblattRecall.retryTitle("Nochmal: Stadt") == "Nochmal: Stadt")
    }
}
