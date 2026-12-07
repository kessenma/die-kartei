//
//  SchreibblattDebugStrokes.swift
//  german-ai-flashcards
//
//  DEBUG: `-schreibblatt.debugStrokes 1` replays a scripted run of pen strokes on the first writing
//  table, so the row guardrail and the crossfades (docs/SCHREIBBLATT.md ▸ Bilder ▸ Which row the
//  pen is in) can be watched and recorded on the simulator, which has no Pencil. Use with
//  `-schreibblatt.debugSeed 1 -schreibblatt.debugOpen blatt -schreibblatt.debugPictures both
//  -schreibblatt.debugInkRows 1` (row 1 „der Hund" is the first to write). It starts after
//  `-schreibblatt.debugStrokesDelay <s>` (default 4) and prints each step with the follower's
//  state as `[penrow]` lines.
//
//  The run: „Hund" in row 1 and a g whose tail hangs deep into row 2 (its middle is in row 2: the
//  old rule jumped there), a stray dash in row 2 and straight back to row 1 (no switch), a rest
//  (Vor der Zeile: row 2's picture fades in after 1.2 s), „Stadt" and a long-tailed y in row 2
//  (the mark moves 0.7 s after its first stroke, the picture stays), a rest (row 3, das Buch, has
//  no picture: it fades out), „Buch" in row 3 and a rest (row 4's picture fades in).
//

#if DEBUG && os(iOS)
import PencilKit
import SwiftUI

enum SchreibblattDebugStrokes {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "schreibblatt.debugStrokes") }

    @MainActor
    static func run(layout: SchreibblattLayout, board: PencilBoard, follow: SchreibblattPenFollower) async {
        let defaults = UserDefaults.standard
        let delay = defaults.object(forKey: "schreibblatt.debugStrokesDelay") == nil
            ? 4 : defaults.double(forKey: "schreibblatt.debugStrokesDelay")
        try? await Task.sleep(for: .seconds(delay))
        // The page went away (full screen took over: that page runs its own).
        guard !Task.isCancelled, let table = layout.writingTable(pass: 1), table.rows.count >= 5 else { return }
        let start = ProcessInfo.processInfo.systemUptime
        func log(_ step: String) {
            let t = ProcessInfo.processInfo.systemUptime - start
            let s = follow.debugState
            print(String(format: "[penrow] %5.2f %@ → current %@ pending %@ rested %@", t, step,
                         s.current.map { "t\($0.table)r\($0.row)" } ?? "nil",
                         s.pending.map { "t\($0.cell.table)r\($0.cell.row)" } ?? "nil",
                         s.rested ? "yes" : "no"))
        }
        func write(_ strokes: [PKStroke], gap: Double = 0.12, _ label: String) async {
            for stroke in strokes where !Task.isCancelled {
                board.debugWrite(stroke)
                // Logged once the follower has heard of it (it learns through `onChange`).
                try? await Task.sleep(for: .seconds(0.03))
                let box = stroke.renderBounds
                let old = layout.cell(at: CGPoint(x: box.midX, y: box.midY)).map { "r\($0.row)" } ?? "–"
                let new = layout.penCell(for: box).map { "r\($0.row)" } ?? "–"
                log("\(label) y \(Int(box.minY))…\(Int(box.maxY)) middle-rule \(old) upper-half \(new)")
                try? await Task.sleep(for: .seconds(max(0, gap - 0.03)))
            }
        }
        func rest(_ seconds: Double) async {
            log("rest \(seconds) s")
            let steps = Int(seconds / 0.25)
            for _ in 0..<steps {
                try? await Task.sleep(for: .seconds(0.25))
            }
            log("rested")
        }
        let r = table.rows
        await write(word("Hund", in: r[1]), "row 1 Hund")
        await write([longTail(in: r[1], afterWord: "Hund ")], "row 1 g (tail into row 2)")
        await write([dash(in: r[2])], gap: 0.25, "row 2 stray dash")
        await write(word("e", in: r[1], afterWord: "Hund g"), "row 1 back")
        await rest(2.2)
        await write(word("Stadt", in: r[2]), "row 2 Stadt")
        await write([longTail(in: r[2], afterWord: "Stadt ")], "row 2 y (tail into row 3)")
        await rest(2.2)
        await write(word("Buch", in: r[3]), "row 3 Buch")
        await rest(2.2)
        log("done")
    }

    /// `text` in Noteworthy, sitting on the row's bottom rule, after `afterWord` (its width).
    private static func word(_ text: String, in row: SchreibblattLayout.Row, afterWord: String = "") -> [PKStroke] {
        let x = row.germanCell.minX + 10 + width(afterWord)
        return InkProbeDebugInk.drawing(text, size: 22, origin: CGPoint(x: x, y: row.frame.maxY - 2)).strokes
            .filter { $0.renderBounds.width >= 2 || $0.renderBounds.height >= 2 }
    }

    private static func width(_ text: String) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let font = CTFontCreateWithName("Noteworthy-Light" as CFString, 22, nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }

    /// A g (or y) as one hand-written stroke: a small loop on the line and a tail ~23 pt below the
    /// row's rule, deep in the next row. Its bounding box's middle is in the next row (the old rule
    /// jumped there).
    private static func longTail(in row: SchreibblattLayout.Row, afterWord: String) -> PKStroke {
        let x = row.germanCell.minX + 16 + width(afterWord)
        let line = row.frame.maxY - 2
        var points: [CGPoint] = []
        for i in 0...16 {
            let a = Double(i) / 16 * 2 * .pi
            points.append(CGPoint(x: x + 5.5 * cos(a + .pi / 3), y: line - 6 - 5.5 * sin(a + .pi / 3)))
        }
        for i in 0...10 {
            let t = Double(i) / 10
            points.append(CGPoint(x: x + 5.5 - t * 9, y: line - 6 + t * 33 - t * t * 2))
        }
        return stroke(points)
    }

    /// A short dash in the middle of a row.
    private static func dash(in row: SchreibblattLayout.Row) -> PKStroke {
        let y = row.frame.midY + 3
        let x = row.germanCell.minX + 14
        return stroke((0...6).map { CGPoint(x: x + CGFloat($0) * 4, y: y) })
    }

    private static func stroke(_ points: [CGPoint]) -> PKStroke {
        let controls = points.enumerated().map { i, p in
            PKStrokePoint(location: p, timeOffset: Double(i) / 120, size: CGSize(width: 2.5, height: 2.5),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: controls, creationDate: Date()))
    }
}
#endif
