//
//  SchreibblattCribPlacement.swift
//  german-ai-flashcards
//
//  Where the Spickzettel sits before the learner has moved it (docs/SCHREIBBLATT.md ▸ Spickzettel):
//  in the free space at the current fit, where it covers no table, else in the corner that covers
//  the least: the fewest rows still to write and the least ink. A crib the learner has dragged keeps
//  the place it was let go; this is only its default. Pure, in screen points of the canvas (the
//  caller maps the tables and the ink with the viewport); tested in `SchreibblattCribPlacementTests`.
//

import CoreGraphics
import Foundation

nonisolated enum SchreibblattCribPlacement {

    /// One table on screen: its box with its label, and its rows.
    struct Table: Equatable, Sendable {
        var frame: CGRect
        var rows: [CGRect]
        /// A Vorlage: covering its rows hides less than a writing table's, since the Spickzettel
        /// shows the same words.
        var isVorlage: Bool
    }

    /// A Vorlage row covered counts this much against a writing table's row.
    static let vorlageWeight: CGFloat = 0.25
    /// Room kept between the crib and a table it sits beside.
    static let gap: CGFloat = 8

    /// The panel's top-left in `area` (`margin` kept to every edge).
    /// - A spot that touches no table and no stroke, nearest the top-right corner (where it always
    ///   sat), when one exists: beside, between, above or below the tables on screen.
    /// - Else the corner covering least: writing rows covered (by the share of each row covered),
    ///   Vorlage rows at `vorlageWeight`, and strokes (by the share of each covered); ties go
    ///   top-right, bottom-right, top-left, bottom-left.
    static func origin(panel: CGSize, area: CGSize, margin: CGFloat, tables: [Table], ink: [CGRect]) -> CGPoint {
        let minX = margin, minY = margin
        let maxX = max(minX, area.width - margin - panel.width)
        let maxY = max(minY, area.height - margin - panel.height)
        let topRight = CGPoint(x: maxX, y: minY)
        guard panel.width > 0, panel.height > 0, area.width > 0, area.height > 0 else { return topRight }
        let screen = CGRect(origin: .zero, size: area)
        let onScreen = tables.filter { $0.frame.intersects(screen) }
        let strokes = ink.filter { !$0.isNull && !$0.isEmpty && $0.intersects(screen) }

        func rect(_ p: CGPoint) -> CGRect { CGRect(origin: p, size: panel) }
        func clampX(_ x: CGFloat) -> CGFloat { min(max(x, minX), maxX) }
        func clampY(_ y: CGFloat) -> CGFloat { min(max(y, minY), maxY) }

        // Free spots: the edges of the area and the edges of every table, both ways.
        var xs: [CGFloat] = [maxX, minX]
        var ys: [CGFloat] = [minY, maxY]
        for table in onScreen {
            xs += [table.frame.maxX + gap, table.frame.minX - gap - panel.width]
            ys += [table.frame.maxY + gap, table.frame.minY - gap - panel.height]
        }
        let free = xs.map(clampX).flatMap { x in ys.map(clampY).map { CGPoint(x: x, y: $0) } }
            .filter { p in
                let r = rect(p)
                return !onScreen.contains { $0.frame.intersects(r) } && !strokes.contains { $0.intersects(r) }
            }
        if let best = free.min(by: { distance($0, topRight) < distance($1, topRight) }) {
            return best
        }

        // No free spot: the corner that covers least.
        let corners = [topRight, CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: minY), CGPoint(x: minX, y: maxY)]
        var best = corners[0]
        var bestScore = CGFloat.infinity
        for corner in corners {
            let score = cover(rect(corner), tables: onScreen, ink: strokes)
            if score < bestScore - 0.0001 {
                best = corner
                bestScore = score
            }
        }
        return best
    }

    /// How much a panel at `r` covers: rows (Vorlage rows weighed less) and strokes, each by the
    /// share of it under the panel.
    static func cover(_ r: CGRect, tables: [Table], ink: [CGRect]) -> CGFloat {
        var score: CGFloat = 0
        for table in tables {
            let weight = table.isVorlage ? vorlageWeight : 1
            for row in table.rows {
                score += weight * share(of: row, under: r)
            }
        }
        for stroke in ink {
            score += share(of: stroke, under: r)
        }
        return score
    }

    private static func share(of rect: CGRect, under panel: CGRect) -> CGFloat {
        let area = rect.width * rect.height
        guard area > 0 else { return rect.intersects(panel) ? 1 : 0 }
        let cut = rect.intersection(panel)
        guard !cut.isNull else { return 0 }
        return cut.width * cut.height / area
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
