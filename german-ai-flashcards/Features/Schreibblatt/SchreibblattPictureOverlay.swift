//
//  SchreibblattPictureOverlay.swift
//  german-ai-flashcards
//
//  Bilder · Pictures while writing, on the iPad (docs/SCHREIBBLATT.md ▸ Bilder): the picture of the
//  word being written, live, either in the Spickzettel or Am Rand (in the free paper beside the
//  row), as the learner's settings say. This file:
//   • `SchreibblattSheetPictures`: one sheet's pictures, looked up and decoded off the main thread
//     once (also what the paper draws for a Bildspalte or an Abruf picture prompt);
//   • `.schreibblattLivePictures`: which row's picture shows (`SchreibblattPictureTiming`, on the
//     row the guardrail confirmed: `SchreibblattPenFollower`), where (`SchreibblattPictureSpot`,
//     from the free margin at the current zoom), and the margin picture, which crossfades from row
//     to row (fades out at the old spot, in at the new one; never slides);
//   • the controls: the Spickzettel's picture menu and the gear's rows, bound to the same keys as
//     the setup screen (`SchreibblattPictureKeys`).
//  The picture is an overlay over the canvas, never in it: it takes no touches and never covers a
//  table or a stroke (`SchreibblattLayout.pictureMarginFit`, which shrinks it to fit a narrow
//  margin, never below `SchreibblattPictureSize.floor`).
//

import SwiftData
import SwiftUI

// MARK: - One sheet's pictures

@MainActor
@Observable
final class SchreibblattSheetPictures {
    /// Each word's picture file, for the PDF (decoded when someone shares).
    private(set) var sources: [UUID: URL] = [:]
    /// The thumbnails; nil until loaded, or when no word has a picture.
    private(set) var set: SchreibblattPictureSet?
    /// The word (index into the layout's words) whose picture the Spickzettel shows; nil for none.
    var cribWord: Int?
    private var loadedWords: [UUID]?

    /// Look the words' pictures up and decode them off the main thread. Once per sheet; again only
    /// with `force` (pictures were made since).
    func load(_ words: [SchreibblattWord], in context: ModelContext, force: Bool = false) async {
        let ids = words.map(\.id)
        guard force || loadedWords != ids else { return }
        loadedWords = ids
        let found = SchreibblattPictureLookup.sources(for: words, in: context)
        sources = found
        guard !found.isEmpty else {
            set = nil
            return
        }
        let loaded = await Task.detached(priority: .userInitiated) { SchreibblattPictureSet.load(found) }.value
        set = loaded.isEmpty ? nil : loaded
    }

    func image(word index: Int, in layout: SchreibblattLayout) -> CGImage? {
        guard layout.words.indices.contains(index) else { return nil }
        return set?.image(for: layout.words[index].id)
    }

    /// What the paper draws: the thumbnails, for a sheet whose paper has picture cells.
    func paperSet(for layout: SchreibblattLayout) -> SchreibblattPictureSet? {
        SchreibblattDocument.printsPictures(layout) ? set : nil
    }
}

// MARK: - Live: which row, and where

extension View {
    /// The live picture over a sheet's canvas: Am Rand beside the row, and which word the
    /// Spickzettel shows (`pictures.cribWord`). Apply before the crib sheet and `.pencilRail`.
    /// `active`: the master switch is on and the sheet is not an Abruf sheet.
    func schreibblattLivePictures(layout: SchreibblattLayout, board: PencilBoard,
                                  pictures: SchreibblattSheetPictures, follow: SchreibblattPenFollower,
                                  active: Bool) -> some View {
        modifier(SchreibblattLivePicture(layout: layout, board: board, pictures: pictures, follow: follow,
                                         active: active))
    }
}

private struct SchreibblattLivePicture: ViewModifier {
    let layout: SchreibblattLayout
    let board: PencilBoard
    let pictures: SchreibblattSheetPictures
    /// The row the pen is in, past the guardrail (shared with the Spickzettel).
    let follow: SchreibblattPenFollower
    let active: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SchreibblattPictureKeys.spot) private var spot: SchreibblattPictureSpot = .auto
    @AppStorage(SchreibblattPictureKeys.size) private var size: SchreibblattPictureSize = .medium
    @AppStorage(SchreibblattPictureKeys.timing) private var timing: SchreibblattPictureTiming = .beforeRow

    /// The row whose picture shows.
    @State private var target: Target?
    /// The free paper beside that row fits the picture at the zoom when the view last settled.
    @State private var marginFits = false
    /// The pen's strokes around that row: the margin picture never covers one.
    @State private var avoid: [CGRect] = []

    struct Target: Hashable {
        var table: Int
        var row: Int
        var word: Int
    }

    private static let gap: CGFloat = 8

    private var isOn: Bool { active && !board.isLocked }

    private var placement: SchreibblattPictureSpot.Placement {
        SchreibblattPictureSpot.resolve(spot, marginFits: marginFits)
    }

    func body(content: Content) -> some View {
        let shown: Target? = isOn && placement.margin ? target : nil
        let watched = watchSettings(watchBoard(content.overlay(alignment: .topLeading) { margin(shown) }))
        // A new row's picture crossfades: the old one fades out where it was while the new one
        // fades in at its own row (each is its own view, `.id(shown)`), so it never slides.
        return watched.animation(SchreibblattMotion.crossfade(reduceMotion: reduceMotion), value: shown)
    }

    /// The margin picture for `shown`, placed by the viewport every frame of a scroll.
    @ViewBuilder
    private func margin(_ shown: Target?) -> some View {
        if let shown, let image = pictures.image(word: shown.word, in: layout),
           let table = layout.tables.first(where: { $0.id == shown.table }),
           table.rows.indices.contains(shown.row) {
            let row = table.rows[shown.row]
            let side = size.side
            let avoid = self.avoid
            SchreibblattViewportReader(board: board) { viewport in
                marginPicture(image, table: table, row: row, viewport: viewport, side: side, avoid: avoid)
            }
            .id(shown)
            .transition(.opacity)
            .allowsHitTesting(false)
        }
    }

    /// The pen, the dock's table, the view settling: look again.
    private func watchBoard(_ view: some View) -> some View {
        view
            .onAppear {
                if active { board.tracksViewport = true }
                // Once the canvas is laid out and fitted.
                DispatchQueue.main.async { recompute() }
            }
            .onDisappear { pictures.cribWord = nil }
            // A stroke moves `avoid`; the row itself changes only through the guardrail.
            .onChange(of: board.lastStroke) { recompute() }
            .onChange(of: follow.current) { recompute() }
            .onChange(of: follow.rested) { recompute() }
            .onChange(of: board.pages) { recompute() }
            .onChange(of: board.viewSettles) { recompute() }
            .onChange(of: board.strokeCount) { recompute() }
            .onChange(of: board.isLocked) { recompute() }
    }

    /// The settings and the pictures arriving: look again.
    private func watchSettings(_ view: some View) -> some View {
        view
            .onChange(of: active) {
                if active { board.tracksViewport = true }
                recompute()
            }
            .onChange(of: spot) { recompute() }
            .onChange(of: size) { recompute() }
            .onChange(of: timing) { recompute() }
            .onChange(of: pictures.set) { recompute() }
    }

    /// The picture at its slot on screen; nothing while the row is scrolled off or the slot is
    /// taken (the decision itself is made when the view settles, so a scroll never flickers it).
    @ViewBuilder
    private func marginPicture(_ image: CGImage, table: SchreibblattLayout.Table, row: SchreibblattLayout.Row,
                               viewport: PencilBoard.Viewport, side: CGFloat, avoid: [CGRect]) -> some View {
        if let slot = layout.pictureMarginFit(table: table, row: row, visible: viewport.visibleSheetRect,
                                               zoom: viewport.zoom, side: side, gap: Self.gap, avoid: avoid) {
            let rect = viewport.onScreen(slot)
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(width: rect.width, height: rect.height)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
                .offset(x: rect.minX, y: rect.minY)
                .accessibilityHidden(true)
        }
    }

    // MARK: Deciding

    private func recompute() {
        guard isOn, let found = findTarget() else {
            if target != nil { target = nil }
            if pictures.cribWord != nil { pictures.cribWord = nil }
            return
        }
        if target != found { target = found }
        let table = layout.tables[found.table]
        let row = table.rows[found.row]
        // Strokes in the row's band (a stroke reaching into the margin, say).
        let band = CGRect(x: 0, y: row.frame.minY - size.side * 2, width: layout.canvasSize.width,
                          height: row.frame.height + size.side * 4)
        let near = board.inkBounds(in: band)
        if avoid != near { avoid = near }
        var fits = false
        if let viewport = board.viewport {
            fits = layout.pictureMarginFit(table: table, row: row, visible: viewport.visibleSheetRect,
                                            zoom: viewport.zoom, side: size.side, gap: Self.gap, avoid: near) != nil
        }
        if marginFits != fits { marginFits = fits }
        let hasImage = pictures.image(word: found.word, in: layout) != nil
        let crib = SchreibblattPictureSpot.resolve(spot, marginFits: fits).crib
        let word = crib && hasImage ? found.word : nil
        if pictures.cribWord != word { pictures.cribWord = word }
    }

    /// The current writing table (the one the dock counts, else the one under the pen's newest
    /// stroke or showing most), and the row in it as the timing says. The pen's row is the one the
    /// guardrail confirmed (`follow.current`), and "Vor der Zeile"'s rest is its `rested`.
    private func findTarget() -> Target? {
        let stroke = board.lastStroke
        let table: SchreibblattLayout.Table?
        if let pass = board.pages?.current {
            table = layout.writingTable(pass: pass)
        } else if let visible = board.visibleSheetRect {
            table = layout.currentWritingTable(visible: visible, lastStroke: stroke)
        } else {
            table = nil
        }
        guard let table, !table.rows.isEmpty else { return nil }
        var penRow: Int?
        if let cell = follow.current, cell.table == table.id {
            penRow = cell.row
        }
        let reach = max(layout.paper.columnGap, layout.paper.cellPadding)
        let written = layout.writtenRows(of: table, ink: board.inkBounds(in: table.frame.insetBy(dx: -reach, dy: 0)))
        guard let row = SchreibblattPictureTiming.row(timing, rowCount: table.rows.count, penRow: penRow,
                                                      penRowWritten: penRow.map(written.contains) ?? false,
                                                      paused: follow.rested, written: written)
        else { return nil }
        return Target(table: table.id, row: row, word: table.rows[row].word)
    }
}

// MARK: - The controls

/// The Spickzettel's picture button: every live setting one tap away, bound to the same keys as
/// the setup screen and the gear. Each submenu's label carries its current value
/// ("Wo · Where: Automatisch"): a menu Picker's label shows no value of its own.
struct SchreibblattPictureMenu: View {
    @AppStorage(SchreibblattPictureKeys.enabled) private var enabled = false
    @AppStorage(SchreibblattPictureKeys.spot) private var spot: SchreibblattPictureSpot = .auto
    @AppStorage(SchreibblattPictureKeys.size) private var size: SchreibblattPictureSize = .medium
    @AppStorage(SchreibblattPictureKeys.timing) private var timing: SchreibblattPictureTiming = .beforeRow

    var body: some View {
        Menu {
            Toggle(isOn: $enabled) {
                Label(bi: "Bilder · Pictures", systemImage: "photo")
            }
            if enabled {
                Picker(selection: $spot) {
                    ForEach(SchreibblattPictureSpot.allCases) { BiText($0.title, $0.english).tag($0) }
                } label: {
                    Label { BiText(both: "Wo · Where: \(Self.unbroken(spot.title))", de: "Wo: \(Self.unbroken(spot.title))",
                                   en: "Where: \(Self.unbroken(spot.english))") } icon: { Image(systemName: "rectangle.lefthalf.inset.filled") }
                }
                .pickerStyle(.menu)
                Picker(selection: $size) {
                    ForEach(SchreibblattPictureSize.allCases) { Text($0.title).tag($0) }
                } label: {
                    Label { BiText(both: "Größe · Size: \(Self.unbroken(size.title))", de: "Größe: \(Self.unbroken(size.title))",
                                   en: "Size: \(Self.unbroken(size.title))") } icon: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                }
                .pickerStyle(.menu)
                Picker(selection: $timing) {
                    ForEach(SchreibblattPictureTiming.allCases) { BiText($0.title, $0.english).tag($0) }
                } label: {
                    Label { BiText(both: "Wann · When: \(Self.unbroken(timing.title))", de: "Wann: \(Self.unbroken(timing.title))",
                                   en: "When: \(Self.unbroken(timing.english))") } icon: { Image(systemName: "clock") }
                }
                .pickerStyle(.menu)
            }
        } label: {
            Image(systemName: enabled ? "photo.fill" : "photo")
                .font(.footnote.weight(.semibold))
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        #if os(iOS)
        // Several choices in a row without the menu closing on each.
        .menuActionDismissBehavior(.disabled)
        #endif
        .accessibilityLabel(enabled ? "Bilder, pictures on" : "Bilder, pictures off")
        .accessibilityHint("A picture of the word you are writing")
    }

    /// A value kept on one line ("Vor der Zeile"), so a narrow menu wraps after the label instead.
    private static func unbroken(_ value: String) -> String {
        value.replacingOccurrences(of: " ", with: "\u{00A0}")
    }
}

/// Bilder in the gear ▸ Blatt: the same live settings.
struct SchreibblattPictureGearRows: View {
    /// Abruf sheets show no live picture (their prompt may carry one, frozen on the sheet).
    var recall = false

    @AppStorage(SchreibblattPictureKeys.enabled) private var enabled = false
    @AppStorage(SchreibblattPictureKeys.spot) private var spot: SchreibblattPictureSpot = .auto
    @AppStorage(SchreibblattPictureKeys.size) private var size: SchreibblattPictureSize = .medium
    @AppStorage(SchreibblattPictureKeys.timing) private var timing: SchreibblattPictureTiming = .beforeRow

    var body: some View {
        Toggle(isOn: $enabled) {
            PencilSettingsLabel(String.bi("Bilder · Pictures"),
                                caption: recall
                                    ? "On an Abruf sheet the prompt shows the picture if the sheet was made with one."
                                    : "A picture of the word you are writing, in the Spickzettel or beside the row.")
        }
        if enabled && !recall {
            PencilSettingsRow(String.bi("Wo · Where"), caption: spot == .auto
                              ? "Beside the row when the paper there has room at this zoom, else in the Spickzettel."
                              : "Am Rand shrinks the picture to fit a narrow margin, and uses the Spickzettel where even a small one has no room.") {
                Picker("Where", selection: $spot) {
                    ForEach(SchreibblattPictureSpot.allCases) { Text($0.shortTitle).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            PencilSettingsRow(String.bi("Größe · Size")) {
                Picker("Size", selection: $size) {
                    ForEach(SchreibblattPictureSize.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            PencilSettingsRow(String.bi("Wann · When"), caption: timing == .beforeRow
                              ? "The next word's picture comes once you finish a row and lift the pen."
                              : "The picture comes once you are writing in the row.") {
                Picker("When", selection: $timing) {
                    ForEach(SchreibblattPictureTiming.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }
}
