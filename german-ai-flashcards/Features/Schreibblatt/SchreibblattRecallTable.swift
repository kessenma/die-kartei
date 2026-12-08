//
//  SchreibblattRecallTable.swift
//  german-ai-flashcards
//
//  Schreibblatt ▸ Abruf on the iPad, the Lösung table (docs/SCHREIBBLATT.md ▸ Abruf): each pass is
//  one table, "Englisch | Deutsch · aus dem Kopf | Lösung | ✓ ✗". The paper (rules, columns,
//  English, headings) is the one renderer's, as on every sheet; what changes with each tap is
//  drawn over it here, placed by the canvas's viewport (`PencilBoard.viewport`) so it scrolls and
//  zooms with the paper:
//   • the Lösung, covered (with an eye per row: a peek before anything is written counts as ✗)
//     until the table is uncovered, then the German beside the learner's ink;
//   • ✓ / ✗ per uncovered row (tapping the chosen one takes it back), a pale red row for a ✗;
//   • under a table: what is written or marked, and "Tabelle N aufdecken" or "Rest richtig".
//  The dock's eye uncovers (or covers again) the table being written (`PencilBoard.Pages.current`).
//
//  These are SwiftUI views over the canvas, not inside it, so a tap on them (finger or Pencil)
//  never reaches PencilKit and leaves no dot; everywhere else touches fall through to the canvas.
//  Marks are the sheet's (`SchreibblattRecallMarks`, keyed by pass and word); nothing reads the
//  handwriting and nothing here touches a card's schedule. The pure parts (orders, status line,
//  marks) are `Services/SchreibblattRecall.swift`.
//

import SwiftUI

struct SchreibblattRecallTable: ViewModifier {
    @Bindable var sheet: SchreibblattSheet
    let layout: SchreibblattLayout
    let board: PencilBoard
    let save: () -> Void

    /// Per pass, the words written in it (ink in the German cell), read when the ink changes.
    @State private var written: [Int: Set<Int>] = [:]

    func body(content: Content) -> some View {
        // Read here, so a mark or new ink redraws the overlay; the viewport, which changes every
        // frame of a scroll, only in the reader below.
        let marks = self.marks
        let written = self.written
        let locked = board.isLocked
        content
            .overlay(alignment: .topLeading) {
                SchreibblattViewportReader(board: board) { viewport in
                    overlay(viewport, marks: marks, written: written, locked: locked)
                }
            }
            .onAppear {
                board.tracksViewport = true
                readWritten()
                offer()
                debugActions()
            }
            .onDisappear { board.offerAction(nil, perform: nil) }
            .onChange(of: board.strokeCount) { readWritten() }
            .onChange(of: board.pages?.current) { offer() }
            .onChange(of: sheet.recallMarksData) { offer() }
            .onChange(of: board.isLocked) { offer() }
    }

    // MARK: State

    private var marks: SchreibblattRecallMarks { sheet.recallMarks }

    private func update(_ change: (inout SchreibblattRecallMarks) -> Void) {
        var marks = sheet.recallMarks
        change(&marks)
        sheet.recallMarksData = marks.encoded
        sheet.updatedAt = Date()
        save()
    }

    private func readWritten() {
        let reach = max(layout.paper.columnGap, layout.paper.cellPadding)
        var out: [Int: Set<Int>] = [:]
        for table in layout.writingTables {
            guard let pass = table.repetition else { continue }
            let rows = layout.writtenRows(of: table, ink: board.inkBounds(in: table.frame.insetBy(dx: -reach, dy: 0)))
            out[pass] = Set(rows.map { table.rows[$0].word })
        }
        if out != written { written = out }
    }

    private func reveal(_ pass: Int) {
        update { $0.setShown(true, table: pass) }
        board.announce("Tabelle \(pass) aufgedeckt · Mark each row ✓ or ✗", symbol: "eye")
    }

    private func cover(_ pass: Int) {
        update { $0.setShown(false, table: pass) }
        board.announce(String.bi("Verdeckt · Covered again"), symbol: "eye.slash")
    }

    private func peek(_ pass: Int, word: Int) {
        let isWritten = written[pass]?.contains(word) ?? false
        update { $0.peek(table: pass, row: word, written: isWritten) }
        if !isWritten { board.announce("Gespickt · A peek before writing counts as ✗", symbol: "eye") }
    }

    private func mark(_ pass: Int, word: Int, right: Bool) {
        let current = marks.mark(table: pass, row: word)
        update { $0.set(current == right ? nil : right, table: pass, row: word) }
    }

    private func restRight(_ table: SchreibblattLayout.Table) {
        guard let pass = table.repetition else { return }
        update { $0.markRestRight(table: pass, rows: table.rows.map(\.word)) }
    }

    /// The dock's eye: the table being written, uncovered or covered again.
    private func offer() {
        guard !board.isLocked else {
            board.offerAction(nil, perform: nil)
            return
        }
        let pass = board.pages?.current ?? 1
        let shown = marks.isShown(table: pass)
        board.offerAction(PencilBoard.ScreenAction(
            symbol: shown ? "eye.slash" : "eye",
            label: shown ? "Tabelle \(pass) verdecken, cover table \(pass)'s Lösung again"
                         : "Tabelle \(pass) aufdecken, show table \(pass)'s Lösung",
            isOn: shown)) {
            if marks.isShown(table: pass) { cover(pass) } else { reveal(pass) }
        }
    }

    // MARK: The overlay

    private func overlay(_ viewport: PencilBoard.Viewport, marks: SchreibblattRecallMarks,
                         written: [Int: Set<Int>], locked: Bool) -> some View {
        let visible = viewport.visibleSheetRect
        let tables = layout.writingTables.filter { table in
            (table.strip.map { table.frame.union($0) } ?? table.frame).intersects(visible)
        }
        let next = layout.writingTables.first { !marks.isShown(table: $0.repetition ?? 0) }?.repetition
        return ZStack(alignment: .topLeading) {
            ForEach(tables) { table in
                tableOverlay(table, viewport: viewport, marks: marks, written: written, locked: locked,
                             isNext: table.repetition == next)
            }
        }
        .frame(width: viewport.size.width, height: viewport.size.height, alignment: .topLeading)
        .clipped()
    }

    @ViewBuilder
    private func tableOverlay(_ table: SchreibblattLayout.Table, viewport: PencilBoard.Viewport,
                              marks: SchreibblattRecallMarks, written: [Int: Set<Int>], locked: Bool,
                              isNext: Bool) -> some View {
        let pass = table.repetition ?? 0
        let zoom = viewport.zoom
        ForEach(table.rows) { row in
            let shown = marks.isShown(table: pass, row: row.word)
            let chosen = marks.mark(table: pass, row: row.word)
            if chosen == false {
                place(Color.red.opacity(0.07), at: viewport.onScreen(row.frame))
            }
            if let cell = row.solutionCell {
                let rect = viewport.onScreen(cell)
                if shown {
                    place(Text(row.german)
                            .font(.system(size: layout.paper.textSize * zoom, weight: .medium))
                            .foregroundStyle(Color(red: 0.17, green: 0.36, blue: 0.70))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .padding(.horizontal, layout.paper.cellPadding * zoom)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(Text("Lösung: \(row.german)")),
                          at: rect)
                } else {
                    place(ZStack {
                              Rectangle().fill(Color.gray.opacity(0.07))
                              SchreibblattStripes(spacing: 6 * zoom).stroke(Color.gray.opacity(0.13), lineWidth: 1.2 * zoom)
                          }
                          .clipped()
                          .allowsHitTesting(false),
                          at: rect.insetBy(dx: 0.5, dy: 0.5))
                    if !locked {
                        let side = min(rect.height, 34)
                        place(Button { peek(pass, word: row.word) } label: {
                                Image(systemName: "eye")
                                    .font(.system(size: min(max(11 * zoom, 12), 18)))
                                    .foregroundStyle(Color.secondary)
                                    .frame(width: side, height: side)
                                    .contentShape(Rectangle())
                              }
                              .buttonStyle(.plain)
                              .accessibilityLabel("Peek at \(row.english)")
                              .accessibilityHint(written[pass]?.contains(row.word) ?? false
                                                 ? "Shows this row's Lösung"
                                                 : "Shows this row's Lösung. Before you write it, that counts as a miss"),
                              at: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
                    }
                }
            }
            if shown, let cell = row.marksCell {
                let rect = viewport.onScreen(cell)
                place(HStack(spacing: 0) {
                        markButton(right: true, chosen: chosen == true, size: rect.height, locked: locked) {
                            mark(pass, word: row.word, right: true)
                        }
                        markButton(right: false, chosen: chosen == false, size: rect.height, locked: locked) {
                            mark(pass, word: row.word, right: false)
                        }
                      }
                      .accessibilityElement(children: .contain)
                      .accessibilityLabel(Text(row.english)),
                      at: rect)
            }
        }
        if !locked, let strip = table.strip {
            let rows = table.rows.count
            let words = table.rows.map(\.word)
            let shown = marks.isShown(table: pass)
            let isTouched = shown || !(written[pass] ?? []).isEmpty
                || words.contains { marks.mark(table: pass, row: $0) != nil || marks.isShown(table: pass, row: $0) }
            if isTouched || isNext {
                let status = SchreibblattRecall.status(
                    rows: rows, written: (written[pass] ?? []).count, shown: shown,
                    right: words.filter { marks.mark(table: pass, row: $0) == true }.count,
                    wrong: words.filter { marks.mark(table: pass, row: $0) == false }.count)
                place(stripView(status, pass: pass, table: table, zoom: zoom), at: viewport.onScreen(strip))
            }
        }
    }

    /// The line under a table and its button.
    private func stripView(_ status: SchreibblattRecall.TableStatus, pass: Int, table: SchreibblattLayout.Table,
                           zoom: CGFloat) -> some View {
        let size = min(max(8.5 * zoom, 12), 17)
        return HStack(spacing: 12) {
            Text(status.text)
                .font(.system(size: size))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            switch status.action {
            case .reveal(let prominent):
                pill("Tabelle \(pass) aufdecken", symbol: "eye", size: size, prominent: prominent,
                     hint: "Shows the Lösung of table \(pass) to check your writing") { reveal(pass) }
            case .restRight:
                pill("Rest richtig", symbol: "checkmark", size: size, prominent: false,
                     hint: "Marks every row not marked yet as right") { restRight(table) }
            case nil:
                EmptyView()
            }
        }
        .padding(.top, 4 * zoom)
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private func pill(_ title: String, symbol: String, size: CGFloat, prominent: Bool, hint: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: size, weight: .semibold))
                .padding(.horizontal, size)
                .padding(.vertical, size * 0.45)
                .foregroundStyle(prominent ? Color.white : Color.primary.opacity(0.75))
                .background(prominent ? Color(red: 0.24, green: 0.26, blue: 0.30) : Color.primary.opacity(0.08),
                            in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
    }

    private func markButton(right: Bool, chosen: Bool, size: CGFloat, locked: Bool,
                            action: @escaping () -> Void) -> some View {
        let circle = min(size * 0.62, 30)
        return Button(action: action) {
            ZStack {
                Circle()
                    .fill(chosen ? (right ? Color.green : Color.red) : Color.clear)
                Circle()
                    .strokeBorder(chosen ? Color.clear : Color.secondary.opacity(0.45), lineWidth: 1)
                Image(systemName: right ? "checkmark" : "xmark")
                    .font(.system(size: circle * 0.42, weight: .bold))
                    .foregroundStyle(chosen ? Color.white : Color.secondary)
            }
            .frame(width: circle, height: circle)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityLabel(right ? "Right" : "Wrong")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// A view laid out at a screen rect inside the overlay.
    private func place(_ view: some View, at rect: CGRect) -> some View {
        view
            .frame(width: max(0, rect.width), height: max(0, rect.height))
            .offset(x: rect.minX, y: rect.minY)
    }

    // MARK: Debug

    /// `-schreibblatt.debugRecall uncover|marked|peek`: on the Lösung table, uncover table 1 (and
    /// mark it as in the design: ✓ ✓ ✗ ✓, one open), or peek at its last row, once the canvas is
    /// laid out, for a screenshot.
    private func debugActions() {
        #if DEBUG
        guard let raw = UserDefaults.standard.string(forKey: "schreibblatt.debugRecall"),
              let table = layout.writingTable(pass: 1) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            readWritten()
            switch raw {
            case "uncover":
                reveal(1)
            case "marked":
                reveal(1)
                for (row, right) in zip(table.rows.prefix(4), [true, true, false, true]) {
                    mark(1, word: row.word, right: right)
                }
            case "peek":
                if let last = table.rows.last { peek(1, word: last.word) }
            default:
                break
            }
        }
        #endif
    }
}

/// Pale diagonal stripes: the covered Lösung.
struct SchreibblattStripes: Shape {
    var spacing: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = max(2, spacing)
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += step
        }
        return path
    }
}

/// Hands `content` the canvas's viewport, so only what is placed by it redraws as the paper moves.
struct SchreibblattViewportReader<Content: View>: View {
    let board: PencilBoard
    @ViewBuilder let content: (PencilBoard.Viewport) -> Content

    var body: some View {
        if let viewport = board.viewport {
            content(viewport)
        }
    }
}
