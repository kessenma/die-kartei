//
//  SchreibblattTableNav.swift
//  german-ai-flashcards
//
//  Going from one writing table to the next with the wrist guard on, where a hand on the glass
//  must never scroll. This is the pure half:
//   • which table the learner is on and which one comes next or before, from what is on screen
//     and where the pen last wrote (the dock's Weiter/Zurück, a squeeze set to Nächste Tabelle);
//   • whether a table is written, every row of it (the nudge that offers the next one);
//   • where a scroll comes to rest when it snaps to the tables, or to the page on an Einzeln sheet.
//  The buttons and the scrolling are `SchreibblattNextTableButton`, `PencilBoard.reveal` and
//  `PencilSurface.snap`.
//
//  Tested in `SchreibblattTableNavTests`.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

nonisolated extension SchreibblattLayout {

    /// The writing tables in the order they are written: by pass, whatever the page or column.
    var writingTables: [Table] {
        tables.filter { !$0.isVorlage }.sorted { ($0.repetition ?? 0) < ($1.repetition ?? 0) }
    }

    /// The writing table the learner is on. The one under the pen's newest stroke while that
    /// stroke is on screen (they are writing there); else the one showing the most of itself,
    /// the earlier one on a tie. Nil when no writing table is on screen at all.
    func currentWritingTable(visible: CGRect, lastStroke: CGRect?) -> Table? {
        if let stroke = lastStroke, !stroke.isNull, stroke.intersects(visible),
           let cell = cell(at: CGPoint(x: stroke.midX, y: stroke.midY)),
           let table = tables.first(where: { $0.id == cell.table }), !table.isVorlage {
            return table
        }
        var best: (table: Table, share: CGFloat)?
        for table in writingTables {
            let area = table.frame.width * table.frame.height
            let seen = table.frame.intersection(visible)
            guard area > 0, !seen.isNull, !seen.isEmpty else { continue }
            let share = seen.width * seen.height / area
            // Strictly more, so the earlier table keeps a tie.
            if share > (best?.share ?? 0) + 0.001 { best = (table, share) }
        }
        return best?.table
    }

    /// The table to bring into view next: the pass after the current one. With no writing table
    /// on screen (only a Vorlage, or the header), the first one from the top of the screen down.
    /// Nil when the current table is the last pass.
    func tableAfter(visible: CGRect, lastStroke: CGRect?) -> Table? {
        let writing = writingTables
        guard let current = currentWritingTable(visible: visible, lastStroke: lastStroke),
              let pass = current.repetition
        else {
            return writing.first { $0.frame.minY >= visible.minY - 1 } ?? writing.first
        }
        return writing.first { ($0.repetition ?? 0) > pass }
    }

    /// Whether the learner is on the last pass: nothing left to scroll to.
    func isOnLastTable(visible: CGRect, lastStroke: CGRect?) -> Bool {
        guard let current = currentWritingTable(visible: visible, lastStroke: lastStroke) else { return false }
        return current.repetition == writingTables.last?.repetition
    }

    /// What to put on screen for a table: the table and its label strip, so "3" shows above it.
    func revealRect(for table: Table) -> CGRect {
        table.frame.union(table.labelFrame)
    }

    /// The writing table for a pass.
    func writingTable(pass: Int) -> Table? {
        tables.first { $0.repetition == pass }
    }

    // MARK: Written

    /// A stroke counts toward a row only when it is more than a dot: an umlaut's dots or an i's
    /// on their own say nothing about a word being there.
    static let dotSize: CGFloat = 7

    /// The rows of `table` with writing in every cell the learner writes in: the German, and the
    /// English too when it is not printed. `ink` is the pen's strokes' bounds in sheet space; a
    /// stroke belongs to the cell its middle is in (a word written on past the rule is still its
    /// row's, so a cell reaches half a gap sideways, as `cell(at:)` does).
    func writtenRows(of table: Table, ink: [CGRect]) -> Set<Int> {
        let reach = max(paper.columnGap, paper.cellPadding) / 2
        var german = Set<Int>()
        var english = Set<Int>()
        for stroke in ink where !stroke.isNull && max(stroke.width, stroke.height) >= Self.dotSize {
            let middle = CGPoint(x: stroke.midX, y: stroke.midY)
            for row in table.rows {
                let germanCell = CGRect(x: row.germanCell.minX, y: row.germanCell.minY,
                                        width: row.germanCell.width + reach, height: row.germanCell.height)
                let englishCell = CGRect(x: row.englishCell.minX - reach, y: row.englishCell.minY,
                                         width: row.englishCell.width + reach, height: row.englishCell.height)
                if germanCell.contains(middle) { german.insert(row.id) }
                if englishCell.contains(middle) { english.insert(row.id) }
            }
        }
        return prefillEnglish || table.isVorlage ? german : german.intersection(english)
    }

    /// Every row of `table` written: the nudge offers the next table.
    func isWritten(_ table: Table, ink: [CGRect]) -> Bool {
        !table.isVorlage && !table.rows.isEmpty && writtenRows(of: table, ink: ink).count == table.rows.count
    }

    // MARK: Einzeln

    /// On an Einzeln sheet (one writing table to a page): the page nearest the middle of the
    /// screen, the one being shown.
    func shownPage(visible: CGRect) -> Int {
        guard pageCount > 0 else { return 0 }
        let middle = visible.midY
        return (0..<pageCount).min { abs(pageRect($0).midY - middle) < abs(pageRect($1).midY - middle) } ?? 0
    }

    // MARK: Snapping

    /// How far above a table's label a snapped scroll leaves it, the same as Weiter does.
    static let snapPadding: CGFloat = 20
    /// Points per millisecond below which a let-go scroll counts as a slow drag, not a flick.
    static let flickSpeed: CGFloat = 0.3

    /// Where a let-go scroll comes to rest when it snaps to the tables: the top of a row of tables
    /// (20 pt above its label), the one nearest where it would have stopped, in the direction it
    /// was going. `now` is the screen as the fingers lift, `proposed` where it would come to rest,
    /// both in sheet space; `velocityY` is UIKit's (> 0 going down the sheet). Returns the visible
    /// rect's new origin, or nil to leave it be: when a table is taller than the screen (snapping
    /// would make its last rows unreachable) or nothing lies that way.
    func snapOrigin(now: CGRect, proposed: CGRect, velocityY: CGFloat) -> CGPoint? {
        guard !tables.isEmpty, now.height > 0 else { return nil }
        let tallest = tables.map { revealRect(for: $0).height }.max() ?? 0
        guard tallest + Self.snapPadding * 2 <= now.height else { return nil }
        let tops = Array(Set(tables.map { $0.labelFrame.minY - Self.snapPadding })).sorted()
        let candidates: [CGFloat]
        if velocityY > Self.flickSpeed {
            candidates = tops.filter { $0 > now.minY + 1 }
        } else if velocityY < -Self.flickSpeed {
            candidates = tops.filter { $0 < now.minY - 1 }
        } else {
            candidates = tops
        }
        guard let y = candidates.min(by: { abs($0 - proposed.minY) < abs($1 - proposed.minY) }) else { return nil }
        return CGPoint(x: proposed.minX, y: y)
    }

    /// Where a let-go scroll comes to rest on an Einzeln sheet: one page in the middle of the
    /// screen. A flick goes to the next or previous page, a slow drag to the nearest. Zoomed in
    /// past a page's height, it scrolls freely within the page and only a flick at its edge goes on.
    func singleSnapOrigin(now: CGRect, proposed: CGRect, velocityY: CGFloat) -> CGPoint? {
        guard pageCount > 0, now.height > 0 else { return nil }
        let current = shownPage(visible: now)
        let page = pageRect(current)
        let pad = Self.snapPadding
        if page.height + pad * 2 > now.height {
            let low = page.minY - pad
            let high = page.maxY + pad - now.height
            if velocityY > Self.flickSpeed, now.minY >= high - 1, current + 1 < pageCount {
                return CGPoint(x: proposed.minX, y: pageRect(current + 1).minY - pad)
            }
            if velocityY < -Self.flickSpeed, now.minY <= low + 1, current > 0 {
                return CGPoint(x: proposed.minX, y: pageRect(current - 1).maxY + pad - now.height)
            }
            return CGPoint(x: proposed.minX, y: min(max(proposed.minY, low), high))
        }
        let target: Int
        if velocityY > Self.flickSpeed {
            target = min(current + 1, pageCount - 1)
        } else if velocityY < -Self.flickSpeed {
            target = max(current - 1, 0)
        } else {
            target = shownPage(visible: proposed)
        }
        return centred(pageRect(target), in: proposed.size, x: proposed.minX)
    }

    /// The visible rect's origin that puts `rect` in the middle of a screen of `size`, top to
    /// bottom; sideways too when it fits across, else at `x`.
    func centred(_ rect: CGRect, in size: CGSize, x: CGFloat) -> CGPoint {
        CGPoint(x: rect.width <= size.width ? rect.midX - size.width / 2 : x,
                y: rect.midY - size.height / 2)
    }
}
