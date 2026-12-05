//
//  SchreibblattLayout.swift
//  german-ai-flashcards
//
//  Where everything on a writing sheet sits. One Vorlage table with both columns printed, then a
//  blank writing table per repetition: the teacher's "five tables of five", with the German given
//  because the drill is copying, not recall.
//
//  This is the one set of numbers behind both the Apple Pencil canvas and the printed PDF.
//  `SchreibblattRenderer` is handed a `CGContext` by each of them and draws from these rects, so
//  the screen and the paper cannot drift apart. Keeping that promise is why this type is pure:
//  CoreGraphics + Foundation, no ambient scale, no `UIFont`, no `@Environment`, no `ThisDevice`.
//  Like `OCRTableLayout`, it therefore also runs on a Mac and under test.
//
//  Two conventions worth knowing before reading on:
//
//  * **Sheet space.** Every rect here is measured from the top-left of a single continuous space
//    holding all the pages stacked with `pageGap` between them, +y down. That is the canvas's
//    content space directly; the PDF writer subtracts `pageOrigin(_:)` per page and the gap
//    vanishes on paper. The gap is nonzero for *both*, so there is only ever one set of numbers.
//  * **Nothing is measured.** A cell is a rect; fitting text into it is the renderer's job. That
//    is what keeps Core Text out of here.
//
//  See docs/SCHREIBBLATT.md.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// One word pair on a sheet. A snapshot, not a card: a sheet freezes its words so that editing or
/// deleting the deck underneath cannot leave handwriting beside a word that changed.
nonisolated struct SchreibblattWord: Hashable, Identifiable, Codable, Sendable {
    /// The `SavedCard` this came from, so a sheet can point back. Not a relationship.
    var id: UUID
    /// The display form, article included — `String.withArticle(_:)` has already run.
    var german: String
    var english: String

    init(id: UUID = UUID(), german: String, english: String) {
        self.id = id
        self.german = german
        self.english = english
    }
}

nonisolated struct SchreibblattLayout: Equatable, Sendable {

    // MARK: - Paper

    /// The page and its furniture, in points. Injected rather than read from the environment: a
    /// test uses a round synthetic page so its expectations are exact, and A4's 841.8 cannot hide
    /// an off-by-one in float noise.
    struct Paper: Equatable, Sendable {
        var size: CGSize
        var margin: CGFloat
        /// The title strip above the Vorlage, on every page.
        var headerHeight: CGFloat
        /// One writing line. School ruling is 8–9 mm (23–26pt); the default leaves room above it.
        var rowHeight: CGFloat
        /// How far above a row's bottom edge its rule sits, so a descender has somewhere to go.
        var baselineInset: CGFloat
        var tableGap: CGFloat
        /// The label strip above each table ("Vorlage", "1", "2", …).
        var tableLabelHeight: CGFloat
        var englishColumnFraction: CGFloat
        /// The largest size printed text is set at; the renderer shrinks to fit from here.
        var textSize: CGFloat
        var cellPadding: CGFloat
        /// The gutter between stacked pages in sheet space. Never zero — see the header.
        var pageGap: CGFloat
        /// Tables side by side. A4 upright holds one across; turned on its side it holds two, which
        /// puts the teacher's five-of-five on a 2×2 grid. Filled row by row.
        var columns: Int = 1
        var columnGap: CGFloat = 24

        // Abruf's Lösung table (`recall`): no Vorlage, and around each table a strip of column
        // headings, a strip below for the screen's reveal button, and a line of help under the
        // header. All zero on a copying sheet, so its geometry is what it always was.

        /// Every page reprints the Vorlage. False on an Abruf sheet: there is nothing to copy.
        var hasVorlage = true
        /// The column headings across the top of a table, inside its border.
        var columnHeaderHeight: CGFloat = 0
        /// Free paper under a table: on the iPad its status line and "Tabelle N aufdecken".
        var stripHeight: CGFloat = 0
        /// The help line(s) under the header strip.
        var hintHeight: CGFloat = 0
        /// The ✓ ✗ column's width.
        var marksColumnWidth: CGFloat = 0
        /// The Lösung column's share of a table.
        var solutionColumnFraction: CGFloat = 0

        /// Chosen so the teacher's five-of-five lands on two pages with a 28pt (9.9mm) rule —
        /// generous for an adult hand, and above the 7-9mm of school ruling. Changing any of these
        /// moves the page count, which `SchreibblattLayoutTests` asserts on purpose.
        static let a4 = Paper(
            size: CGSize(width: 595.2, height: 841.8),
            margin: 40,
            headerHeight: 44,
            rowHeight: 28,
            baselineInset: 6,
            tableGap: 20,
            tableLabelHeight: 16,
            englishColumnFraction: 0.42,
            textSize: 13,
            cellPadding: 8,
            pageGap: 16
        )

        /// A4 on its side: the same metrics, two tables across.
        static let a4Landscape: Paper = {
            var paper = a4
            paper.size = CGSize(width: a4.size.height, height: a4.size.width)
            paper.columns = 2
            return paper
        }()

        /// The same paper for an Abruf sheet's Lösung tables: no Vorlage, column headings, a strip
        /// under each table, a help line under the header.
        var recall: Paper {
            var paper = self
            paper.hasVorlage = false
            paper.columnHeaderHeight = 14
            paper.stripHeight = 26
            paper.hintHeight = headerHeight > 0 ? 44 : 0
            paper.marksColumnWidth = 46
            paper.solutionColumnFraction = 0.26
            return paper
        }

        var isRecall: Bool { !hasVorlage }

        /// The box a page's tables live in, page-local.
        var contentRect: CGRect {
            CGRect(x: margin, y: margin + headerHeight + hintHeight,
                   width: size.width - margin * 2,
                   height: size.height - margin * 2 - headerHeight - hintHeight)
        }

        /// How tall a table of `rows` rows is, label (and on an Abruf sheet, headings and strip)
        /// included.
        func tableHeight(rows: Int) -> CGFloat {
            tableLabelHeight + columnHeaderHeight + CGFloat(rows) * rowHeight + stripHeight
        }

        /// One table's width: the content box shared out between the columns. With one column it
        /// is the content width exactly, so an upright sheet lays out as it always did.
        var tableWidth: CGFloat {
            let across = CGFloat(max(1, columns))
            return (contentRect.width - columnGap * (across - 1)) / across
        }

        /// The width the screen's "fit the width" fits: the whole page, or on an endless sheet
        /// three or more tables across, two of them (the rest are a scroll sideways).
        var fitWidth: CGFloat {
            columns <= 2 ? size.width : margin * 2 + tableWidth * 2 + columnGap
        }

        /// One endless sheet as big as its tables: `columns` across, as many rows as it takes,
        /// the Vorlage once, no header (it is never printed), and a table's height of free paper
        /// below to scribble on. Tables are A4-upright wide, so a row writes the same either way.
        static func endless(columns: Int, tables: Int, words: Int, base: Paper = .a4) -> Paper {
            var paper = base
            let across = max(1, min(columns, tables))
            let down = max(1, Int((Double(tables) / Double(across)).rounded(.up)))
            let unit = base.tableHeight(rows: max(1, words))
            paper.headerHeight = 0
            paper.hintHeight = 0
            paper.tableGap = 32
            paper.columns = across
            paper.columnGap = 32
            paper.size = CGSize(
                width: base.margin * 2 + base.tableWidth * CGFloat(across) + paper.columnGap * CGFloat(across - 1),
                // +0.5 so float noise can never round the last row of tables off the sheet.
                height: base.margin * 2 + unit * CGFloat(down + 1) + paper.tableGap * CGFloat(down) + 0.5)
            return paper
        }

        /// Einzeln: one Vorlage and one writing table to a page, written one table at a time on
        /// the screen. `beside` puts the Vorlage on the left and the table on the right; else the
        /// Vorlage sits above it. No header (it is never printed); tables are A4-upright wide, so
        /// a row writes the same as on paper. The pages are far apart (`pageGap`), so with a page
        /// fitted to the screen the next one never shows: Weiter brings it in, nothing scrolls past.
        static func single(words: Int, beside: Bool, base: Paper = .a4) -> Paper {
            var paper = base
            let unit = base.tableHeight(rows: max(1, words))
            // An Abruf sheet has no Vorlage: one table to a page, whichever way was picked.
            let beside = beside && base.hasVorlage
            let tables: CGFloat = base.hasVorlage ? 2 : 1
            paper.headerHeight = 0
            paper.hintHeight = 0
            paper.tableGap = 32
            paper.columns = beside ? 2 : 1
            paper.columnGap = 32
            let width = beside ? base.margin * 2 + base.tableWidth * 2 + paper.columnGap : base.size.width
            // +0.5 so float noise can never round the second table off the page.
            let height = base.margin * 2 + (beside ? unit : unit * tables + paper.tableGap * (tables - 1)) + 0.5
            paper.size = CGSize(width: width, height: height)
            paper.pageGap = max(singleMinimumGap, height * 3)
            return paper
        }

        /// How far apart Einzeln pages sit at least: more than any iPad screen shows around a
        /// fitted page.
        static let singleMinimumGap: CGFloat = 1600
    }

    // MARK: - Output

    struct Row: Equatable, Identifiable, Sendable {
        /// Position within the table, 0-based.
        var id: Int
        var page: Int
        var frame: CGRect
        var englishCell: CGRect
        var germanCell: CGRect
        /// Where a written line should sit, in sheet space.
        var baselineY: CGFloat
        var english: String
        /// Carried even when it is not printed, so a renderer or an answer key never re-joins.
        var german: String
        var showsEnglish: Bool
        var showsGerman: Bool
        /// The word's index in `words`. The same as `id` except in an Abruf pass after the first,
        /// whose rows come in their own order; marks are keyed by it.
        var word: Int = 0
        /// Abruf's Lösung table: the covered answer, and the ✓ ✗ column. Nil elsewhere.
        var solutionCell: CGRect? = nil
        var marksCell: CGRect? = nil
        /// Bilder: the square at the left of the English cell where the word's picture goes, in a
        /// Vorlage with the picture column (`pictureColumn`) or an Abruf prompt that shows the
        /// picture (`recallCue`). Nil elsewhere. Nothing is drawn there when the word has none.
        var pictureCell: CGRect? = nil
    }

    struct Table: Equatable, Identifiable, Sendable {
        /// Index into `tables`. Not the repetition number — a Vorlage has none.
        var id: Int
        var page: Int
        /// Which pass this is, 1-based. Nil for a Vorlage.
        var repetition: Int?
        /// The ruled box, excluding the label strip above it.
        var frame: CGRect
        var labelFrame: CGRect
        var label: String
        var columnDividerX: CGFloat
        var rows: [Row]
        /// Abruf's Lösung table: the column headings' strip (inside `frame`, above the rows), the
        /// Lösung's and the marks' left edges, a note right of the label ("neue Reihenfolge"),
        /// and the strip below the table for the screen's status line and button.
        var columnHeader: CGRect? = nil
        var solutionDividerX: CGFloat? = nil
        var marksDividerX: CGFloat? = nil
        var note: String? = nil
        var strip: CGRect? = nil
        /// The Vorlage's picture column's right edge (`pictureColumn`); nil without one.
        var pictureDividerX: CGFloat? = nil

        var isVorlage: Bool { repetition == nil }
        var isRecall: Bool { solutionDividerX != nil }
    }

    // MARK: - Inputs, kept so a view can re-derive without the caller

    let paper: Paper
    let words: [SchreibblattWord]
    let repetitions: Int
    let prefillEnglish: Bool
    /// Abruf (Deutsch verdecken): the Vorlage prints its German column blank too, so every word is
    /// written from the English. Frozen on the sheet like the other knobs (`SchreibblattSheet.hideGerman`).
    let hideGerman: Bool
    /// Abruf's Lösung table (`hideGerman` and a nonzero seed): each pass's rows come in the order
    /// `SchreibblattRecall.passOrders` makes from it. 0 for every other sheet, and for Abruf
    /// sheets made before the Lösung table, which keep the blank Vorlage they were written on.
    let recallSeed: Int
    /// The Lösung table: no Vorlage, a covered answer column and marks on every pass.
    var isRecallTable: Bool { paper.isRecall }
    /// The English column's width in points, measured from the words when the sheet was made
    /// (`SchreibblattRenderer.englishColumnWidth`), so the German, the part written by hand, gets
    /// the rest of the row. Kept within `englishColumnShare` of the table. Nil for sheets made
    /// before it was measured: those keep `paper.englishColumnFraction`, so their ink stays put.
    let englishColumnWidth: CGFloat?
    /// Bildspalte: the Vorlage has a picture cell at the left of each row, and the English column
    /// is that much wider on every table, so the columns still line up. Frozen on the sheet
    /// (`SchreibblattSheet.pictureColumn`). Never on an Abruf sheet's Lösung table (no Vorlage).
    let pictureColumn: Bool
    /// Abruf's prompt cell (`SchreibblattSheet.recallCueRaw`): the English, the picture and the
    /// English (that column a picture wider), or the picture alone. Always `.english` on any other
    /// sheet. Frozen.
    let recallCue: SchreibblattRecallCue

    // MARK: - Geometry

    let pageCount: Int
    /// Every table on the sheet, in reading order, each carrying its page. One Vorlage per page,
    /// first on that page, then that page's writing tables.
    let tables: [Table]
    /// The title strip, page-local, repeated on every page.
    let headerFrame: CGRect

    var wordCount: Int { words.count }

    /// The whole stack, which is the canvas's content size.
    var canvasSize: CGSize {
        CGSize(width: paper.size.width,
               height: CGFloat(pageCount) * paper.size.height
                   + CGFloat(max(0, pageCount - 1)) * paper.pageGap)
    }

    /// Page `page`'s top-left corner in sheet space.
    func pageOrigin(_ page: Int) -> CGPoint {
        CGPoint(x: 0, y: CGFloat(page) * (paper.size.height + paper.pageGap))
    }

    /// Page `page`'s whole rect in sheet space.
    func pageRect(_ page: Int) -> CGRect {
        CGRect(origin: pageOrigin(page), size: paper.size)
    }

    /// Which page a sheet-space y falls on. A y in a gutter belongs to the page above it, and one
    /// off either end clamps, so this is total and every caller gets a drawable page.
    func page(containing y: CGFloat) -> Int {
        guard pageCount > 0 else { return 0 }
        let stride = paper.size.height + paper.pageGap
        let index = Int((max(0, y) / stride).rounded(.down))
        return min(max(0, index), pageCount - 1)
    }

    func tables(onPage page: Int) -> [Table] {
        tables.filter { $0.page == page }
    }

    /// The pages a sheet-space rect touches — what the canvas's `draw(_:)` needs for its dirty rect.
    func pages(intersecting rect: CGRect) -> Range<Int> {
        guard pageCount > 0, !rect.isNull, !rect.isEmpty else { return 0..<0 }
        return page(containing: rect.minY)..<(page(containing: rect.maxY) + 1)
    }

    /// A row of a table: where on the sheet a point is being written.
    struct Cell: Equatable, Sendable {
        /// Index into `tables`.
        var table: Int
        /// The row, 0-based: its place in the table.
        var row: Int
        /// The word's index in `words`: the same as `row` except in a shuffled Abruf pass.
        var word: Int

        init(table: Int, row: Int, word: Int? = nil) {
            self.table = table
            self.row = row
            self.word = word ?? row
        }
    }

    /// The table row a sheet-space point falls in, or nil when it is off every table (a margin,
    /// a label strip, the free paper, the column headings). A row is its whole height; sideways, a
    /// table reaches half a gap past its rules, since a word written on past the edge is still
    /// that row's.
    func cell(at point: CGPoint) -> Cell? {
        let reach = max(paper.columnGap, paper.cellPadding) / 2
        for table in tables {
            let frame = table.frame.insetBy(dx: -reach, dy: 0)
            guard frame.contains(point), paper.rowHeight > 0 else { continue }
            let top = table.rows.first?.frame.minY ?? table.frame.minY
            let row = Int(((point.y - top) / paper.rowHeight).rounded(.down))
            if point.y >= top, table.rows.indices.contains(row) {
                return Cell(table: table.id, row: row, word: table.rows[row].word)
            }
        }
        return nil
    }

    /// The least and most of a table the English column may take, whatever the words measure:
    /// never so narrow the printed English shrinks to nothing, never more than half the row.
    static let englishColumnShare: ClosedRange<CGFloat> = 0.22...0.5

    // MARK: - Limits

    /// How many tables of `rows` rows fit on one page, Vorlage included: the rows of tables that
    /// stack top to bottom, times the columns across. At least 1, so pagination can never divide
    /// by zero.
    static func tablesPerPage(rows: Int, paper: Paper = .a4) -> Int {
        tableRowsPerPage(rows: rows, paper: paper) * max(1, paper.columns)
    }

    /// How many tables of `rows` rows stack top to bottom on one page. At least 1.
    static func tableRowsPerPage(rows: Int, paper: Paper = .a4) -> Int {
        let unit = paper.tableHeight(rows: rows)
        guard unit > 0 else { return 1 }
        // n tables need n units plus (n - 1) gaps.
        let n = Int(((paper.contentRect.height + paper.tableGap) / (unit + paper.tableGap)).rounded(.down))
        return max(1, n)
    }

    /// Writing tables per page: every page reprints the Vorlage, so one slot is always spent on it.
    static func writingTablesPerPage(rows: Int, paper: Paper = .a4) -> Int {
        max(1, tablesPerPage(rows: rows, paper: paper) - (paper.hasVorlage ? 1 : 0))
    }

    /// The most rows a table can have. Bounded by **two** tables fitting a page, not one: the
    /// Vorlage is reprinted on every page, so a page that holds only one table would hold nothing
    /// to write on. Upright, the two stack, and on A4 at the default metrics this is 11,
    /// comfortably above the teacher's 5. With columns they sit side by side, so one table only
    /// has to fit the page's height (16 on A4 landscape).
    ///
    /// The word picker caps a selection at the upright limit (the default), the smaller of the
    /// two, so a blank sheet can be turned either way without losing a word.
    static func maxWordCount(paper: Paper = .a4) -> Int {
        // An Abruf sheet has no Vorlage: one table only has to fit.
        let stacked: CGFloat = paper.columns >= 2 || !paper.hasVorlage ? 1 : 2
        let available = paper.contentRect.height - paper.tableGap * (stacked - 1)
            - (paper.tableLabelHeight + paper.columnHeaderHeight + paper.stripHeight) * stacked
        return max(1, Int((available / (paper.rowHeight * stacked)).rounded(.down)))
    }

    /// The most repetitions that stay within `pageBudget` pages. A soft cap: the layout paginates
    /// to any depth, but a worksheet nobody will finish is not a kindness. At least 1.
    static func maxRepetitions(wordCount: Int, paper: Paper = .a4, pageBudget: Int = 6) -> Int {
        let rows = max(1, min(wordCount, maxWordCount(paper: paper)))
        return max(1, writingTablesPerPage(rows: rows, paper: paper) * max(1, pageBudget))
    }

    // MARK: - Building

    /// Lay out a sheet. `repetitions` is the number of *writing* tables; the Vorlage is the model
    /// to copy from and is never one of them. Both it and `words` are clamped, so there is no
    /// unrenderable sheet — the setup screen clamps to the same limits so the learner sees why.
    ///
    /// `hideGerman` with a nonzero `recallSeed` is Abruf's Lösung table: no Vorlage, the English
    /// always printed, a covered Lösung and a ✓ ✗ column on every pass, each pass after the first
    /// in its own order. `paper` should then be the format's recall paper (`Paper.recall`); a
    /// plain one is turned into it.
    ///
    /// `pictureColumn` and `recallCue` are Bilder (docs/SCHREIBBLATT.md ▸ Bilder): both default
    /// to nothing, and then the sheet lays out byte for byte as before they existed.
    init(words: [SchreibblattWord], repetitions: Int, prefillEnglish: Bool,
         englishColumnWidth: CGFloat? = nil, paper: Paper = .a4, hideGerman: Bool = false,
         recallSeed: Int = 0, pictureColumn: Bool = false, recallCue: SchreibblattRecallCue = .english) {
        let recall = hideGerman && recallSeed != 0
        let paper = recall && paper.hasVorlage ? paper.recall : paper
        let picturesInVorlage = pictureColumn && !recall && paper.hasVorlage
        let cue: SchreibblattRecallCue = recall ? recallCue : .english
        // The picture's square, as tall as a row. The English column grows by it where the
        // English is printed beside the picture, so the measured English keeps its room.
        let pictureSide = paper.rowHeight
        let widening: CGFloat = picturesInVorlage || cue == .pictureAndEnglish ? pictureSide : 0
        let rows = min(words.count, Self.maxWordCount(paper: paper))
        let kept = Array(words.prefix(max(0, rows)))
        let passes = max(0, repetitions)

        self.paper = paper
        self.words = kept
        self.repetitions = passes
        // The Lösung table always prints the English: it is what the German is recalled from.
        self.prefillEnglish = prefillEnglish || recall
        self.hideGerman = hideGerman
        self.recallSeed = recall ? recallSeed : 0
        self.englishColumnWidth = englishColumnWidth
        self.pictureColumn = picturesInVorlage
        self.recallCue = cue
        self.headerFrame = CGRect(x: paper.margin, y: paper.margin,
                                  width: paper.size.width - paper.margin * 2,
                                  height: paper.headerHeight)

        guard !kept.isEmpty, passes > 0 else {
            self.pageCount = 0
            self.tables = []
            return
        }

        let content = paper.contentRect
        let unit = paper.tableHeight(rows: kept.count)
        let perPage = Self.writingTablesPerPage(rows: kept.count, paper: paper)
        let pages = Int((Double(passes) / Double(perPage)).rounded(.up))
        let columns = max(1, paper.columns)
        let tableWidth = paper.tableWidth
        let share = recall ? Self.recallEnglishColumnShare : Self.englishColumnShare
        let baseDividerOffset = englishColumnWidth.map {
            min(max($0, tableWidth * share.lowerBound), tableWidth * share.upperBound)
        }.map { $0.rounded() } ?? (tableWidth * (recall ? share.lowerBound : paper.englishColumnFraction)).rounded()
        let dividerOffset = baseDividerOffset + widening
        let solutionWidth = (tableWidth * paper.solutionColumnFraction).rounded()
        let orders = recall
            ? SchreibblattRecall.passOrders(wordCount: kept.count, passes: passes, seed: recallSeed)
            : []
        // `pageOrigin(_:)` is an instance method and `tables` is not assigned yet, so the same
        // arithmetic is spelled out here. Keep the two in step.
        let pageTop = { (page: Int) in CGFloat(page) * (paper.size.height + paper.pageGap) }
        let vorlageSlots = paper.hasVorlage ? 1 : 0

        // A table is never split across a page break, so a page is just a run of whole slots:
        // slot 0 is that page's Vorlage (none on an Abruf sheet), then its share of the writing
        // tables, filled row by row across the columns.
        var built: [Table] = []
        for page in 0..<pages {
            let written = page * perPage
            let remaining = passes - written
            let slots = vorlageSlots + min(perPage, remaining)

            for slot in 0..<slots {
                let repetition = slot < vorlageSlots ? nil : written + slot - vorlageSlots + 1
                let top = pageTop(page) + content.minY
                    + CGFloat(slot / columns) * (unit + paper.tableGap)
                let left = content.minX + CGFloat(slot % columns) * (tableWidth + paper.columnGap)
                let labelFrame = CGRect(x: left, y: top,
                                        width: tableWidth, height: paper.tableLabelHeight)
                let frame = CGRect(x: left, y: top + paper.tableLabelHeight,
                                   width: tableWidth,
                                   height: paper.columnHeaderHeight + CGFloat(kept.count) * paper.rowHeight)
                let rowsTop = frame.minY + paper.columnHeaderHeight
                let dividerX = frame.minX + dividerOffset
                let isVorlage = repetition == nil
                let marksX: CGFloat? = recall ? frame.maxX - paper.marksColumnWidth : nil
                let solutionX: CGFloat? = marksX.map { $0 - solutionWidth }
                let order = recall ? orders[(repetition ?? 1) - 1] : Array(kept.indices)
                let hasPictures = isVorlage ? picturesInVorlage : (recall && cue.showsPicture)

                let builtRows = order.enumerated().map { position, index -> Row in
                    let word = kept[index]
                    let rowFrame = CGRect(x: frame.minX,
                                          y: rowsTop + CGFloat(position) * paper.rowHeight,
                                          width: frame.width, height: paper.rowHeight)
                    let germanEnd = solutionX ?? rowFrame.maxX
                    return Row(
                        id: position,
                        page: page,
                        frame: rowFrame,
                        englishCell: CGRect(x: rowFrame.minX, y: rowFrame.minY,
                                            width: dividerX - rowFrame.minX,
                                            height: rowFrame.height),
                        germanCell: CGRect(x: dividerX, y: rowFrame.minY,
                                           width: germanEnd - dividerX,
                                           height: rowFrame.height),
                        baselineY: rowFrame.maxY - paper.baselineInset,
                        english: word.english,
                        german: word.german,
                        // The Vorlage is the model and prints both, unless the sheet is Abruf
                        // (recall): then its German is blank too. A writing table prints the
                        // English only when asked, and never the German — that is the point.
                        // The Lösung table prints its English always, and its German only in
                        // the Lösung, on paper.
                        showsEnglish: isVorlage || prefillEnglish || recall,
                        showsGerman: isVorlage && !hideGerman,
                        word: index,
                        solutionCell: solutionX.map { x in
                            CGRect(x: x, y: rowFrame.minY, width: (marksX ?? x) - x, height: rowFrame.height)
                        },
                        marksCell: marksX.map { x in
                            CGRect(x: x, y: rowFrame.minY, width: rowFrame.maxX - x, height: rowFrame.height)
                        },
                        pictureCell: hasPictures
                            ? CGRect(x: rowFrame.minX, y: rowFrame.minY, width: pictureSide, height: rowFrame.height)
                            : nil
                    )
                }

                built.append(Table(
                    id: built.count,
                    page: page,
                    repetition: repetition,
                    frame: frame,
                    labelFrame: labelFrame,
                    label: isVorlage ? "Vorlage"
                        : recall ? "\(repetition ?? 0) · Durchgang \(repetition ?? 0) von \(passes)"
                        : "\(repetition ?? 0)",
                    columnDividerX: dividerX,
                    rows: builtRows,
                    columnHeader: recall
                        ? CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: paper.columnHeaderHeight)
                        : nil,
                    solutionDividerX: solutionX,
                    marksDividerX: marksX,
                    note: recall && (repetition ?? 1) > 1 ? "neue Reihenfolge · new order" : nil,
                    strip: recall
                        ? CGRect(x: frame.minX, y: frame.maxY, width: frame.width, height: paper.stripHeight)
                        : nil,
                    pictureDividerX: isVorlage && picturesInVorlage ? frame.minX + pictureSide : nil
                ))
            }
        }

        self.tables = built
        self.pageCount = pages
    }

    /// The English column's least and most share of an Abruf Lösung table, which has the Lösung
    /// and the marks to fit beside it too.
    static let recallEnglishColumnShare: ClosedRange<CGFloat> = 0.2...0.32

    /// Where a row's printed English goes, or nil when it is not printed. `hasPicture`: the word
    /// has a picture to show in `pictureCell`. In the Vorlage's picture column the English always
    /// starts after the column; on an Abruf prompt it starts after the picture, or gives way to it
    /// ("Nur Bild"), and a word without a picture gets its English in the whole cell. Every
    /// renderer (iOS/Mac and Android's PDF) asks here, so the picture and the English never overlap.
    func englishTextCell(_ row: Row, in table: Table, hasPicture: Bool) -> CGRect? {
        guard row.showsEnglish else { return nil }
        guard let picture = row.pictureCell else { return row.englishCell }
        let after = CGRect(x: picture.maxX, y: row.englishCell.minY,
                           width: max(0, row.englishCell.maxX - picture.maxX), height: row.englishCell.height)
        if table.isVorlage { return after }
        guard hasPicture else { return row.englishCell }
        return recallCue == .pictureOnly ? nil : after
    }

    /// Where the help line sits under the header strip, page-local; empty with no header.
    var hintFrame: CGRect {
        CGRect(x: paper.margin, y: paper.margin + paper.headerHeight,
               width: paper.size.width - paper.margin * 2, height: paper.hintHeight)
    }
}

// MARK: - Orientation

/// Which way up the paper is. A knob like the others: frozen once something is written, because
/// turning the page moves every table out from under the ink.
nonisolated enum SchreibblattOrientation: String, CaseIterable, Identifiable, Sendable {
    case portrait
    case landscape

    var id: String { rawValue }

    var paper: SchreibblattLayout.Paper {
        switch self {
        case .portrait: .a4
        case .landscape: .a4Landscape
        }
    }

    var title: String {
        switch self {
        case .portrait: "Hochformat"
        case .landscape: "Querformat"
        }
    }

    var systemImage: String {
        switch self {
        case .portrait: "rectangle.portrait"
        case .landscape: "rectangle"
        }
    }
}

// MARK: - Arrangement

/// How the tables sit: on A4 pages (which way up is `SchreibblattOrientation`), on one endless
/// sheet in a grid of the learner's choosing, or one table at a time (Einzeln). Endless and
/// Einzeln sheets are written on the iPad only; they are not exported or printed.
nonisolated enum SchreibblattArrangement: String, CaseIterable, Identifiable, Sendable {
    case pages
    /// One under another.
    case list
    case two, three, four
    /// Every table in one row, scrolled sideways.
    case row
    /// Einzeln: one table on the screen at a time, the Vorlage above it.
    case single
    /// Einzeln with the Vorlage on the left and the table on the right.
    case singleBeside

    var id: String { rawValue }

    var isEndless: Bool { Self.endless.contains(self) }
    var isSingle: Bool { self == .single || self == .singleBeside }
    /// Written on the iPad only, never printed or shared.
    var isScreenOnly: Bool { self != .pages }

    static let endless: [SchreibblattArrangement] = [.list, .two, .three, .four, .row]
    static let singles: [SchreibblattArrangement] = [.single, .singleBeside]

    /// Tables across, for a sheet of `tables` tables.
    func columns(tables: Int) -> Int {
        switch self {
        case .pages, .list, .single: 1
        case .two, .singleBeside: 2
        case .three: 3
        case .four: 4
        case .row: max(1, tables)
        }
    }

    var title: String {
        switch self {
        case .pages: "Seiten"
        case .list: "Liste"
        case .two: "2 nebeneinander"
        case .three: "3 nebeneinander"
        case .four: "4 nebeneinander"
        case .row: "Eine Reihe"
        case .single: "Untereinander"
        case .singleBeside: "Nebeneinander"
        }
    }
}

/// Which way up the paper is and how the tables sit on it: everything about a sheet's shape that
/// the learner chooses. Frozen with the words once something is written.
nonisolated struct SchreibblattFormat: Hashable, Sendable {
    var orientation: SchreibblattOrientation = .portrait
    var arrangement: SchreibblattArrangement = .pages

    /// Endless sheets have no page budget; this keeps one within reason.
    static let endlessMaxRepetitions = 20

    /// The paper for a sheet of `wordCount` words and `repetitions` passes. `recall`: Abruf's
    /// Lösung table (`SchreibblattLayout.Paper.recall`), with no Vorlage.
    func paper(wordCount: Int, repetitions: Int, recall: Bool = false) -> SchreibblattLayout.Paper {
        let base = recall ? orientation.paper.recall : orientation.paper
        guard arrangement.isScreenOnly else { return base }
        let tables = max(1, repetitions) + (recall ? 0 : 1)
        // The picker caps a selection at the upright limit; endless and Einzeln sheets keep to it too.
        let rows = min(max(1, wordCount), SchreibblattLayout.maxWordCount())
        let upright = recall ? SchreibblattLayout.Paper.a4.recall : .a4
        if arrangement.isSingle {
            return .single(words: rows, beside: arrangement == .singleBeside, base: upright)
        }
        return .endless(columns: arrangement.columns(tables: tables), tables: tables, words: rows, base: upright)
    }

    func maxRepetitions(wordCount: Int) -> Int {
        arrangement.isScreenOnly
            ? Self.endlessMaxRepetitions
            : SchreibblattLayout.maxRepetitions(wordCount: wordCount, paper: orientation.paper)
    }

    var title: String {
        if arrangement.isEndless { return "Endlos · \(arrangement.title)" }
        if arrangement.isSingle { return "Einzeln · \(arrangement.title)" }
        return orientation.title
    }
}
