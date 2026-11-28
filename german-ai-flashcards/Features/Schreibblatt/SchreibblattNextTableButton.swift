//
//  SchreibblattNextTableButton.swift
//  german-ai-flashcards
//
//  Going from one writing table to the next with the wrist guard on. A hand rests on the glass
//  and a finger does not scroll, so the page offers it in three places, all through this one
//  navigator:
//   • the dock's Zurück and Weiter, with "2/5" between them (`PencilBoard.pages`; the gear can
//     hide them), and a squeeze set to Nächste Tabelle;
//   • the nudge: once every row of a table is written, a pill at the bottom offers the next one
//     ("Tabelle 3 geschafft · Weiter"), or Fertig after the last (inline; full screen, whose bar
//     has only Done, just says so for a moment). Never before a table is done.
//  On a paged or endless sheet the next table comes in at the learner's zoom, its label 20 pt
//  under the top of the screen; on an Einzeln sheet its page comes to the middle.
//
//  Which table is current, which is written, where a scroll snaps:
//  `Services/SchreibblattTableNav.swift`.
//

import SwiftUI

extension View {
    /// Zurück/Weiter on the dock and the nudge after a written table, over a sheet's canvas.
    func schreibblattNextTable(layout: SchreibblattLayout, board: PencilBoard, single: Bool = false,
                               onFinish: (() -> Void)? = nil) -> some View {
        modifier(SchreibblattNextTable(layout: layout, board: board, single: single, onFinish: onFinish))
    }
}

private struct SchreibblattNextTable: ViewModifier {
    let layout: SchreibblattLayout
    let board: PencilBoard
    /// An Einzeln sheet: one page per table, brought to the middle of the screen.
    let single: Bool
    let onFinish: (() -> Void)?

    /// The pass Zurück or Weiter last brought into view, until the pen writes again: the stroke
    /// that was the previous table's may still show as a sliver above the one just revealed.
    @State private var revealed: Int?
    /// The pass just written in full, whose nudge is showing.
    @State private var nudge: Int?
    /// The table on screen when the sheet opened has been looked at (once the canvas is laid out).
    @State private var openChecked = false

    private var passes: Int { layout.writingTables.count }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let nudge, !board.isLocked {
                    pill(after: nudge)
                        .padding(.bottom, 28)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.25), value: nudge)
            .onAppear {
                // Once the canvas has been fitted, so what is on screen can be read.
                DispatchQueue.main.async { offer() }
            }
            .onDisappear { board.offerPages(nil, turn: nil) }
            .onChange(of: layout) { offer() }
            .onChange(of: board.isLocked) { updatePages() }
            .onChange(of: board.lastStroke) {
                revealed = nil
                checkNudge(wrote: true)
                updatePages()
            }
            // Erasing or undoing can take a table's last row away again.
            .onChange(of: board.strokeCount) { checkNudge(wrote: false) }
            .onChange(of: board.viewSettles) {
                updatePages()
                if let nudge, !isOnScreen(nudge) { self.nudge = nil }
                if !openChecked { checkOpening() }
            }
            .task(id: nudge) {
                // Full screen has no Fertig to offer: the last table's note goes by itself.
                guard let nudge, nudge == passes, onFinish == nil else { return }
                try? await Task.sleep(for: .seconds(3))
                if self.nudge == nudge { self.nudge = nil }
            }
            #if DEBUG
            // `-schreibblatt.debugNextTable <n>`: Weiter n times, a second and a half apart, since
            // the simulator can be driven by launch arguments but not by taps.
            .task {
                let taps = UserDefaults.standard.integer(forKey: "schreibblatt.debugNextTable")
                guard taps > 0 else { return }
                // The debug sheet is still presenting (and refitting) for the first second or two.
                try? await Task.sleep(for: .seconds(1.5))
                for _ in 0..<taps {
                    try? await Task.sleep(for: .seconds(1.5))
                    turn(1)
                    try? await Task.sleep(for: .seconds(0.6))
                    print("[schreibblatt] next table → \(revealed.map(String.init) ?? "none"), "
                          + "dock \(board.pages.map { "\($0.current ?? 0)/\($0.count)" } ?? "none"), "
                          + "visible \(board.visibleSheetRect.map { "\($0.integral)" } ?? "nil")")
                }
            }
            #endif
    }

    // MARK: The nudge

    @ViewBuilder
    private func pill(after pass: Int) -> some View {
        if pass < passes {
            nudgeLabel("Tabelle \(pass) geschafft · Weiter",
                       symbol: single ? "chevron.forward.circle.fill" : "arrow.down.circle.fill",
                       hint: "Table \(pass) is written. Brings table \(pass + 1) into view") { turn(1) }
        } else if let onFinish {
            nudgeLabel("Alle Tabellen geschrieben · Fertig", symbol: "checkmark.circle.fill",
                       hint: "Every table is written. Marks this sheet done", action: onFinish)
        } else {
            nudgeLabel("Alle Tabellen geschrieben", symbol: "checkmark.circle.fill",
                       hint: "Every table is written", action: nil)
        }
    }

    private func nudgeLabel(_ title: String, symbol: String, hint: String,
                            action: (() -> Void)?) -> some View {
        let label = Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(SchreibblattTile.tint.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
            .foregroundStyle(SchreibblattTile.tint)
            .symbolEffect(.bounce, value: nudge)
        return Group {
            if let action {
                Button(action: action) { label }
                    .buttonStyle(.plain)
            } else {
                label.allowsHitTesting(false)
            }
        }
        .accessibilityHint(hint)
    }

    /// The pen wrote (or the ink changed): is the table it wrote in written in full?
    private func checkNudge(wrote: Bool) {
        if wrote, let stroke = board.lastStroke,
           let cell = layout.cell(at: CGPoint(x: stroke.midX, y: stroke.midY)),
           let table = layout.tables.first(where: { $0.id == cell.table }), let pass = table.repetition {
            nudge = isWritten(table) ? pass : nil
            return
        }
        if let nudge, let table = layout.writingTable(pass: nudge), !isWritten(table) {
            self.nudge = nil
        }
    }

    private func isWritten(_ table: SchreibblattLayout.Table) -> Bool {
        let reach = max(layout.paper.columnGap, layout.paper.cellPadding)
        return layout.isWritten(table, ink: board.inkBounds(in: table.frame.insetBy(dx: -reach, dy: 0)))
    }

    // MARK: Zurück and Weiter

    private func offer() {
        guard passes > 1 else {
            board.offerPages(nil, turn: nil)
            return
        }
        updatePages()
        checkOpening()
    }

    /// A sheet opened again on a table already written: offer the next one straight away. Once,
    /// as soon as the canvas is laid out and what is on screen can be read.
    private func checkOpening() {
        guard !openChecked, let pass = currentPass() else { return }
        openChecked = true
        if !board.isLocked, let table = layout.writingTable(pass: pass), isWritten(table) {
            nudge = pass
        }
    }

    private func updatePages() {
        guard passes > 1 else { return }
        let current = currentPass()
        offer(PencilBoard.Pages(current: current, count: passes,
                                canGoBack: (current ?? 1) > 1,
                                canGoOn: current.map { $0 < passes } ?? true))
    }

    private func offer(_ pages: PencilBoard.Pages) {
        board.offerPages(pages, turn: { step in turn(step) })
    }

    /// The pass on screen: the one Weiter just brought in while it still shows; on an Einzeln
    /// sheet the page in the middle; else the one under the newest stroke, or the one showing most.
    private func currentPass() -> Int? {
        guard let visible = board.visibleSheetRect else { return nil }
        if single {
            let page = layout.shownPage(visible: visible)
            return layout.tables(onPage: page).first { !$0.isVorlage }?.repetition
        }
        if let revealed, let table = layout.writingTable(pass: revealed),
           layout.revealRect(for: table).intersects(visible) {
            return revealed
        }
        return layout.currentWritingTable(visible: visible, lastStroke: board.lastStroke)?.repetition
    }

    /// Zurück (-1) or Weiter (+1).
    private func turn(_ step: Int) {
        let target: SchreibblattLayout.Table?
        if let current = currentPass() {
            target = layout.writingTable(pass: current + step)
        } else if step > 0, let visible = board.visibleSheetRect {
            // No writing table on screen (only a Vorlage): the first one from the top down.
            target = layout.tableAfter(visible: visible, lastStroke: nil)
        } else {
            target = nil
        }
        guard let target, let pass = target.repetition else { return }
        if single {
            board.reveal(sheetRect: layout.pageRect(target.page), centred: true)
        } else {
            board.reveal(sheetRect: layout.revealRect(for: target))
        }
        revealed = pass
        nudge = nil
        // Now, not when the scroll settles, so the dock's count moves with the tap.
        offer(PencilBoard.Pages(current: pass, count: passes, canGoBack: pass > 1, canGoOn: pass < passes))
    }

    private func isOnScreen(_ pass: Int) -> Bool {
        guard let visible = board.visibleSheetRect, let table = layout.writingTable(pass: pass) else { return false }
        return table.frame.intersects(visible)
    }
}
