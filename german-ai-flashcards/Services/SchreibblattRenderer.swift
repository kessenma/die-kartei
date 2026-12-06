//
//  SchreibblattRenderer.swift
//  german-ai-flashcards
//
//  Draws a writing sheet. This is the only code that does, and that is the point: the Apple
//  Pencil canvas hands it `UIGraphicsGetCurrentContext()` from the ruled view behind the ink, and
//  the PDF writer hands it a page of a `CGPDFContext`. One function, so the screen and the paper
//  cannot drift apart. `SchreibblattLayout` already decided where everything goes.
//
//  Core Graphics and Core Text only — no `UIColor`, no `UIFont`, no `NSAttributedString.draw`.
//  Those would each need a platform fork (`UIGraphicsPushContext` vs. `NSGraphicsContext`) in the
//  one function that must not have one, and the Mac is the platform that needs this most: it has
//  no `PKCanvasView`, so paper is the only writing sheet a Mac gets.
//
//  **Both contexts are y-down when the renderer gets them.** A `UIView.draw(_:)` context already
//  is; `SchreibblattPDF` flips its page to match. So every rect below is sheet space exactly as
//  the layout states it, and the text matrix compensates for the flip in both.
//
//  The sheet is white paper with dark ink in either appearance, deliberately: it is a thing to be
//  printed, and a dark-mode worksheet would print as a black page.
//
//  See docs/SCHREIBBLATT.md.
//

import CoreGraphics
import CoreText
import Foundation

#if canImport(PencilKit)
import PencilKit
#endif
#if canImport(UIKit)
import UIKit
#endif

nonisolated enum SchreibblattRenderer {

    // MARK: - Ink and paper

    struct Palette: Sendable {
        var page: CGColor
        var rule: CGColor
        var tableBorder: CGColor
        var printedText: CGColor
        var label: CGColor
        var headerTitle: CGColor
        /// A school exercise book's pale blue ruling.
        var notebookLine: CGColor
        /// The same colours as numbers, for the parts drawn through `SchreibblattPrint` (Abruf's
        /// Lösung table).
        var ink: SchreibblattPrint.Ink

        /// The printed sheet's colours, shared with platforms that print without Core Graphics.
        static let paper = Palette(SchreibblattPrint.Ink.paper)

        init(_ ink: SchreibblattPrint.Ink) {
            func color(_ c: SchreibblattRGB) -> CGColor {
                CGColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: 1)
            }
            page = color(ink.page)
            rule = color(ink.rule)
            tableBorder = color(ink.tableBorder)
            printedText = color(ink.printedText)
            label = color(ink.label)
            headerTitle = color(ink.headerTitle)
            notebookLine = color(ink.notebookLine)
            self.ink = ink
        }

        /// Cream paper and brown ink, easier on the eyes for a long sheet. On screen only.
        static let sepia = Palette(SchreibblattPrint.Ink(
            page: SchreibblattRGB(red: 0.96, green: 0.92, blue: 0.84),
            rule: SchreibblattRGB(red: 0.79, green: 0.72, blue: 0.62),
            tableBorder: SchreibblattRGB(red: 0.56, green: 0.48, blue: 0.38),
            printedText: SchreibblattRGB(red: 0.24, green: 0.19, blue: 0.13),
            label: SchreibblattRGB(red: 0.50, green: 0.43, blue: 0.34),
            headerTitle: SchreibblattRGB(red: 0.24, green: 0.19, blue: 0.13),
            notebookLine: SchreibblattRGB(red: 0.80, green: 0.70, blue: 0.57),
            headerBand: SchreibblattRGB(red: 0.93, green: 0.88, blue: 0.79),
            solution: SchreibblattRGB(red: 0.20, green: 0.33, blue: 0.55)
        ))

        /// Dark paper with light print. The canvas draws its ink in the dark appearance over it, so
        /// a black pen shows white. On screen only: paper is printed white.
        static let dark = Palette(SchreibblattPrint.Ink(
            page: SchreibblattRGB(red: 0.12, green: 0.12, blue: 0.13),
            rule: SchreibblattRGB(red: 0.29, green: 0.30, blue: 0.33),
            tableBorder: SchreibblattRGB(red: 0.45, green: 0.47, blue: 0.51),
            printedText: SchreibblattRGB(red: 0.88, green: 0.89, blue: 0.91),
            label: SchreibblattRGB(red: 0.60, green: 0.62, blue: 0.66),
            headerTitle: SchreibblattRGB(red: 0.88, green: 0.89, blue: 0.91),
            notebookLine: SchreibblattRGB(red: 0.22, green: 0.30, blue: 0.42),
            headerBand: SchreibblattRGB(red: 0.17, green: 0.17, blue: 0.19),
            solution: SchreibblattRGB(red: 0.55, green: 0.72, blue: 1.0)
        ))
    }

    static let ruleWidth: CGFloat = SchreibblattPrint.ruleWidth
    static let borderWidth: CGFloat = SchreibblattPrint.borderWidth

    // MARK: - Drawing

    /// Draw one page of `layout` into a y-down context whose coordinates are sheet space.
    ///
    /// `title` is the header strip's text; nil leaves the strip empty, which is what the canvas
    /// wants when the screen's own navigation bar already names the sheet. `lines` rules the paper
    /// around the tables like an exercise book; the tables keep a white ground over it.
    ///
    /// Tables outside the context's clip are skipped, so a canvas tile on a long endless sheet only
    /// sets the text it shows. Safe off the main thread: values and Core Text only.
    ///
    /// `pictures` (Bilder): the words' thumbnails, drawn in the rows' picture cells (the Vorlage's
    /// picture column, an Abruf prompt). Decoded once off the main thread at a small size
    /// (`SchreibblattPictureSet.load`), never per tile.
    static func draw(
        _ layout: SchreibblattLayout,
        page: Int,
        in ctx: CGContext,
        title: String? = nil,
        lines: Bool = false,
        palette: Palette = .paper,
        print: Bool = false,
        pictures: SchreibblattPictureSet? = nil
    ) {
        guard page >= 0, page < layout.pageCount else { return }
        let origin = layout.pageOrigin(page)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        // Under a y-down CTM, text draws mirrored unless the text matrix undoes the flip.
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)

        ctx.setFillColor(palette.page)
        ctx.fill(layout.pageRect(page))
        if lines {
            drawNotebookLines(layout, page: page, palette: palette, in: ctx)
        }

        if let title, !title.isEmpty {
            let strip = layout.headerFrame.offsetBy(dx: 0, dy: origin.y)
            drawText(title, in: strip.insetBy(dx: 0, dy: 4), baselineY: strip.maxY - 10,
                     size: layout.paper.textSize + 4, color: palette.headerTitle, in: ctx)
            let pageLabel = "\(page + 1) / \(layout.pageCount)"
            drawText(pageLabel, in: strip, baselineY: strip.maxY - 10,
                     size: layout.paper.textSize - 1, color: palette.label,
                     alignedRight: true, in: ctx)
        }

        let clip = ctx.boundingBoxOfClipPath
        let canvas = CGPageCanvas(ctx: ctx)
        for table in layout.tables(onPage: page) where table.labelFrame.union(table.frame).intersects(clip) {
            drawTable(table, layout: layout, lines: lines, palette: palette, print: print, pictures: pictures,
                      canvas: canvas, in: ctx)
        }
        // Abruf's help line, and on paper its fold line and footer: shared with Android's PDF.
        SchreibblattPrint.drawRecallPage(layout, page: page, on: canvas, dy: 0, print: print, ink: palette.ink)
    }

    /// Exercise-book ruling that carries the tables' own rows out to the paper's edges, so every
    /// line beside a table is one of its row lines (`SchreibblattLayout.notebookLineYs`, shared).
    private static func drawNotebookLines(
        _ layout: SchreibblattLayout, page: Int, palette: Palette, in ctx: CGContext
    ) {
        let lines = layout.notebookLineYs(page: page)
        guard !lines.isEmpty else { return }
        let span = layout.notebookLineSpan(page: page)

        ctx.setStrokeColor(palette.notebookLine)
        ctx.setLineWidth(ruleWidth)
        ctx.beginPath()
        for y in lines {
            ctx.move(to: CGPoint(x: span.left, y: y))
            ctx.addLine(to: CGPoint(x: span.right, y: y))
        }
        ctx.strokePath()
    }

    private static func drawTable(
        _ table: SchreibblattLayout.Table,
        layout: SchreibblattLayout,
        lines: Bool,
        palette: Palette,
        print: Bool,
        pictures: SchreibblattPictureSet?,
        canvas: CGPageCanvas,
        in ctx: CGContext
    ) {
        let paper = layout.paper
        if lines {
            ctx.setFillColor(palette.page)
            ctx.fill(table.frame)
        }
        SchreibblattPrint.drawRecallBand(table, on: canvas, dy: 0, ink: palette.ink)

        drawText(table.label, in: table.labelFrame,
                 baselineY: table.labelFrame.maxY - 4,
                 size: paper.textSize - 1,
                 color: table.isVorlage ? palette.headerTitle : palette.label, in: ctx)

        // Rules first, then the border, so the border's corners stay clean.
        ctx.setStrokeColor(palette.rule)
        ctx.setLineWidth(ruleWidth)
        ctx.beginPath()
        for row in table.rows.dropLast() {
            ctx.move(to: CGPoint(x: table.frame.minX, y: row.frame.maxY))
            ctx.addLine(to: CGPoint(x: table.frame.maxX, y: row.frame.maxY))
        }
        ctx.strokePath()

        ctx.setStrokeColor(palette.tableBorder)
        ctx.setLineWidth(borderWidth)
        ctx.stroke(table.frame)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: table.columnDividerX, y: table.frame.minY))
        ctx.addLine(to: CGPoint(x: table.columnDividerX, y: table.frame.maxY))
        ctx.strokePath()
        // The Vorlage's picture column: a ruled line, no box per picture.
        if let x = table.pictureDividerX {
            ctx.setStrokeColor(palette.rule)
            ctx.setLineWidth(ruleWidth)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: x, y: table.frame.minY))
            ctx.addLine(to: CGPoint(x: x, y: table.frame.maxY))
            ctx.strokePath()
        }

        for row in table.rows {
            let picture = row.pictureCell == nil ? nil : pictures?.image(for: layout.words, row: row)
            if let cell = row.pictureCell, let picture {
                drawPicture(picture, in: cell, in: ctx)
            }
            if let cell = layout.englishTextCell(row, in: table, hasPicture: picture != nil) {
                drawText(row.english, in: cell.insetBy(dx: paper.cellPadding, dy: 0),
                         baselineY: row.baselineY, size: paper.textSize,
                         color: palette.printedText, in: ctx)
            }
            if row.showsGerman {
                drawText(row.german, in: row.germanCell.insetBy(dx: paper.cellPadding, dy: 0),
                         baselineY: row.baselineY, size: paper.textSize,
                         color: palette.printedText, in: ctx)
            }
        }
        // Abruf's Lösung table: headings, the Lösung's and marks' columns, and on paper the
        // Lösung and tick boxes. One drawing for every platform (`SchreibblattPrint`).
        SchreibblattPrint.drawRecallTable(table, layout: layout, on: canvas, dy: 0, print: print, ink: palette.ink)
    }

    /// `SchreibblattPrint`'s page canvas on Core Graphics, in sheet space, so the parts of an Abruf
    /// sheet drawn there come out the same on the iPad, in the iOS/Mac PDF and in Android's PDF.
    /// The context is y-down with the renderer's text matrix already set.
    struct CGPageCanvas: SchreibblattPageCanvas {
        let ctx: CGContext

        private func color(_ c: SchreibblattRGB) -> CGColor {
            CGColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: 1)
        }

        func fill(_ rect: CGRect, colour: SchreibblattRGB) {
            ctx.setFillColor(color(colour))
            ctx.fill(rect)
        }

        func strokeLine(from: CGPoint, to: CGPoint, width: CGFloat, colour: SchreibblattRGB) {
            ctx.setStrokeColor(color(colour))
            ctx.setLineWidth(width)
            ctx.beginPath()
            ctx.move(to: from)
            ctx.addLine(to: to)
            ctx.strokePath()
        }

        func strokeRect(_ rect: CGRect, width: CGFloat, colour: SchreibblattRGB) {
            ctx.setStrokeColor(color(colour))
            ctx.setLineWidth(width)
            ctx.stroke(rect)
        }

        func text(_ string: String, at baseline: CGPoint, size: CGFloat, colour: SchreibblattRGB) {
            ctx.textPosition = baseline
            CTLineDraw(SchreibblattRenderer.makeLine(string, size: size, color: color(colour)), ctx)
        }

        func measure(_ string: String, size: CGFloat) -> CGFloat {
            let line = SchreibblattRenderer.makeLine(string, size: size, color: color(SchreibblattPrint.Ink.paper.printedText))
            return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        }
    }

    /// A word's picture in its square cell: aspect-fitted, inset from the rules, corners rounded.
    /// The context is y-down and `CGContext.draw` paints images y-up, so it flips over the cell.
    static func drawPicture(_ image: CGImage, in cell: CGRect, in ctx: CGContext) {
        let inset = max(2, cell.height * 0.1)
        let box = cell.insetBy(dx: inset, dy: inset)
        guard box.width > 0, box.height > 0, image.width > 0, image.height > 0 else { return }
        let scale = min(box.width / CGFloat(image.width), box.height / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
        let rect = CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2,
                          width: size.width, height: size.height)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        ctx.clip()
        ctx.interpolationQuality = .medium
        ctx.translateBy(x: 0, y: rect.midY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: 0, y: -rect.midY)
        ctx.draw(image, in: rect)
    }

    // MARK: - Column width

    /// How wide the English column wants to be for `words`: the longest English as printed, and
    /// half as wide again when the learner writes it by hand too, plus the cell padding. Measured
    /// once, when a sheet is made, and frozen on it (`SchreibblattLayout.englishColumnWidth`), so
    /// a long German phrase gets the rest of the row rather than a fixed 58% of it.
    static func englishColumnWidth(
        for words: [SchreibblattWord],
        prefillEnglish: Bool,
        paper: SchreibblattLayout.Paper = .a4
    ) -> CGFloat {
        let longest = words.map { word -> CGFloat in
            let line = makeLine(word.english, size: paper.textSize, color: Palette.paper.printedText)
            return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        }.max() ?? 0
        return SchreibblattTextFit.englishColumnWidth(longestEnglish: longest, prefillEnglish: prefillEnglish,
                                                      paper: paper)
    }

    // MARK: - Text

    /// One line, shrunk to fit `cell`'s width and ellipsized only if it still will not go.
    /// `baselineY` is in sheet space; `cell` only bounds it horizontally.
    private static func drawText(
        _ string: String,
        in cell: CGRect,
        baselineY: CGFloat,
        size: CGFloat,
        color: CGColor,
        alignedRight: Bool = false,
        in ctx: CGContext
    ) {
        guard !string.isEmpty, cell.width > 0 else { return }

        var line = makeLine(string, size: size, color: color)
        var width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        if width > cell.width {
            let fitted = fittedSize(measuredWidth: width, available: cell.width, base: size)
            line = makeLine(string, size: fitted, color: color)
            width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            if width > cell.width,
               let truncated = ellipsized(line, string: string, size: fitted,
                                          color: color, width: cell.width) {
                line = truncated
                width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            }
        }

        ctx.textPosition = CGPoint(x: alignedRight ? cell.maxX - width : cell.minX, y: baselineY)
        CTLineDraw(line, ctx)
    }

    static func makeLine(_ string: String, size: CGFloat, color: CGColor) -> CTLine {
        let font = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
        ]
        return CTLineCreateWithAttributedString(
            NSAttributedString(string: string, attributes: attributes))
    }

    private static func ellipsized(
        _ line: CTLine, string: String, size: CGFloat, color: CGColor, width: CGFloat
    ) -> CTLine? {
        let token = makeLine("…", size: size, color: color)
        return CTLineCreateTruncatedLine(line, Double(width), .end, token)
    }

    /// The point size at which text that measured `measuredWidth` fits `available`, never below
    /// `floor` (`SchreibblattTextFit`, shared).
    static func fittedSize(
        measuredWidth: CGFloat,
        available: CGFloat,
        base: CGFloat,
        floor minimum: CGFloat = 7
    ) -> CGFloat {
        SchreibblattTextFit.fittedSize(measuredWidth: measuredWidth, available: available, base: base,
                                       floor: minimum)
    }

    // MARK: - Ink

    #if canImport(PencilKit)
    /// A sheet's handwriting, drawn above the rules. `PKDrawing` is a macOS API too — only the
    /// canvas and the tool picker are iOS-only — so an iPad's sheet exports with its ink from
    /// either platform.
    ///
    /// Rendered at `scale` and composited rather than replayed as vectors: `PKDrawing` exposes no
    /// way to stroke itself into an arbitrary context, and 2x of an A4 page is a reasonable
    /// bitmap. Returns false when there is nothing to draw, so a caller can tell blank from failed.
    @discardableResult
    static func drawInk(
        _ data: Data,
        page: Int,
        in ctx: CGContext,
        layout: SchreibblattLayout,
        scale: CGFloat = 2
    ) -> Bool {
        guard page >= 0, page < layout.pageCount,
              let drawing = try? PKDrawing(data: data),
              !drawing.bounds.isNull, !drawing.bounds.isEmpty else { return false }

        let pageRect = layout.pageRect(page)
        // Only this page's ink, and only if any of it lands here.
        guard drawing.bounds.intersects(pageRect) else { return false }
        // In the light appearance: PencilKit renders with the current trait collection, and in
        // Dark Mode a black pen would come out white on the white page (as the worksheet export).
        var rendered: CGImage?
        #if canImport(UIKit)
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            rendered = drawing.image(from: pageRect, scale: scale).cgImage
        }
        #else
        rendered = drawing.image(from: pageRect, scale: scale).cgImage
        #endif
        guard let image = rendered else { return false }

        ctx.saveGState()
        defer { ctx.restoreGState() }
        // `imageFromRect` returns a bottom-up image; the context is y-down, so flip it back over
        // its own rect rather than letting the handwriting come out upside down.
        ctx.translateBy(x: 0, y: pageRect.midY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: 0, y: -pageRect.midY)
        ctx.draw(image, in: pageRect)
        return true
    }
    #endif
}

/// The paper the sheet is written on, on screen. A preference of the learner's, not part of a
/// sheet: the PDF and the printer always get white paper and dark ink.
nonisolated enum SchreibblattPaperStyle: String, CaseIterable, Identifiable, Sendable {
    case white, sepia, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .white: "Weiß"
        case .sepia: "Sepia"
        case .dark: "Dunkel"
        }
    }

    var palette: SchreibblattRenderer.Palette {
        switch self {
        case .white: .paper
        case .sepia: .sepia
        case .dark: .dark
        }
    }

    /// The ink's appearance: PencilKit turns a dark pen light in the dark one.
    var isDark: Bool { self == .dark }
}
