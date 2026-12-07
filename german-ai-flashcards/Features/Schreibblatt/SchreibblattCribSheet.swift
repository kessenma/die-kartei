//
//  SchreibblattCribSheet.swift
//  german-ai-flashcards
//
//  Spickzettel · Crib sheet: the sheet's words in a small table that floats over the page, so the
//  German is never a scroll back to the Vorlage away. iPad only, like the canvas it floats on.
//
//   • It follows the pen: the row being written is marked, in whichever table it is, and the list
//     scrolls (animated) to keep it in view. The row is the guardrail's (`SchreibblattPenFollower`,
//     shared with the live pictures): a stroke counts for the row holding most of its upper half,
//     so a descender hanging into the next row does not move it, and a new row takes over only
//     once the pen has stayed there 0.7 s (another table at once). Dots (an umlaut, an i) never
//     move it. The mark, the words and the picture crossfade (`SchreibblattMotion`).
//   • Dragged by its title strip only, so a Pencil writing near it never moves it; it stays where
//     it is let go, as a place in the free space (`schreibblatt.cribX`/`cribY`, 0 to 1), so it
//     stays on screen through rotation and full screen.
//   • Until it is first dragged it places itself (`SchreibblattCribPlacement.origin`): where it
//     covers no table at the current fit, else the corner covering the fewest rows and least ink.
//     Decided again when the fit changes (rotation, full screen, a pinch) or the panel grows (a
//     picture comes), never on a plain scroll, so it does not hop while being read.
//   • Folded, it is two rows: the one being written and the next, which is the one to look up
//     after finishing a word.
//   • Closed with its ×; the top bar's button, the full-screen bar's and the dock's gear bring it
//     back (`schreibblatt.crib`, on by default).
//
//  An overlay on the canvas, inside the dock's strip, floated with `.offset` rather than laid out:
//  a positioned child would make the container claim all the space.
//
//  On an Abruf sheet ("Deutsch verdecken") the Spickzettel starts hidden and has no switch: it is
//  the answer. Aufdecken on the dock (`SchreibblattRecallDock`) shows it for the table being
//  written, with ✓ / ✗ per row for the learner's own check; Verdecken, its ×, or moving on to
//  another table hides it again.
//
//  Bilder (docs/SCHREIBBLATT.md ▸ Bilder): with pictures on and the Spickzettel as their place, the
//  picture of the word to write (`SchreibblattSheetPictures.cribWord`, chosen by
//  `.schreibblattLivePictures`) sits at the top; folded, the picture and that word. The title
//  strip's picture button holds the live picture settings.
//
//  See docs/SCHREIBBLATT.md ▸ Spickzettel and ▸ Abruf.
//

import SwiftUI

extension View {
    /// The crib sheet over a Schreibblatt canvas. Apply it to the canvas, before `.pencilRail`, so
    /// it floats over the page and never over the dock's strip.
    func schreibblattCribSheet(layout: SchreibblattLayout, board: PencilBoard,
                               follow: SchreibblattPenFollower,
                               recall: SchreibblattCribRecall? = nil,
                               pictures: SchreibblattSheetPictures? = nil) -> some View {
        modifier(SchreibblattCribSheet(layout: layout, board: board, follow: follow, recall: recall,
                                       pictures: pictures))
    }
}

/// The crib sheet on an Abruf sheet: shown only while a table is uncovered, with the marks.
struct SchreibblattCribRecall {
    /// The writing table uncovered (1-based); nil while the German is covered.
    var table: Int?
    var marks: SchreibblattRecallMarks
    /// (table, row, right or nil to take it back)
    var onMark: (Int, Int, Bool?) -> Void
    var onCover: () -> Void
}

enum SchreibblattCrib {
    /// Shown or not. On until the learner closes it.
    static let shownKey = "schreibblatt.crib"
    static let foldedKey = "schreibblatt.cribFolded"
    static let xKey = "schreibblatt.cribX"
    static let yKey = "schreibblatt.cribY"

    /// A stroke smaller than this both ways is a dot, not a letter: it does not move the mark.
    static let dotSize: CGFloat = SchreibblattPenRow.dotSize
}

private struct SchreibblattCribSheet: ViewModifier {
    let layout: SchreibblattLayout
    let board: PencilBoard
    /// The row the pen is in, past the guardrail (shared with the live pictures).
    let follow: SchreibblattPenFollower
    let recall: SchreibblattCribRecall?
    let pictures: SchreibblattSheetPictures?

    @AppStorage(SchreibblattCrib.shownKey) private var shown = true
    @AppStorage(SchreibblattPictureKeys.size) private var pictureSize: SchreibblattPictureSize = .medium
    @AppStorage(SchreibblattCrib.foldedKey) private var folded = false
    /// Where the panel sits in the space it can move in: 0 is the leading/top edge, 1 the other.
    /// Nil until the learner drags it: then it places itself (`autoOrigin`).
    @AppStorage(SchreibblattCrib.xKey) private var unitX: Double?
    @AppStorage(SchreibblattCrib.yKey) private var unitY: Double?
    /// Its own place before it is dragged, and what that place was chosen for.
    @State private var autoOrigin: CGPoint?
    @State private var placedFor: Placed?

    @State private var area: CGSize = .zero
    @State private var panelSize: CGSize = .zero
    /// While the title strip is dragged: the panel's top-left, following the finger.
    @State private var dragOrigin: CGPoint?
    @State private var dragStart: CGPoint = .zero

    /// The row the pen is on; nil until it writes in a table.
    private var row: Int? { follow.current?.row }

    private static let margin: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { area = $0 }
            .overlay(alignment: .topLeading) {
                // A finished sheet is not being written on, so nothing needs looking up.
                if isShown, !board.isLocked, !layout.words.isEmpty {
                    CribPanel(words: layout.words, row: row, folded: recall == nil ? $folded : .constant(false),
                              maxListHeight: max(120, area.height * 0.55),
                              recall: recall, picture: picture, pictureMenu: recall == nil && pictures != nil,
                              onDrag: drag, onDragEnd: drop, onClose: close)
                        .fixedSize()
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { panelSize = $0 }
                        .offset(x: origin.x, y: origin.y)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .animation(.easeOut(duration: 0.2), value: isShown)
            .onChange(of: board.viewSettles) { place() }
            .onChange(of: area) { place() }
            .onChange(of: panelSize) { place() }
            .onAppear { DispatchQueue.main.async { place() } }
    }

    /// The picture at the top: the word the live pictures chose for the Spickzettel, if it has one.
    private var picture: CribPicture? {
        guard recall == nil, let pictures, let index = pictures.cribWord,
              let image = pictures.image(word: index, in: layout) else { return nil }
        return CribPicture(image: image, word: layout.words[index], side: pictureSize.side)
    }

    /// An Abruf sheet shows it only while a table is uncovered; any other sheet as the switch says.
    private var isShown: Bool {
        if let recall { return recall.table != nil }
        return shown
    }

    // MARK: Placing it

    /// The room the panel's top-left can move in, inside the margins.
    private var room: CGSize {
        CGSize(width: max(0, area.width - panelSize.width - Self.margin * 2),
               height: max(0, area.height - panelSize.height - Self.margin * 2))
    }

    private var origin: CGPoint {
        if let dragOrigin { return clamped(dragOrigin) }
        if let unitX, let unitY {
            return CGPoint(x: Self.margin + room.width * unitX, y: Self.margin + room.height * unitY)
        }
        // Top right until it has placed itself.
        return clamped(autoOrigin ?? CGPoint(x: Self.margin + room.width, y: Self.margin))
    }

    /// What the default place was chosen for: the screen, the zoom and the panel's size.
    struct Placed: Equatable {
        var area: CGSize
        var zoom: CGFloat
        var panel: CGSize
    }

    /// Its default place (`SchreibblattCribPlacement`), for a crib never dragged: again when the
    /// fit changes or the panel outgrows the size it was placed for; a scroll or a smaller panel
    /// (a word without a picture) keeps it where it is.
    private func place() {
        guard unitX == nil || unitY == nil, area.width > 0, panelSize.width > 0,
              let viewport = board.currentViewport else { return }
        if let placedFor, placedFor.area == area, abs(placedFor.zoom - viewport.zoom) < 0.001,
           panelSize.width <= placedFor.panel.width + 0.5, panelSize.height <= placedFor.panel.height + 0.5 {
            return
        }
        let panel = CGSize(width: max(panelSize.width, placedFor?.area == area ? placedFor?.panel.width ?? 0 : 0),
                           height: max(panelSize.height, placedFor?.area == area ? placedFor?.panel.height ?? 0 : 0))
        let tables = layout.tables.map { table in
            SchreibblattCribPlacement.Table(frame: viewport.onScreen(table.frame.union(table.labelFrame)),
                                            rows: table.rows.map { viewport.onScreen($0.frame) },
                                            isVorlage: table.isVorlage)
        }
        let ink = board.inkBounds(in: viewport.visibleSheetRect).map(viewport.onScreen)
        let spot = SchreibblattCribPlacement.origin(panel: panel, area: area, margin: Self.margin,
                                                    tables: tables, ink: ink)
        let first = placedFor == nil
        placedFor = Placed(area: area, zoom: viewport.zoom, panel: panel)
        guard spot != autoOrigin else { return }
        if first {
            autoOrigin = spot
        } else {
            withAnimation(.easeOut(duration: 0.25)) { autoOrigin = spot }
        }
    }

    private func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, Self.margin), Self.margin + room.width),
                y: min(max(point.y, Self.margin), Self.margin + room.height))
    }

    private func drag(_ value: DragGesture.Value) {
        if dragOrigin == nil { dragStart = origin }
        dragOrigin = CGPoint(x: dragStart.x + value.translation.width, y: dragStart.y + value.translation.height)
    }

    private func drop(_ value: DragGesture.Value) {
        let landed = clamped(CGPoint(x: dragStart.x + value.translation.width,
                                     y: dragStart.y + value.translation.height))
        unitX = room.width > 0 ? Double((landed.x - Self.margin) / room.width) : 0
        unitY = room.height > 0 ? Double((landed.y - Self.margin) / room.height) : 0
        dragOrigin = nil
    }

    private func close() {
        if let recall {
            recall.onCover()
            return
        }
        shown = false
        board.announce("Spickzettel aus · Crib sheet off. The list button brings it back.",
                       symbol: "list.bullet.rectangle")
    }
}

// MARK: - The panel

/// The word picture at the top of the Spickzettel.
struct CribPicture: Equatable {
    let image: CGImage
    let word: SchreibblattWord
    let side: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.image === rhs.image && lhs.word == rhs.word && lhs.side == rhs.side
    }
}

private struct CribPanel: View {
    let words: [SchreibblattWord]
    let row: Int?
    @Binding var folded: Bool
    let maxListHeight: CGFloat
    let recall: SchreibblattCribRecall?
    let picture: CribPicture?
    /// The title strip's picture button (not on an Abruf sheet).
    let pictureMenu: Bool
    let onDrag: (DragGesture.Value) -> Void
    let onDragEnd: (DragGesture.Value) -> Void
    let onClose: () -> Void

    @State private var listHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var crossfade: Animation { SchreibblattMotion.crossfade(reduceMotion: reduceMotion) }

    private var width: CGFloat { recall == nil ? 310 : 380 }
    private var accent: Color { SchreibblattTile.tint }

    var body: some View {
        VStack(spacing: 0) {
            titleStrip
            Divider()
            if let picture {
                // One place for the picture: the next word's fades in over the last one's as it
                // fades out (a ZStack, so both stay put; in a VStack the panel would grow).
                ZStack(alignment: .topLeading) {
                    pictureBlock(picture)
                        .id(picture.word.id)
                        .transition(.opacity)
                }
                if !folded { rule }
            }
            if folded, picture != nil {
                // Folded with a picture: the picture and its word are the whole crib.
                EmptyView()
            } else if folded {
                // Two places that keep their identity while their words change, so moving on
                // crossfades the words in place instead of sliding rows in and out.
                VStack(spacing: 0) {
                    ForEach(Array(foldedRows.enumerated()), id: \.offset) { place, index in
                        wordRow(index)
                        if place < foldedRows.count - 1 { rule }
                    }
                }
            } else {
                list
            }
        }
        .frame(width: width)
        .animation(crossfade, value: picture)
        .animation(crossfade, value: row)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(recall == nil ? "Spickzettel, crib sheet" : "Spickzettel, the German uncovered to check")
    }

    /// The row being written and the next one: after a word, the next is the one to look up.
    private var foldedRows: [Int] {
        let current = min(row ?? 0, words.count - 1)
        return current + 1 < words.count ? [current, current + 1] : [current]
    }

    // MARK: Title strip (the handle)

    private var titleStrip: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
            VStack(alignment: .leading, spacing: 0) {
                Text(recall?.table.map { "Tabelle \($0) · aufgedeckt" } ?? "Spickzettel")
                    .font(.subheadline.weight(.semibold))
                Text(recall != nil ? "Mark each word ✓ or ✗"
                     : row.map { "Crib sheet · \($0 + 1) of \(words.count)" } ?? "Crib sheet · drag to move")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 4)
            if pictureMenu {
                SchreibblattPictureMenu()
            }
            if recall == nil {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { folded.toggle() }
                } label: {
                    Image(systemName: folded ? "chevron.down" : "chevron.up")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(folded ? "Show every word" : "Fold to the word being written")
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(recall == nil ? "Close the crib sheet" : "Cover the German")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        // Global space: the panel moves under the finger, so its own space would move too.
        .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .onChanged(onDrag)
            .onEnded(onDragEnd))
    }

    // MARK: The picture

    /// The word's picture with the word beside it: the German to copy, its English under it.
    private func pictureBlock(_ picture: CribPicture) -> some View {
        HStack(spacing: 12) {
            Image(decorative: picture.image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(width: picture.side, height: picture.side)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(picture.word.german)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(picture.word.english)
                    .font(.caption)
                    .foregroundStyle(Self.secondaryInk)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bild · Picture: \(picture.word.german), \(picture.word.english)")
    }

    // MARK: The words

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(words.indices, id: \.self) { index in
                        wordRow(index)
                            .id(index)
                        if index < words.count - 1 { rule }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(max(listHeight, 1), maxListHeight))
            // Only ever a confirmed row (the guardrail), so a stray descender never scrolls it.
            .onChange(of: row) { _, row in
                guard let row, listHeight > maxListHeight else { return }
                if reduceMotion {
                    proxy.scrollTo(row, anchor: .center)
                } else {
                    withAnimation(.easeInOut(duration: SchreibblattPenRow.crossfade)) { proxy.scrollTo(row, anchor: .center) }
                }
            }
        }
    }

    /// Plain colours, not `.secondary` or `Divider`: hierarchical styles over the material are drawn
    /// vibrant, and inside the scroll view that vibrancy has nothing to blend with and vanishes.
    private static let secondaryInk = Color.primary.opacity(0.6)

    private var rule: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.1))
            .frame(height: 0.5)
            .padding(.leading, 10)
    }

    private func wordRow(_ index: Int) -> some View {
        let word = words[index]
        let isCurrent = index == row
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(word.english)
                .font(.caption)
                .foregroundStyle(Self.secondaryInk)
                .lineLimit(2)
                .frame(width: 96, alignment: .leading)
                .contentTransition(.opacity)
            Text(word.german)
                .font(.callout.weight(isCurrent ? .semibold : .medium))
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
            if let recall, let table = recall.table {
                let mark = recall.marks.mark(table: table, row: index)
                HStack(spacing: 2) {
                    markButton(right: true, chosen: mark == true) { recall.onMark(table, index, mark == true ? nil : true) }
                    markButton(right: false, chosen: mark == false) { recall.onMark(table, index, mark == false ? nil : false) }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isCurrent ? accent.opacity(0.18) : .clear)
        .overlay(alignment: .leading) {
            // Faded, not removed: the mark crossfades from row to row.
            accent.frame(width: 3).opacity(isCurrent ? 1 : 0)
        }
        .accessibilityElement(children: recall == nil ? .combine : .contain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    /// ✓ or ✗ for one row of an uncovered table; tapping the chosen one takes it back.
    private func markButton(right: Bool, chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: right ? (chosen ? "checkmark.circle.fill" : "checkmark.circle")
                                    : (chosen ? "xmark.circle.fill" : "xmark.circle"))
                .font(.title3)
                .foregroundStyle(chosen ? (right ? Color.green : Color.red) : Self.secondaryInk)
                .frame(width: 34, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(right ? "Right" : "Wrong")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
