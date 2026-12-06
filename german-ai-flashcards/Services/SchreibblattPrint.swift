//
//  SchreibblattPrint.swift
//  german-ai-flashcards
//
//  The parts of drawing a writing sheet that are arithmetic, not Core Graphics: how small a word
//  shrinks to fit its cell, how wide the English column wants to be, where the notebook ruling
//  runs, the printed paper's colours, and the order a page is drawn in.
//
//  `SchreibblattRenderer` (Core Graphics + Core Text) draws the screen and the PDF on Apple
//  platforms and reads the first four from here. `draw(_:page:on:)` is the same page in the same
//  order for a platform with no Core Graphics (Android's `PdfDocument`, through a small
//  `SchreibblattPageCanvas`); keep it in step with `SchreibblattRenderer.draw`.
//
//  Foundation only, so it is in DieKarteiCore. See docs/SCHREIBBLATT.md.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

// MARK: - Fitting text

nonisolated enum SchreibblattTextFit {
    /// The point size at which text that measured `measuredWidth` fits `available`, never below
    /// `floor`. Pure arithmetic, so it can be tested without a font on hand.
    static func fittedSize(
        measuredWidth: CGFloat,
        available: CGFloat,
        base: CGFloat,
        floor minimum: CGFloat = 7
    ) -> CGFloat {
        guard measuredWidth > 0, available > 0, base > 0 else { return max(minimum, base) }
        guard measuredWidth > available else { return base }
        let scaled = base * (available / measuredWidth)
        // Round down to a tenth: a size that rounds up can measure wide again on the next pass.
        let stepped = (scaled * 10).rounded(.down) / 10
        return Swift.max(minimum, Swift.min(base, stepped))
    }

    /// The English column's width for words whose longest English measures `longestEnglish` at
    /// the paper's text size: half as wide again when the learner writes it by hand too, plus the
    /// cell padding. Frozen on the sheet when it is made (`SchreibblattLayout.englishColumnWidth`).
    static func englishColumnWidth(
        longestEnglish: CGFloat,
        prefillEnglish: Bool,
        paper: SchreibblattLayout.Paper = .a4
    ) -> CGFloat {
        let handwriting: CGFloat = prefillEnglish ? 1 : 1.5
        return (longestEnglish * handwriting + paper.cellPadding * 2).rounded(.up)
    }
}

// MARK: - Notebook ruling

nonisolated extension SchreibblattLayout {
    /// Exercise-book ruling that carries the tables' own rows out to the paper's edges, so every
    /// line beside a table is one of its row lines, and on down the free paper below the last
    /// tables. None in the strip between one row of tables and the next (it holds the next
    /// table's label). In sheet space; the lines run from `notebookLineSpan(page:)`'s left to its
    /// right, half a margin in from the paper's edges.
    func notebookLineYs(page: Int) -> [CGFloat] {
        let pageRect = pageRect(page)
        let onPage = tables(onPage: page)
        guard !onPage.isEmpty else { return [] }
        let bottom = pageRect.maxY - paper.margin / 2

        var lines: [CGFloat] = []
        // Tables side by side share a top and their rows: one band of lines each.
        for top in Set(onPage.map(\.frame.minY)).sorted() {
            let rows = onPage.first { $0.frame.minY == top }?.rows.count ?? 0
            // An Abruf table's rows start under its column headings (0 on a copying sheet).
            let first = top + paper.columnHeaderHeight
            lines += (0...rows).map { first + CGFloat($0) * paper.rowHeight }
        }
        var y = (onPage.map(\.frame.maxY).max() ?? bottom) + paper.rowHeight
        while y <= bottom {
            lines.append(y)
            y += paper.rowHeight
        }
        return lines
    }

    /// Where the notebook lines start and end across the page, in sheet space.
    func notebookLineSpan(page: Int) -> (left: CGFloat, right: CGFloat) {
        let pageRect = pageRect(page)
        return (pageRect.minX + paper.margin / 2, pageRect.maxX - paper.margin / 2)
    }
}

// MARK: - A picture of the sheet

nonisolated extension SchreibblattLayout {
    /// One table in a picture of the sheet, page-local, in plain numbers.
    struct PreviewBox: Equatable, Sendable {
        var x: Double
        var y: Double
        var width: Double
        var height: Double
        var dividerX: Double
        var isVorlage: Bool
    }

    /// The first page (or the whole endless sheet) and its tables, in plain numbers, for the
    /// format picker's picture (`SchreibblattFormatPreview`).
    struct Preview: Equatable, Sendable {
        var width: Double
        var height: Double
        var tables: [PreviewBox]
    }

    var preview: Preview {
        let page = pageCount > 0 ? pageRect(0) : CGRect(origin: .zero, size: paper.size)
        return Preview(
            width: Double(page.width), height: Double(page.height),
            tables: tables(onPage: 0).map { table in
                PreviewBox(x: Double(table.frame.minX - page.minX), y: Double(table.frame.minY - page.minY),
                           width: Double(table.frame.width), height: Double(table.frame.height),
                           dividerX: Double(table.columnDividerX - page.minX), isVorlage: table.isVorlage)
            })
    }
}

// MARK: - Printing without Core Graphics

/// A colour as three 0…1 components (sRGB, opaque).
nonisolated struct SchreibblattRGB: Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    /// 0xAARRGGBB, what Android's `Paint.setColor` takes.
    var argb: Int {
        func byte(_ c: Double) -> Int { Int((min(max(c, 0), 1) * 255).rounded()) }
        return (0xFF << 24) | (byte(red) << 16) | (byte(green) << 8) | byte(blue)
    }
}

/// What a printed page is drawn on: Android's PDF page canvas. Coordinates are the page's own,
/// top-left origin, y down, in points.
nonisolated protocol SchreibblattPageCanvas {
    func fill(_ rect: CGRect, colour: SchreibblattRGB)
    func strokeLine(from: CGPoint, to: CGPoint, width: CGFloat, colour: SchreibblattRGB)
    func strokeRect(_ rect: CGRect, width: CGFloat, colour: SchreibblattRGB)
    /// One line of text with its baseline at `baseline`, starting at `baseline.x`.
    func text(_ string: String, at baseline: CGPoint, size: CGFloat, colour: SchreibblattRGB)
    /// How wide `string` is at `size` points in the canvas's font.
    func measure(_ string: String, size: CGFloat) -> CGFloat
}

nonisolated enum SchreibblattPrint {

    /// White paper and dark ink: the printed sheet's colours (`SchreibblattRenderer.Palette.paper`
    /// is built from these).
    struct Ink: Equatable, Sendable {
        var page: SchreibblattRGB
        var rule: SchreibblattRGB
        var tableBorder: SchreibblattRGB
        var printedText: SchreibblattRGB
        var label: SchreibblattRGB
        var headerTitle: SchreibblattRGB
        /// A school exercise book's pale blue ruling.
        var notebookLine: SchreibblattRGB
        /// Abruf: the column headings' strip, and the German printed in the Lösung.
        var headerBand = SchreibblattRGB(red: 0.965, green: 0.967, blue: 0.973)
        var solution = SchreibblattRGB(red: 0.17, green: 0.36, blue: 0.70)

        static let paper = Ink(
            page: SchreibblattRGB(red: 1, green: 1, blue: 1),
            // Light enough to write over, dark enough to aim at.
            rule: SchreibblattRGB(red: 0.76, green: 0.78, blue: 0.82),
            tableBorder: SchreibblattRGB(red: 0.55, green: 0.58, blue: 0.63),
            printedText: SchreibblattRGB(red: 0.13, green: 0.14, blue: 0.17),
            label: SchreibblattRGB(red: 0.45, green: 0.48, blue: 0.53),
            headerTitle: SchreibblattRGB(red: 0.13, green: 0.14, blue: 0.17),
            notebookLine: SchreibblattRGB(red: 0.71, green: 0.80, blue: 0.93)
        )
    }

    static let ruleWidth: CGFloat = 0.5
    static let borderWidth: CGFloat = 1

    /// Page `page` of `layout`, drawn as `SchreibblattRenderer.draw` draws it: the paper, the
    /// ruling, the title strip with "n / N", then each table's label, rules, border, divider and
    /// printed words. `canvas` gets page-local coordinates.
    static func draw(
        _ layout: SchreibblattLayout,
        page: Int,
        on canvas: SchreibblattPageCanvas,
        title: String?,
        lines: Bool,
        ink: Ink = .paper
    ) {
        guard page >= 0, page < layout.pageCount else { return }
        let dy = -layout.pageOrigin(page).y
        func local(_ rect: CGRect) -> CGRect { rect.offsetBy(dx: 0, dy: dy) }

        canvas.fill(local(layout.pageRect(page)), colour: ink.page)
        if lines {
            let span = layout.notebookLineSpan(page: page)
            for y in layout.notebookLineYs(page: page) {
                canvas.strokeLine(from: CGPoint(x: span.left, y: y + dy), to: CGPoint(x: span.right, y: y + dy),
                                  width: ruleWidth, colour: ink.notebookLine)
            }
        }

        if let title, !title.isEmpty {
            let strip = layout.headerFrame
            text(title, in: CGRect(x: strip.minX, y: strip.minY + 4, width: strip.width, height: strip.height - 8),
                 baselineY: strip.maxY - 10, size: layout.paper.textSize + 4, colour: ink.headerTitle, on: canvas)
            text("\(page + 1) / \(layout.pageCount)", in: strip, baselineY: strip.maxY - 10,
                 size: layout.paper.textSize - 1, colour: ink.label, alignedRight: true, on: canvas)
        }

        let paper = layout.paper
        for table in layout.tables(onPage: page) {
            let frame = local(table.frame)
            if lines { canvas.fill(frame, colour: ink.page) }
            drawRecallBand(table, on: canvas, dy: dy, ink: ink)
            let label = local(table.labelFrame)
            text(table.label, in: label, baselineY: label.maxY - 4, size: paper.textSize - 1,
                 colour: table.isVorlage ? ink.headerTitle : ink.label, on: canvas)

            // Rules first, then the border, so the border's corners stay clean.
            for row in table.rows.dropLast() {
                let y = row.frame.maxY + dy
                canvas.strokeLine(from: CGPoint(x: frame.minX, y: y), to: CGPoint(x: frame.maxX, y: y),
                                  width: ruleWidth, colour: ink.rule)
            }
            canvas.strokeRect(frame, width: borderWidth, colour: ink.tableBorder)
            canvas.strokeLine(from: CGPoint(x: table.columnDividerX, y: frame.minY),
                              to: CGPoint(x: table.columnDividerX, y: frame.maxY),
                              width: borderWidth, colour: ink.tableBorder)

            for row in table.rows {
                let baseline = row.baselineY + dy
                // Android draws no pictures yet: a word's picture is "missing", so an Abruf prompt
                // keeps its English (`englishTextCell`).
                if let cell = layout.englishTextCell(row, in: table, hasPicture: false) {
                    text(row.english, in: local(cell).insetBy(dx: paper.cellPadding, dy: 0),
                         baselineY: baseline, size: paper.textSize, colour: ink.printedText, on: canvas)
                }
                if row.showsGerman {
                    text(row.german, in: local(row.germanCell).insetBy(dx: paper.cellPadding, dy: 0),
                         baselineY: baseline, size: paper.textSize, colour: ink.printedText, on: canvas)
                }
            }
            drawRecallTable(table, layout: layout, on: canvas, dy: dy, print: true, ink: ink)
        }
        drawRecallPage(layout, page: page, on: canvas, dy: dy, print: true, ink: ink)
    }

    // MARK: - Abruf's Lösung table

    // The parts of an Abruf sheet beyond a copying sheet's table, drawn the same way on every
    // platform: Android's PDF through `draw` above, the iPad's canvas and the iOS/Mac PDF through
    // `SchreibblattRenderer`, which hands these the same `SchreibblattPageCanvas` calls on Core
    // Graphics. `dy` moves sheet space to the canvas's (0 for a canvas in sheet space, minus the
    // page's top for a page-local one). `print`: the paper, with the Lösung printed behind the fold
    // line and tick boxes; on screen the Lösung is covered and the marks are buttons
    // (`SchreibblattRecallTable`), so neither is drawn.

    static let recallHeadingSize: CGFloat = 7.5
    static let tickBoxSize: CGFloat = 9

    /// The column headings' strip, under everything else in the table.
    static func drawRecallBand(_ table: SchreibblattLayout.Table, on canvas: SchreibblattPageCanvas,
                               dy: CGFloat, ink: Ink) {
        guard let band = table.columnHeader else { return }
        canvas.fill(band.offsetBy(dx: 0, dy: dy), colour: ink.headerBand)
    }

    /// The headings, the Lösung's and the marks' dividers, the note beside the label, and on paper
    /// the Lösung and the tick boxes.
    static func drawRecallTable(_ table: SchreibblattLayout.Table, layout: SchreibblattLayout,
                                on canvas: SchreibblattPageCanvas, dy: CGFloat, print: Bool, ink: Ink) {
        guard let band = table.columnHeader, let solutionX = table.solutionDividerX,
              let marksX = table.marksDividerX else { return }
        let paper = layout.paper
        let frame = table.frame.offsetBy(dx: 0, dy: dy)
        let rowsTop = band.maxY + dy

        canvas.strokeLine(from: CGPoint(x: frame.minX, y: rowsTop), to: CGPoint(x: frame.maxX, y: rowsTop),
                          width: borderWidth, colour: ink.tableBorder)
        // On paper the Lösung's edge is the fold line, dashed (`drawRecallPage`).
        if !print {
            canvas.strokeLine(from: CGPoint(x: solutionX, y: frame.minY), to: CGPoint(x: solutionX, y: frame.maxY),
                              width: borderWidth, colour: ink.tableBorder)
        }
        canvas.strokeLine(from: CGPoint(x: marksX, y: frame.minY), to: CGPoint(x: marksX, y: frame.maxY),
                          width: ruleWidth, colour: ink.rule)

        let headingBaseline = rowsTop - 4
        let pad = paper.cellPadding
        func heading(_ title: String, from x: CGFloat, to end: CGFloat, right: Bool = false) {
            text(title, in: CGRect(x: x + pad, y: band.minY + dy, width: end - x - pad * 2, height: band.height),
                 baselineY: headingBaseline, size: recallHeadingSize, colour: ink.label, alignedRight: right, on: canvas)
        }
        heading("ENGLISCH", from: frame.minX, to: table.columnDividerX)
        heading("DEUTSCH · AUS DEM KOPF", from: table.columnDividerX, to: solutionX)
        heading("LÖSUNG", from: solutionX, to: marksX)
        if print { heading("✓ ✗", from: marksX, to: frame.maxX) }

        if let note = table.note {
            let label = table.labelFrame.offsetBy(dx: 0, dy: dy)
            text(note, in: label, baselineY: label.maxY - 4, size: paper.textSize - 2, colour: ink.label,
                 alignedRight: true, on: canvas)
        }

        guard print else { return }
        for row in table.rows {
            let baseline = row.baselineY + dy
            if let cell = row.solutionCell {
                text(row.german, in: cell.offsetBy(dx: 0, dy: dy).insetBy(dx: pad, dy: 0),
                     baselineY: baseline, size: paper.textSize, colour: ink.solution, on: canvas)
            }
            if let cell = row.marksCell?.offsetBy(dx: 0, dy: dy) {
                for box in tickBoxes(in: cell) {
                    canvas.strokeRect(box, width: ruleWidth, colour: ink.tableBorder)
                }
            }
        }
    }

    /// Where the ✓ and ✗ boxes sit in a marks cell on paper: side by side, in the middle.
    static func tickBoxes(in cell: CGRect) -> [CGRect] {
        let size = tickBoxSize
        let gap: CGFloat = 6
        let left = cell.midX - size - gap / 2
        let y = cell.midY - size / 2
        return [CGRect(x: left, y: y, width: size, height: size),
                CGRect(x: left + size + gap, y: y, width: size, height: size)]
    }

    /// The help line under the header, and on paper the fold line through every table on the page
    /// and the footer.
    static func drawRecallPage(_ layout: SchreibblattLayout, page: Int, on canvas: SchreibblattPageCanvas,
                               dy: CGFloat, print: Bool, ink: Ink) {
        guard layout.isRecallTable else { return }
        let paper = layout.paper
        let onPage = layout.tables(onPage: page)
        let origin = layout.pageOrigin(page).y + dy
        // The help, under the header strip (on screen the strip itself is empty: the screen's own
        // bar names the sheet).
        if paper.hintHeight > 0 {
            let box = layout.hintFrame
            for (index, line) in (print ? recallPrintHint : recallScreenHint).enumerated() {
                text(line, in: box.offsetBy(dx: 0, dy: origin), baselineY: origin + box.minY + 9 + CGFloat(index) * 10,
                     size: paper.textSize - 5, colour: index == 0 ? ink.printedText : ink.label, on: canvas)
            }
        }

        guard print, let first = onPage.first, let x = first.solutionDividerX else { return }
        // The fold line: dashed, top to bottom through the page's tables, on the Lösung's edge.
        let top = (onPage.map(\.labelFrame.minY).min() ?? first.labelFrame.minY) + dy
        let bottom = (onPage.map(\.frame.maxY).max() ?? first.frame.maxY) + dy + 4
        var y = top
        while y < bottom {
            canvas.strokeLine(from: CGPoint(x: x, y: y), to: CGPoint(x: x, y: min(y + 4, bottom)),
                              width: borderWidth, colour: ink.tableBorder)
            y += 7
        }
        // Above the first table's label, where no note sits.
        text("hier knicken · fold here", in: CGRect(x: x + 4, y: top - 12, width: (first.marksDividerX ?? x) - x, height: 12),
             baselineY: top - 3, size: paper.textSize - 4, colour: ink.headerTitle, on: canvas)

        guard paper.headerHeight > 0 else { return }
        let footerY = origin + paper.size.height - paper.margin / 2
        let footer = CGRect(x: paper.margin, y: footerY - 10, width: paper.size.width - paper.margin * 2, height: 12)
        text("Die Kartei · Schreibblatt ▸ Abruf", in: footer, baselineY: footerY,
             size: paper.textSize - 5, colour: ink.label, on: canvas)
        text("Mark your ✗ words in the app too (open the sheet ▸ Aufdecken): they go to Braucht Übung.",
             in: CGRect(x: footer.minX + footer.width * 0.32, y: footer.minY, width: footer.width * 0.68, height: footer.height),
             baselineY: footerY, size: paper.textSize - 5, colour: ink.label, alignedRight: true, on: canvas)
    }

    /// The printed sheet's help, German then English.
    static let recallPrintHint = [
        "So geht's: Knick die Spalte „Lösung“ an der gestrichelten Linie nach hinten und schreib das Deutsche aus dem Kopf.",
        "Dann aufklappen, vergleichen und ✓ oder ✗ ankreuzen. Jeder Durchgang hat seine eigene Reihenfolge.",
        "How: fold the answer column back on the dashed line, write the German from memory, unfold, compare and tick.",
    ]

    /// The screen's help.
    static let recallScreenHint = [
        "Write the German from memory. The Lösung column stays covered until you show it:",
        "tap a row's eye, or show the whole table once it is written.",
    ]

    /// One line, shrunk to fit `cell`'s width and cut with "…" only if it still will not go.
    /// `cell` only bounds it horizontally.
    static func text(
        _ string: String,
        in cell: CGRect,
        baselineY: CGFloat,
        size: CGFloat,
        colour: SchreibblattRGB,
        alignedRight: Bool = false,
        on canvas: SchreibblattPageCanvas
    ) {
        guard !string.isEmpty, cell.width > 0 else { return }
        let fitted = fit(string, width: cell.width, size: size, measure: canvas.measure)
        let x = alignedRight ? cell.maxX - fitted.width : cell.minX
        canvas.text(fitted.text, at: CGPoint(x: x, y: baselineY), size: fitted.size, colour: colour)
    }

    /// The text, size and width a string is printed at in `width`: shrunk (`SchreibblattTextFit`),
    /// then cut at the end with "…" while it is still too wide.
    static func fit(
        _ string: String,
        width: CGFloat,
        size: CGFloat,
        measure: (String, CGFloat) -> CGFloat
    ) -> (text: String, size: CGFloat, width: CGFloat) {
        var measured = measure(string, size)
        guard measured > width else { return (string, size, measured) }
        let fitted = SchreibblattTextFit.fittedSize(measuredWidth: measured, available: width, base: size)
        measured = measure(string, fitted)
        guard measured > width else { return (string, fitted, measured) }
        var characters = Array(string)
        while !characters.isEmpty {
            characters.removeLast()
            let cut = String(characters).trimmingCharacters(in: .whitespaces) + "…"
            let cutWidth = measure(cut, fitted)
            if cutWidth <= width { return (cut, fitted, cutWidth) }
        }
        return ("…", fitted, measure("…", fitted))
    }
}
