//
//  SchreibblattPictureRules.swift
//  german-ai-flashcards
//
//  Bilder · Pictures on the Schreibblatt: a picture of the word while it is written, to tie the
//  word to its meaning. Four ways, each a setting (docs/SCHREIBBLATT.md ▸ Bilder):
//   1. Spickzettel: the current row's picture at the top of the floating crib sheet.
//   2. Am Rand: a small picture in the free paper beside the row being written.
//   3. Bildspalte: a picture column in the Vorlage, drawn by the renderer (screen and PDF), frozen.
//   4. Abruf: the prompt cell shows the picture (Bild + Englisch, or Nur Bild), frozen.
//
//  This file is the pure half: the settings' values and keys, where a live picture goes
//  (`SchreibblattPictureSpot.resolve`, `SchreibblattLayout.pictureMarginSlot`), which row's
//  picture shows (`SchreibblattPictureTiming.row`), and which file is a word's picture
//  (`SchreibblattPictureSource.choose`). Foundation and CoreGraphics only (DieKarteiCore), though
//  Android shows no pictures yet. Tested in `SchreibblattPictureTests`.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// The `@AppStorage` keys. The live ones are screen preferences (change any time, from the setup
/// screen, the gear ▸ Blatt and the Spickzettel's picture button); the frozen ones only say what
/// the next sheet is made with (`SchreibblattSheet.pictureColumn`, `.recallCueRaw`).
nonisolated enum SchreibblattPictureKeys {
    /// The master switch. Off by default: a new behaviour.
    static let enabled = "schreibblatt.pictures"
    static let spot = "schreibblatt.pictureSpot"
    static let size = "schreibblatt.pictureSize"
    static let timing = "schreibblatt.pictureTiming"
    /// Frozen on the next sheet made: the Vorlage's picture column.
    static let column = "schreibblatt.pictureColumn"
    /// Frozen on the next Abruf sheet made: what the prompt cell shows.
    static let recallCue = "schreibblatt.recallCue"
}

// MARK: - Abruf's prompt

/// What an Abruf sheet's prompt cell shows. Frozen on the sheet (`SchreibblattSheet.recallCueRaw`)
/// because the picture widens the English column. A word without a picture always gets its English.
nonisolated enum SchreibblattRecallCue: String, CaseIterable, Identifiable, Sendable {
    case english
    case pictureAndEnglish
    case pictureOnly

    var id: String { rawValue }

    init(raw: String?) {
        self = raw.flatMap(Self.init(rawValue:)) ?? .english
    }

    var showsPicture: Bool { self != .english }

    var title: String {
        switch self {
        case .english: "Englisch"
        case .pictureAndEnglish: "Bild + Englisch"
        case .pictureOnly: "Nur Bild"
        }
    }

    var english: String {
        switch self {
        case .english: "the English"
        case .pictureAndEnglish: "picture and English"
        case .pictureOnly: "picture only"
        }
    }
}

// MARK: - Where a live picture goes

/// Wo · Where. `auto` is the screen-size rule: beside the row when the free paper there fits the
/// picture at the current zoom, else in the Spickzettel.
nonisolated enum SchreibblattPictureSpot: String, CaseIterable, Identifiable, Sendable {
    case auto
    case crib
    case margin
    case both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "Automatisch"
        case .crib: "Spickzettel"
        case .margin: "Am Rand"
        case .both: "Beides"
        }
    }

    /// For a narrow segmented control (the gear's popover).
    var shortTitle: String { self == .auto ? "Auto" : title }

    var english: String {
        switch self {
        case .auto: "where it fits"
        case .crib: "crib sheet"
        case .margin: "beside the row"
        case .both: "both"
        }
    }

    /// Where the picture shows, given whether the free paper beside the row fits it. Am Rand (and
    /// Beides) with no room falls back to the Spickzettel: the picture never covers a table.
    struct Placement: Equatable, Sendable {
        var crib: Bool
        var margin: Bool
    }

    static func resolve(_ choice: SchreibblattPictureSpot, marginFits: Bool) -> Placement {
        switch choice {
        case .crib: Placement(crib: true, margin: false)
        case .auto, .margin: marginFits ? Placement(crib: false, margin: true) : Placement(crib: true, margin: false)
        case .both: Placement(crib: true, margin: marginFits)
        }
    }
}

/// Größe · Size, in screen points (the picture keeps its size whatever the zoom).
nonisolated enum SchreibblattPictureSize: String, CaseIterable, Identifiable, Sendable {
    case small, medium, large

    var id: String { rawValue }

    var side: CGFloat {
        switch self {
        case .small: 56
        case .medium: 84
        case .large: 120
        }
    }

    /// Am Rand shrinks a picture to fit the margin, never below this (screen points): an upright
    /// page fitted to its width leaves ~46-65 pt of margin on screen, too little for Klein.
    static let floor: CGFloat = 36
    /// The room kept around a shrunk picture, each side (a picture at its size keeps 8): on an
    /// iPad Pro 11 or Air 11 upright the 40 pt margin is ~50-51 pt on screen, so 36 + 2 × 8 would
    /// miss by a point.
    static let shrunkGap: CGFloat = 6

    var title: String {
        switch self {
        case .small: "Klein"
        case .medium: "Mittel"
        case .large: "Groß"
        }
    }
}

// MARK: - Which row's picture

/// Wann · When.
nonisolated enum SchreibblattPictureTiming: String, CaseIterable, Identifiable, Sendable {
    /// Vor der Zeile: the next row's picture shows once the row before is written and the pen
    /// rests, so it is there before the word is begun. At the start of a table, its first row.
    case beforeRow
    /// Beim Schreiben: the row the pen is writing in, from its first stroke there.
    case whileWriting

    var id: String { rawValue }

    var title: String {
        switch self {
        case .beforeRow: "Vor der Zeile"
        case .whileWriting: "Beim Schreiben"
        }
    }

    var english: String {
        switch self {
        case .beforeRow: "before the row"
        case .whileWriting: "while writing"
        }
    }

    /// How long the pen rests after a row before "Vor der Zeile" moves on to the next one. A
    /// word's strokes come well under a second apart; a finished word is followed by a look at
    /// the next one.
    static let pause: TimeInterval = 1.2

    /// The row of the current table whose picture shows (its place in the table), or nil for none.
    /// - `penRow`: the row of the pen's newest stroke, when that stroke is in this table.
    /// - `penRowWritten`: that row has writing in it (`SchreibblattLayout.writtenRows`).
    /// - `paused`: the pen has rested `pause` since that stroke.
    /// - `written`: the table's written rows, for a table the pen has not written in yet.
    static func row(_ timing: SchreibblattPictureTiming, rowCount: Int, penRow: Int?, penRowWritten: Bool,
                    paused: Bool, written: Set<Int>) -> Int? {
        guard rowCount > 0 else { return nil }
        switch timing {
        case .whileWriting:
            return penRow.flatMap { (0..<rowCount).contains($0) ? $0 : nil }
        case .beforeRow:
            guard let penRow, (0..<rowCount).contains(penRow) else {
                // Not written in yet (or come back to): the first row still to write.
                return (0..<rowCount).first { !written.contains($0) }
            }
            if paused, penRowWritten, penRow + 1 < rowCount { return penRow + 1 }
            return penRow
        }
    }
}

// MARK: - Which file

/// A word's picture: the card's own picture first, else the newest Bildermappe picture of the
/// word (`WordArtKey`). Nil: no picture, and nothing is shown (no empty box).
nonisolated enum SchreibblattPictureSource {
    struct Artwork: Equatable, Sendable {
        var createdAt: Date
        var url: URL
    }

    static func choose(cardPicture: URL?, artworks: [Artwork]) -> URL? {
        cardPicture ?? artworks.max { $0.createdAt < $1.createdAt }?.url
    }

    /// "6 von 10 Wörtern haben ein Bild", with the English under it.
    static func countLine(withPicture: Int, of total: Int) -> (german: String, english: String) {
        if total == 1 {
            return withPicture == 1 ? ("Das Wort hat ein Bild", "The word has a picture")
                : ("Das Wort hat kein Bild", "The word has no picture")
        }
        return ("\(withPicture) von \(total) Wörtern haben ein Bild",
                "\(withPicture) of \(total) words have a picture")
    }
}

// MARK: - Am Rand: the free paper beside a row

nonisolated extension SchreibblattLayout {

    /// Where a picture `side` screen points square goes beside `row` of `table`, in sheet space, or
    /// nil when it does not fit: the free paper left of the table (preferred: a right hand rests to
    /// the right of the pen), else right of it, up to the next table or the edge of the screen,
    /// with `gap` screen points to spare on both sides. `visible` is the part of the sheet on
    /// screen, `zoom` its scale; the picture never touches a table (or its label) or a stroke in
    /// `avoid`, and the row must be on screen. Rotation, full screen and zoom change `visible` and
    /// `zoom`, which is how "Automatisch" follows the screen.
    func pictureMarginSlot(table: Table, row: Row, visible: CGRect, zoom: CGFloat, side: CGFloat,
                           gap: CGFloat = 8, avoid: [CGRect] = []) -> CGRect? {
        guard zoom > 0, side > 0, !visible.isNull, !visible.isEmpty,
              row.frame.maxY > visible.minY, row.frame.minY < visible.maxY else { return nil }
        let s = side / zoom
        let g = gap / zoom
        guard visible.height >= s + g * 2 else { return nil }
        let y = min(max(row.frame.midY - s / 2, visible.minY + g), visible.maxY - g - s)
        let band = CGRect(x: -CGFloat.greatestFiniteMagnitude / 4, y: y,
                          width: CGFloat.greatestFiniteMagnitude / 2, height: s)
        let others = tables.filter { $0.id != table.id }.map { $0.frame.union($0.labelFrame) }
        let inBand = others.filter { $0.intersects(band) }

        let leftEdge = max(visible.minX, inBand.filter { $0.maxX <= table.frame.minX }.map(\.maxX).max() ?? -.infinity)
        let rightEdge = min(visible.maxX, inBand.filter { $0.minX >= table.frame.maxX }.map(\.minX).min() ?? .infinity)

        var candidates: [CGRect] = []
        if table.frame.minX - leftEdge >= s + g * 2 {
            candidates.append(CGRect(x: table.frame.minX - g - s, y: y, width: s, height: s))
        }
        if rightEdge - table.frame.maxX >= s + g * 2 {
            candidates.append(CGRect(x: table.frame.maxX + g, y: y, width: s, height: s))
        }
        let mine = table.frame.union(table.labelFrame)
        return candidates.first { slot in
            !slot.intersects(mine)
                && !others.contains { $0.intersects(slot) }
                && !avoid.contains { !$0.isNull && $0.intersects(slot) }
        }
    }

    /// Am Rand's slot: the picture at `side` (`pictureMarginSlot`) when it fits; else as big as the
    /// free paper beside the row allows (`shrunkGap` to spare), left side first, but never below
    /// `floor` screen points; nil when not even that fits (then the picture goes to the
    /// Spickzettel). What makes Am Rand (and Automatisch) work on an upright page fitted to its
    /// width, whose 40 pt margin is too narrow for Klein. The sheet's layout never changes: only
    /// the picture shrinks.
    func pictureMarginFit(table: Table, row: Row, visible: CGRect, zoom: CGFloat, side: CGFloat,
                          floor: CGFloat = SchreibblattPictureSize.floor, gap: CGFloat = 8,
                          shrunkGap: CGFloat = SchreibblattPictureSize.shrunkGap,
                          avoid: [CGRect] = []) -> CGRect? {
        if let slot = pictureMarginSlot(table: table, row: row, visible: visible, zoom: zoom, side: side,
                                        gap: gap, avoid: avoid) {
            return slot
        }
        guard zoom > 0, floor > 0, floor < side, !visible.isNull, !visible.isEmpty else { return nil }
        // The room left and right of the table in the band of a floor-sized picture, on screen.
        let s = floor / zoom
        let y = min(max(row.frame.midY - s / 2, visible.minY), visible.maxY - s)
        let band = CGRect(x: -CGFloat.greatestFiniteMagnitude / 4, y: y,
                          width: CGFloat.greatestFiniteMagnitude / 2, height: s)
        let inBand = tables.filter { $0.id != table.id }.map { $0.frame.union($0.labelFrame) }.filter { $0.intersects(band) }
        let leftEdge = max(visible.minX, inBand.filter { $0.maxX <= table.frame.minX }.map(\.maxX).max() ?? -.infinity)
        let rightEdge = min(visible.maxX, inBand.filter { $0.minX >= table.frame.maxX }.map(\.minX).min() ?? .infinity)
        let g = min(gap, shrunkGap)
        let rooms = [(table.frame.minX - leftEdge) * zoom - g * 2, (rightEdge - table.frame.maxX) * zoom - g * 2]
        var sizes: [CGFloat] = rooms.map { min(side, $0.rounded(.down)) }.filter { $0 >= floor && $0 < side }
        sizes.append(floor)
        for size in sizes {
            if let slot = pictureMarginSlot(table: table, row: row, visible: visible, zoom: zoom, side: size,
                                            gap: g, avoid: avoid) {
                return slot
            }
        }
        return nil
    }
}
