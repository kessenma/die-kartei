//
//  SchreibblattPictureTests.swift
//  german-ai-flashcardsTests
//
//  Bilder · Pictures on the Schreibblatt (docs/SCHREIBBLATT.md ▸ Bilder): the pure rules (where a
//  live picture goes, which row's picture shows, which file is a word's picture), the Vorlage's
//  picture column and Abruf's picture prompt in the layout, that sheets made before pictures lay
//  out exactly as they did, that a word without a picture keeps its English and the German never
//  shows, and that the PDF really draws the pictures (read back as pixels).
//

import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import Testing
import UniformTypeIdentifiers
@testable import Die_Kartei

@Suite struct SchreibblattPictureTests {

    static let words: [SchreibblattWord] = [
        .init(german: "das Haus", english: "the house"),
        .init(german: "der Hund", english: "the dog"),
        .init(german: "die Stadt", english: "the city"),
        .init(german: "das Buch", english: "the book"),
        .init(german: "der Löffel", english: "the spoon"),
    ]

    // MARK: - Wo: the spot rule

    @Test func automatischGoesBesideTheRowOnlyWhenItFits() {
        #expect(SchreibblattPictureSpot.resolve(.auto, marginFits: true) == .init(crib: false, margin: true))
        #expect(SchreibblattPictureSpot.resolve(.auto, marginFits: false) == .init(crib: true, margin: false))
    }

    @Test func amRandFallsBackToTheSpickzettelWithNoRoom() {
        #expect(SchreibblattPictureSpot.resolve(.margin, marginFits: true) == .init(crib: false, margin: true))
        #expect(SchreibblattPictureSpot.resolve(.margin, marginFits: false) == .init(crib: true, margin: false))
        #expect(SchreibblattPictureSpot.resolve(.both, marginFits: true) == .init(crib: true, margin: true))
        #expect(SchreibblattPictureSpot.resolve(.both, marginFits: false) == .init(crib: true, margin: false))
        #expect(SchreibblattPictureSpot.resolve(.crib, marginFits: true) == .init(crib: true, margin: false))
    }

    @Test func theDefaultsAreOffAutomatischMittelVorDerZeile() {
        // The keys' defaults as the views declare them; a new behaviour starts off.
        let defaults = UserDefaults(suiteName: "SchreibblattPictureTests")!
        defaults.removePersistentDomain(forName: "SchreibblattPictureTests")
        #expect(defaults.bool(forKey: SchreibblattPictureKeys.enabled) == false)
        #expect(SchreibblattRecallCue(raw: nil) == .english)
        #expect(SchreibblattRecallCue(raw: "nonsense") == .english)
        #expect(SchreibblattPictureKeys.enabled == "schreibblatt.pictures")
    }

    // MARK: - Wann: the timing rule

    @Test func beimSchreibenFollowsThePenAndShowsNothingBeforeIt() {
        let rule = { (pen: Int?) in
            SchreibblattPictureTiming.row(.whileWriting, rowCount: 5, penRow: pen, penRowWritten: pen != nil,
                                          paused: true, written: [0, 1])
        }
        #expect(rule(nil) == nil)
        #expect(rule(0) == 0)
        #expect(rule(3) == 3)
        #expect(rule(9) == nil)
    }

    @Test func vorDerZeileShowsTheRowToWriteNext() {
        func row(_ pen: Int?, written: Bool = true, paused: Bool, done: Set<Int> = []) -> Int? {
            SchreibblattPictureTiming.row(.beforeRow, rowCount: 5, penRow: pen, penRowWritten: written,
                                          paused: paused, written: done)
        }
        // A table not written in yet: its first row, before the pen comes down.
        #expect(row(nil, paused: false) == 0)
        // Come back to a half-written table: the first row still to write.
        #expect(row(nil, paused: false, done: [0, 1]) == 2)
        #expect(row(nil, paused: false, done: [0, 1, 2, 3, 4]) == nil)
        // Writing row 1: its picture, until the pen rests after it.
        #expect(row(1, paused: false) == 1)
        #expect(row(1, paused: true) == 2)
        // A dot or nothing in the row (not written) does not move on.
        #expect(row(1, written: false, paused: true) == 1)
        // The last row stays.
        #expect(row(4, paused: true) == 4)
    }

    // MARK: - Which file

    @Test func theCardsOwnPictureComesFirstThenTheNewestBildermappePicture() {
        let card = URL(fileURLWithPath: "/card.png")
        let old = SchreibblattPictureSource.Artwork(createdAt: Date(timeIntervalSince1970: 10), url: URL(fileURLWithPath: "/old.png"))
        let new = SchreibblattPictureSource.Artwork(createdAt: Date(timeIntervalSince1970: 20), url: URL(fileURLWithPath: "/new.png"))
        #expect(SchreibblattPictureSource.choose(cardPicture: card, artworks: [old, new]) == card)
        #expect(SchreibblattPictureSource.choose(cardPicture: nil, artworks: [old, new]) == new.url)
        #expect(SchreibblattPictureSource.choose(cardPicture: nil, artworks: []) == nil)
        #expect(SchreibblattPictureSource.countLine(withPicture: 6, of: 10).german == "6 von 10 Wörtern haben ein Bild")
        #expect(SchreibblattPictureSource.countLine(withPicture: 6, of: 10).english == "6 of 10 words have a picture")
    }

    // MARK: - Old sheets are untouched

    @Test func sheetsWithoutPicturesLayOutByteForByteAsBefore() {
        let measured = SchreibblattRenderer.englishColumnWidth(for: Self.words, prefillEnglish: true)
        for format in [SchreibblattFormat(), SchreibblattFormat(orientation: .landscape),
                       SchreibblattFormat(arrangement: .two), SchreibblattFormat(arrangement: .singleBeside)] {
            for recall in [false, true] {
                let paper = format.paper(wordCount: 5, repetitions: 3, recall: recall)
                let before = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true,
                                                englishColumnWidth: measured, paper: paper,
                                                hideGerman: recall, recallSeed: recall ? 7 : 0)
                let explicit = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true,
                                                  englishColumnWidth: measured, paper: paper,
                                                  hideGerman: recall, recallSeed: recall ? 7 : 0,
                                                  pictureColumn: false, recallCue: .english)
                #expect(before == explicit)
                #expect(before.tables.allSatisfy { $0.pictureDividerX == nil })
                #expect(before.tables.flatMap(\.rows).allSatisfy { $0.pictureCell == nil })
                // The renderer's English goes exactly where it always did.
                for table in before.tables {
                    for row in table.rows {
                        #expect(before.englishTextCell(row, in: table, hasPicture: true) == (row.showsEnglish ? row.englishCell : nil))
                    }
                }
            }
        }
    }

    @MainActor
    @Test func aSheetMadeBeforePicturesReadsNoneAndItsCopiesKeepWhatItHas() {
        let sheet = SchreibblattSheet(title: "Alt", words: Self.words, repetitions: 5, prefillEnglish: true)
        #expect(sheet.pictureColumn == false)
        #expect(sheet.recallCue == .english)
        let old = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true,
                                     englishColumnWidth: CGFloat(sheet.englishColumnWidth), paper: sheet.paper)
        #expect(sheet.layout == old)

        sheet.pictureColumn = true
        #expect(sheet.blankCopy().pictureColumn)
        let abruf = SchreibblattSheet(title: "Abruf", words: Self.words, repetitions: 3, prefillEnglish: true,
                                      hideGerman: true)
        abruf.recallCueRaw = SchreibblattRecallCue.pictureOnly.rawValue
        #expect(abruf.recallCopy(of: Array(Self.words.prefix(2))).recallCue == .pictureOnly)
        #expect(abruf.blankCopy().recallCue == .pictureOnly)
    }

    // MARK: - Bildspalte

    @Test func thePictureColumnIsTheVorlagesAndWidensTheEnglishOnEveryTable() {
        let measured: CGFloat = 150
        let plain = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true,
                                       englishColumnWidth: measured)
        let pictured = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true,
                                          englishColumnWidth: measured, pictureColumn: true)
        let side = SchreibblattLayout.Paper.a4.rowHeight
        #expect(pictured.pictureColumn)
        #expect(pictured.pageCount == plain.pageCount)
        #expect(pictured.tables.count == plain.tables.count)
        for (a, b) in zip(plain.tables, pictured.tables) {
            // Same frames and rows; only the column divider moves, by one picture, on every table.
            #expect(a.frame == b.frame)
            #expect(b.columnDividerX == a.columnDividerX + side)
            #expect(a.rows.map(\.frame) == b.rows.map(\.frame))
            if b.isVorlage {
                #expect(b.pictureDividerX == b.frame.minX + side)
                for row in b.rows {
                    let cell = try! #require(row.pictureCell)
                    #expect(cell == CGRect(x: row.frame.minX, y: row.frame.minY, width: side, height: row.frame.height))
                    // The English starts after the column, with or without a picture.
                    #expect(pictured.englishTextCell(row, in: b, hasPicture: false)?.minX == cell.maxX)
                    #expect(pictured.englishTextCell(row, in: b, hasPicture: true)?.minX == cell.maxX)
                    #expect(row.showsGerman)
                }
            } else {
                #expect(b.pictureDividerX == nil)
                #expect(b.rows.allSatisfy { $0.pictureCell == nil && !$0.showsGerman })
            }
        }
    }

    @Test func anAbrufSheetHasNoPictureColumnAndACopyingSheetNoPrompt() {
        let recall = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true,
                                        paper: SchreibblattLayout.Paper.a4.recall, hideGerman: true, recallSeed: 7,
                                        pictureColumn: true)
        #expect(!recall.pictureColumn)
        #expect(recall.tables.flatMap(\.rows).allSatisfy { $0.pictureCell == nil })
        let copying = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true, recallCue: .pictureOnly)
        #expect(copying.recallCue == .english)
        #expect(copying.tables.flatMap(\.rows).allSatisfy { $0.pictureCell == nil })
    }

    // MARK: - Abruf: the picture prompt

    private func recall(_ cue: SchreibblattRecallCue) -> SchreibblattLayout {
        SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true, englishColumnWidth: 110,
                           paper: SchreibblattLayout.Paper.a4.recall, hideGerman: true, recallSeed: 7, recallCue: cue)
    }

    @Test func nurBildGivesWayToThePictureAndFallsBackToTheEnglish() {
        let layout = recall(.pictureOnly)
        let english = recall(.english)
        // The picture sits in the English cell; nothing is widened for it.
        #expect(zip(layout.tables, english.tables).allSatisfy { $0.columnDividerX == $1.columnDividerX })
        for table in layout.tables {
            for row in table.rows {
                let cell = try! #require(row.pictureCell)
                #expect(cell.minX == row.englishCell.minX)
                #expect(layout.englishTextCell(row, in: table, hasPicture: true) == nil)
                #expect(layout.englishTextCell(row, in: table, hasPicture: false) == row.englishCell)
                // Never the German: not printed in the row, the Lösung is where it always was.
                #expect(!row.showsGerman)
                #expect(row.pictureCell!.maxX <= row.englishCell.maxX)
                #expect(!(row.pictureCell!.intersects(row.germanCell)))
            }
        }
    }

    @Test func bildUndEnglischWidensThePromptByOnePicture() {
        let layout = recall(.pictureAndEnglish)
        let english = recall(.english)
        let side = layout.paper.rowHeight
        for (a, b) in zip(english.tables, layout.tables) {
            #expect(b.columnDividerX == a.columnDividerX + side)
            for row in b.rows {
                let cell = try! #require(row.pictureCell)
                #expect(layout.englishTextCell(row, in: b, hasPicture: true)?.minX == cell.maxX)
                #expect(layout.englishTextCell(row, in: b, hasPicture: false) == row.englishCell)
            }
        }
    }

    // MARK: - Am Rand: the free paper beside the row

    @Test func theMarginSlotSitsLeftOfTheRowWhenTheScreenHasRoom() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)
        let table = try #require(layout.writingTable(pass: 1))
        let row = table.rows[2]
        // A wide screen around an upright page at zoom 1: grey gutter beside the page.
        let visible = CGRect(x: -300, y: table.frame.minY - 100, width: 1200, height: 900)
        let slot = try #require(layout.pictureMarginSlot(table: table, row: row, visible: visible, zoom: 1, side: 84))
        #expect(slot.maxX <= table.frame.minX)
        #expect(abs(slot.midY - row.frame.midY) < 0.001)
        #expect(slot.width == 84)
        #expect(!layout.tables.contains { $0.frame.union($0.labelFrame).intersects(slot) })
    }

    @Test func aPageFittedToItsWidthHasNoRoomForAMediumPicture() throws {
        // iPad Air portrait, Seitenbreite: 820 pt for a 595 pt page, zoom ~1.38; the 40 pt margin
        // is ~55 pt on screen: a small picture (56 + gaps) does not fit either.
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)
        let table = try #require(layout.writingTable(pass: 1))
        let zoom: CGFloat = 820 / layout.paper.size.width
        let visible = CGRect(x: 0, y: table.frame.minY - 50, width: layout.paper.size.width, height: 1100 / zoom)
        #expect(layout.pictureMarginSlot(table: table, row: table.rows[0], visible: visible, zoom: zoom, side: 84) == nil)
        #expect(layout.pictureMarginSlot(table: table, row: table.rows[0], visible: visible, zoom: zoom, side: 56) == nil)
        // Zoomed out to show the page whole on a big landscape screen, the gutter makes room.
        let wide = CGRect(x: -400, y: table.frame.minY - 50, width: 1400, height: 1000)
        #expect(layout.pictureMarginSlot(table: table, row: table.rows[0], visible: wide, zoom: 0.8, side: 84) != nil)
    }

    @Test func amRandShrinksToFitAPageFittedToItsWidthButNeverBelowTheFloor() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)
        let table = try #require(layout.writingTable(pass: 1))
        let row = table.rows[2]
        let width = layout.paper.size.width
        func visible(_ zoom: CGFloat) -> CGRect {
            CGRect(x: 0, y: table.frame.minY - 50, width: width, height: 1000 / zoom)
        }
        // Upright, full screen, the page fitted to the canvas beside the dock (70 pt): iPad Pro 11
        // (764 pt), Air 11 (750) and Pro 13 (962). The 40 pt margin is ~50-65 pt on screen.
        for canvas: CGFloat in [764, 750, 962] {
            let zoom = canvas / width
            // Not even Klein fits at its size...
            #expect(layout.pictureMarginSlot(table: table, row: row, visible: visible(zoom), zoom: zoom, side: 56) == nil)
            // ...but a smaller picture does, left of the row, over no table.
            let slot = try #require(layout.pictureMarginFit(table: table, row: row, visible: visible(zoom), zoom: zoom, side: 84))
            let onScreen = slot.width * zoom
            #expect(onScreen >= SchreibblattPictureSize.floor - 0.001)
            #expect(onScreen < 56)
            #expect(slot.maxX <= table.frame.minX)
            #expect(slot.minX >= 0)
            #expect(abs(slot.midY - row.frame.midY) < 0.001)
            #expect(!layout.tables.contains { $0.frame.union($0.labelFrame).intersects(slot) })
            // Automatisch takes Am Rand once the floor fits.
            #expect(SchreibblattPictureSpot.resolve(.auto, marginFits: true) == .init(crib: false, margin: true))
        }
        // iPad mini upright (686 pt): the margin is ~46 pt on screen, under the floor plus room:
        // the Spickzettel, as before.
        let mini = 686 / width
        #expect(layout.pictureMarginFit(table: table, row: row, visible: visible(mini), zoom: mini, side: 56) == nil)
        // A picture that fits at its size keeps it.
        let wide = CGRect(x: -400, y: table.frame.minY - 50, width: 1400, height: 1000)
        let full = try #require(layout.pictureMarginFit(table: table, row: row, visible: wide, zoom: 0.8, side: 84))
        #expect(full == layout.pictureMarginSlot(table: table, row: row, visible: wide, zoom: 0.8, side: 84))
        #expect(abs(full.width * 0.8 - 84) < 0.001)
        // Ink on both sides of a shrunk slot: no slot (the Spickzettel).
        let zoom = 764 / width
        let left = try #require(layout.pictureMarginFit(table: table, row: row, visible: visible(zoom), zoom: zoom, side: 84))
        let right = CGRect(x: table.frame.maxX, y: left.minY, width: 40, height: left.height)
        #expect(layout.pictureMarginFit(table: table, row: row, visible: visible(zoom), zoom: zoom, side: 84,
                                        avoid: [left, right]) == nil)
    }

    @Test func theMarginSlotAvoidsInkAndNeighbouringTables() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)
        let table = try #require(layout.writingTable(pass: 1))
        let row = table.rows[1]
        let visible = CGRect(x: -300, y: table.frame.minY - 100, width: 1200, height: 900)
        let left = try #require(layout.pictureMarginSlot(table: table, row: row, visible: visible, zoom: 1, side: 84))
        // A stroke where the left slot would go: the right side instead.
        let right = try #require(layout.pictureMarginSlot(table: table, row: row, visible: visible, zoom: 1, side: 84,
                                                          avoid: [left.insetBy(dx: 10, dy: 10)]))
        #expect(right.minX >= table.frame.maxX)
        // Ink on both sides: no slot, so the picture goes to the Spickzettel.
        #expect(layout.pictureMarginSlot(table: table, row: row, visible: visible, zoom: 1, side: 84,
                                         avoid: [left, right]) == nil)

        // Tables side by side: the gap between them is never a slot.
        let two = SchreibblattLayout(words: Self.words, repetitions: 4, prefillEnglish: true,
                                     paper: SchreibblattFormat(arrangement: .two).paper(wordCount: 5, repetitions: 4))
        let first = try #require(two.writingTable(pass: 1))
        let all = CGRect(x: -2000, y: -2000, width: 8000, height: 8000)
        if let slot = two.pictureMarginSlot(table: first, row: first.rows[0], visible: all, zoom: 1, side: 84) {
            #expect(!two.tables.contains { $0.frame.union($0.labelFrame).intersects(slot) })
        }
        // An endless row zoomed to fit: no room anywhere beside a middle table.
        let second = try #require(two.writingTable(pass: 2))
        let fitted = CGRect(x: 0, y: 0, width: two.paper.size.width, height: two.paper.size.height)
        #expect(two.pictureMarginSlot(table: second, row: second.rows[0], visible: fitted, zoom: 1, side: 84) == nil
                || two.pictureMarginSlot(table: second, row: second.rows[0], visible: fitted, zoom: 1, side: 84)!.minX
                    >= second.frame.maxX)
    }

    @Test func aRowOffTheScreenHasNoSlot() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true)
        let table = try #require(layout.writingTable(pass: 1))
        let visible = CGRect(x: -300, y: table.frame.maxY + 200, width: 1200, height: 400)
        #expect(layout.pictureMarginSlot(table: table, row: table.rows[0], visible: visible, zoom: 1, side: 56) == nil)
    }

    // MARK: - Thumbnails

    @Test func thumbnailsAreDecodedSmall() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("schreibblatt-\(UUID()).png")
        try Self.png(Self.solid(red: 1, side: 600)).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let id = UUID()
        let set = SchreibblattPictureSet.load([id: url], maxPixel: 64)
        let image = try #require(set.image(for: id))
        #expect(max(image.width, image.height) <= 64)
        #expect(SchreibblattPictureSet.load([UUID(): URL(fileURLWithPath: "/nope.png")]).isEmpty)
    }

    // MARK: - The PDF draws them

    @Test func thePDFDrawsTheVorlagesPictures() throws {
        let layout = SchreibblattLayout(words: Self.words, repetitions: 5, prefillEnglish: true,
                                        englishColumnWidth: 120, pictureColumn: true)
        let red = Self.solid(red: 1, side: 32)
        // Every word but das Buch has a picture.
        var images: [UUID: CGImage] = [:]
        for word in Self.words where word.german != "das Buch" { images[word.id] = red }
        let data = try #require(SchreibblattPDF.data(layout: layout, title: "Bilder", pictures: SchreibblattPictureSet(images)))
        let vorlage = try #require(layout.tables.first { $0.isVorlage && $0.page == 0 })
        let raster = try Self.raster(data, page: 0)
        for row in vorlage.rows {
            let cell = try #require(row.pictureCell)
            let pixel = raster.pixel(x: cell.midX, y: cell.midY)
            if Self.words[row.word].german == "das Buch" {
                // No picture: plain paper, no placeholder box.
                #expect(pixel.r > 240 && pixel.g > 240 && pixel.b > 240, "das Buch: \(pixel)")
            } else {
                #expect(pixel.r > 200 && pixel.g < 80 && pixel.b < 80, "\(Self.words[row.word].german): \(pixel)")
            }
        }
        // The English is still printed beside the pictures.
        let pdf = try #require(PDFDocument(data: data))
        let text = pdf.page(at: 0)?.string ?? ""
        for word in Self.words { #expect(text.contains(word.english)) }

        // The same sheet without pictures loaded draws plain paper there.
        let bare = try #require(SchreibblattPDF.data(layout: layout, title: "Bilder"))
        let plain = try Self.raster(bare, page: 0)
        let cell = try #require(vorlage.rows[0].pictureCell)
        let pixel = plain.pixel(x: cell.midX, y: cell.midY)
        #expect(pixel.r > 240 && pixel.g > 240 && pixel.b > 240)
    }

    @Test func anAbrufNurBildPDFPrintsThePictureAndKeepsTheEnglishOfAWordWithout() throws {
        let layout = recall(.pictureOnly)
        let red = Self.solid(red: 1, side: 32)
        var images: [UUID: CGImage] = [:]
        for word in Self.words where word.german != "das Buch" { images[word.id] = red }
        let data = try #require(SchreibblattPDF.data(layout: layout, title: "Abruf", pictures: SchreibblattPictureSet(images)))
        let pdf = try #require(PDFDocument(data: data))
        let text = (0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.string }.joined(separator: "\n")
        // The prompts with a picture print no English; das Buch falls back to its English.
        #expect(text.contains("the book"))
        #expect(!text.contains("the house"))
        #expect(!text.contains("the spoon"))
        // The German only in the Lösung (behind the fold), never in a prompt: once per pass.
        let passes = layout.writingTables.count
        #expect(text.components(separatedBy: "der Hund").count - 1 == passes)
        let table = try #require(layout.writingTable(pass: 1))
        let raster = try Self.raster(data, page: 0)
        for row in table.rows {
            let pixel = raster.pixel(x: row.pictureCell!.midX, y: row.pictureCell!.midY)
            if Self.words[row.word].german == "das Buch" {
                #expect(!(pixel.r > 200 && pixel.g < 80))
            } else {
                #expect(pixel.r > 200 && pixel.g < 80 && pixel.b < 80)
            }
        }
    }

    // MARK: - Helpers

    static func solid(red: CGFloat, side: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: red, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        return ctx.makeImage()!
    }

    static func png(_ image: CGImage) -> Data {
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
        return out as Data
    }

    struct Raster {
        let ctx: CGContext
        let scale: CGFloat

        /// The colour at a page-local point (top-left origin, y down).
        func pixel(x: CGFloat, y: CGFloat) -> (r: Int, g: Int, b: Int) {
            let bytes = ctx.data!.assumingMemoryBound(to: UInt8.self)
            let column = Int(x * scale)
            let row = Int(y * scale)
            let offset = row * ctx.bytesPerRow + column * 4
            return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
        }
    }

    static func raster(_ data: Data, page: Int, scale: CGFloat = 2) throws -> Raster {
        let provider = try #require(CGDataProvider(data: data as CFData))
        let document = try #require(CGPDFDocument(provider))
        let pdfPage = try #require(document.page(at: page + 1))
        let box = pdfPage.getBoxRect(.mediaBox)
        let width = Int(box.width * scale)
        let height = Int(box.height * scale)
        let ctx = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                         bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.scaleBy(x: scale, y: scale)
        ctx.drawPDFPage(pdfPage)
        return Raster(ctx: ctx, scale: scale)
    }
}
