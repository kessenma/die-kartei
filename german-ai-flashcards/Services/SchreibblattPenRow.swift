//
//  SchreibblattPenRow.swift
//  german-ai-flashcards
//
//  Which row the learner is writing in, for everything on the Schreibblatt that follows the pen:
//  the Spickzettel's marked row, its scroll and its picture, and the picture beside the row (Am
//  Rand). One rule for all of them, so they always move together (docs/SCHREIBBLATT.md ▸ Bilder ▸
//  Which row the pen is in). Two parts:
//
//   1. **A stroke's row** (`SchreibblattLayout.penCell(for:)`): the row holding most of the
//      stroke's *upper half* (its top to its middle), not the row under its middle. A descender
//      (g, j, y, p, a long z or f tail) or a loop hanging below the line is the stroke's lower
//      part, so it never pulls the stroke into the row below: a letter whose tail is up to three
//      times as long as its body still counts for its own row. Strokes under 7 pt both ways (an
//      umlaut's dots, an i's) say nothing about the row and are left out.
//
//   2. **The guardrail** (`SchreibblattPenRow`, a small state machine with the clock passed in):
//      the row changes only once the pen has stayed in the new row for `dwell` (0.7 s) from its
//      first stroke there. Inside that window a stroke back in the old row cancels the switch, and
//      so does a stroke that crosses from the new row into the old one (the bottom of a letter
//      written in the old row, a capital reaching up into it). Two quick strokes in the new row,
//      or the pen resting after one, both switch 0.7 s after that first stroke. Another table (a
//      stroke there, Weiter/Zurück) switches at once: that is never a stray descender. The very
//      first stroke counts at once too: there is no row yet to protect.
//
//  It also keeps "Vor der Zeile"'s rest (`rested`): the pen has rested
//  `SchreibblattPictureTiming.pause` (1.2 s) after its newest stroke, so the next row's picture may
//  come. A stroke in the current row takes that back (the learner is still on it); strokes in a
//  row the pen is moving to keep it, so the picture that came during the rest stays while the new
//  row is confirmed, and confirming it starts a fresh count. The 0.7 s dwell and the 1.2 s rest
//  are both measured from strokes, never added up: the rest runs from the newest stroke, and a
//  pending switch always settles (0.7 s) before the rest (1.2 s) can end.
//
//  Pure: Foundation and CoreGraphics only (DieKarteiCore), no timers. The screen calls `advance(to:)`
//  at `nextDeadline` (`SchreibblattPenFollower`). Tested in `SchreibblattPenRowTests`.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

nonisolated extension SchreibblattLayout {

    /// The row a pen stroke (its bounds, sheet space) belongs to: the row of the table under it
    /// that holds most of the stroke's upper half, the upper row on a tie. A flat stroke (a dash,
    /// a t-bar) falls back to its middle (`cell(at:)`). Nil for a dot (under `SchreibblattPenRow
    /// .dotSize` both ways) or a stroke off every table.
    func penCell(for stroke: CGRect) -> Cell? {
        guard !stroke.isNull,
              stroke.width >= SchreibblattPenRow.dotSize || stroke.height >= SchreibblattPenRow.dotSize
        else { return nil }
        let reach = max(paper.columnGap, paper.cellPadding) / 2
        let top = stroke.minY
        let middle = stroke.midY
        var best: (cell: Cell, share: CGFloat)?
        if middle - top >= 0.5 {
            for table in tables {
                let frame = table.frame.insetBy(dx: -reach, dy: 0)
                guard stroke.midX >= frame.minX, stroke.midX <= frame.maxX else { continue }
                for (index, row) in table.rows.enumerated() {
                    let share = min(middle, row.frame.maxY) - max(top, row.frame.minY)
                    // Strictly more: the upper row keeps a tie.
                    if share > 0, share > (best?.share ?? 0) {
                        best = (Cell(table: table.id, row: index, word: row.word), share)
                    }
                }
            }
        }
        return best?.cell ?? cell(at: CGPoint(x: stroke.midX, y: stroke.midY))
    }

    /// The stroke reaches more than `SchreibblattPenRow.touch` into `cell`'s row: what makes a
    /// stroke counted for one row "cross" into another.
    func stroke(_ stroke: CGRect, reaches cell: Cell) -> Bool {
        guard tables.indices.contains(cell.table), tables[cell.table].rows.indices.contains(cell.row) else { return false }
        let row = tables[cell.table].rows[cell.row].frame
        let overlap = min(stroke.maxY, row.maxY) - max(stroke.minY, row.minY)
        return overlap > SchreibblattPenRow.touch
    }
}

/// The guardrail: the row being written, changed only once the pen has really moved there.
nonisolated struct SchreibblattPenRow: Equatable, Sendable {
    /// How long the newest strokes must stay in a new row of the same table before the row
    /// changes, from the first stroke there. Long enough for a descender or a loop to be followed
    /// by the next letter back in the row; short enough that a word begun in the next row moves
    /// the picture and the crib before its second letter is done.
    static let dwell: TimeInterval = 0.7
    /// A stroke smaller than this both ways is a dot (an umlaut, an i): it never moves the row.
    static let dotSize: CGFloat = 7
    /// A stroke reaching less than this (sheet points) into a row does not cross into it: ink
    /// touching a ruled line is not writing in the next row.
    static let touch: CGFloat = 3
    /// How long a picture (or the Spickzettel's marked row and its words) takes to change: the old
    /// one fades out while the new one fades in, overlapping, ease-in-out.
    static let crossfade: TimeInterval = 0.4
    /// The same with Reduce Motion: a plain, short fade.
    static let reducedFade: TimeInterval = 0.15

    /// What a stroke says about the row, from the layout (`SchreibblattLayout.penCell(for:)`).
    struct Stroke: Equatable, Sendable {
        /// The row it counts for; nil for a dot or a stroke off every table.
        var cell: SchreibblattLayout.Cell?
        /// It also reaches into the current row (only asked when `cell` is another row).
        var crossesCurrent: Bool = false
    }

    /// A switch waiting for `dwell`: the row, and when its first stroke landed.
    struct Pending: Equatable, Sendable {
        var cell: SchreibblattLayout.Cell
        var since: TimeInterval
    }

    /// The row being written; nil before the first stroke.
    private(set) var current: SchreibblattLayout.Cell?
    private(set) var pending: Pending?
    /// When the newest stroke landed (any stroke, a dot or a doodle off the tables included: the
    /// pen is still busy).
    private(set) var lastStroke: TimeInterval?
    /// "Vor der Zeile": the pen has rested `rest` since its newest stroke, and has not written in
    /// the current row since. The next row's picture may show.
    private(set) var rested = false
    /// The rest "Vor der Zeile" waits for (`SchreibblattPictureTiming.pause`).
    var rest: TimeInterval = SchreibblattPictureTiming.pause

    init(rest: TimeInterval = SchreibblattPictureTiming.pause) {
        self.rest = rest
    }

    /// A stroke landed at `now` with these bounds (sheet space).
    mutating func land(_ bounds: CGRect, in layout: SchreibblattLayout, at now: TimeInterval) {
        let cell = layout.penCell(for: bounds)
        var crosses = false
        if let cell, let current, cell != current, cell.table == current.table {
            crosses = layout.stroke(bounds, reaches: current)
        }
        land(Stroke(cell: cell, crossesCurrent: crosses), at: now)
    }

    /// A stroke landed at `now`.
    mutating func land(_ stroke: Stroke, at now: TimeInterval) {
        advance(to: now)
        lastStroke = now
        guard let cell = stroke.cell else { return }
        guard let current, cell.table == current.table else {
            // The first stroke, or another table: nothing to guard.
            confirm(cell)
            return
        }
        if cell == current {
            // Back in (or still in) the row: a waiting switch was a stray stroke.
            pending = nil
            rested = false
        } else if stroke.crossesCurrent {
            // One stroke in both rows proves nothing: a descender, a capital reaching up.
            pending = nil
        } else if pending?.cell != cell {
            pending = Pending(cell: cell, since: now)
        }
    }

    /// Time passed: a waiting switch that has lasted `dwell` happens, and a long enough rest
    /// after the newest stroke sets `rested`.
    mutating func advance(to now: TimeInterval) {
        if let pending, now - pending.since >= Self.dwell - 0.000_1 {
            confirm(pending.cell)
        }
        if pending == nil, !rested, current != nil, let lastStroke, now - lastStroke >= rest - 0.000_1 {
            rested = true
        }
    }

    /// Weiter or Zurück: the learner moved to another table, so a switch waiting in the old one is
    /// dropped. The row there stays (coming back finds it).
    mutating func leaveTable() {
        pending = nil
    }

    /// When `advance(to:)` next has something to do; nil when nothing waits.
    var nextDeadline: TimeInterval? {
        if let pending { return pending.since + Self.dwell }
        if !rested, current != nil, let lastStroke { return lastStroke + rest }
        return nil
    }

    private mutating func confirm(_ cell: SchreibblattLayout.Cell) {
        current = cell
        pending = nil
        rested = false
    }
}
