//
//  SchreibblattRecallDock.swift
//  german-ai-flashcards
//
//  Schreibblatt ▸ Abruf on the iPad, for Abruf sheets made before the Lösung table (those keep the
//  layout their ink was written on; new ones are `SchreibblattRecallTable`): the sheet's German is blank,
//  so the Spickzettel is the answer. It starts hidden; Aufdecken on the dock shows it for the table
//  being written (`PencilBoard.Pages.current`), with ✓ / ✗ per row. The marks are the sheet's
//  (`SchreibblattRecallMarks`, local-only like the ink); moving on to another table covers the
//  German again. Nothing reads the handwriting and nothing here touches a card's schedule.
//
//  Any other sheet gets the plain Spickzettel (`schreibblattCrib(for:…)` picks).
//

import SwiftUI

extension View {
    /// The Spickzettel for a sheet: the plain one; on an Abruf sheet's Lösung table none (the
    /// answer is in the table: `SchreibblattRecallTable`); on an older Abruf sheet the covered one
    /// with Aufdecken on the dock. `save` writes the sheet after a mark.
    @ViewBuilder
    func schreibblattCrib(for sheet: SchreibblattSheet, layout: SchreibblattLayout, board: PencilBoard,
                          follow: SchreibblattPenFollower,
                          pictures: SchreibblattSheetPictures? = nil,
                          save: @escaping () -> Void) -> some View {
        if layout.isRecallTable {
            modifier(SchreibblattRecallTable(sheet: sheet, layout: layout, board: board, save: save))
        } else if sheet.hideGerman {
            modifier(SchreibblattRecallDock(sheet: sheet, layout: layout, board: board, follow: follow, save: save))
        } else {
            schreibblattCribSheet(layout: layout, board: board, follow: follow, pictures: pictures)
        }
    }
}

struct SchreibblattRecallDock: ViewModifier {
    let sheet: SchreibblattSheet
    let layout: SchreibblattLayout
    let board: PencilBoard
    let follow: SchreibblattPenFollower
    let save: () -> Void

    /// The writing table uncovered; nil while the German is covered.
    @State private var table: Int?

    func body(content: Content) -> some View {
        content
            .schreibblattCribSheet(layout: layout, board: board, follow: follow,
                                   recall: SchreibblattCribRecall(table: table, marks: sheet.recallMarks,
                                                                  onMark: mark, onCover: cover))
            .onAppear {
                offer()
                #if DEBUG
                // `-schreibblatt.debugRecall uncover|marked`: Aufdecken (and two marks) once the
                // canvas is laid out, for a screenshot.
                if let raw = UserDefaults.standard.string(forKey: "schreibblatt.debugRecall") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        toggle()
                        if raw == "marked", let t = table {
                            mark(t, 0, true)
                            mark(t, 1, false)
                        }
                    }
                }
                #endif
            }
            .onDisappear { board.offerAction(nil, perform: nil) }
            .onChange(of: table) { offer() }
            .onChange(of: board.isLocked) {
                if board.isLocked { table = nil }
                offer()
            }
            // The learner moved on: the next table is written from the English again.
            .onChange(of: board.pages?.current) { _, current in
                if let table, let current, current != table { self.table = nil }
            }
    }

    private func offer() {
        guard !board.isLocked else {
            board.offerAction(nil, perform: nil)
            return
        }
        let covered = table == nil
        board.offerAction(PencilBoard.ScreenAction(
            symbol: covered ? "eye" : "eye.slash",
            label: covered ? "Aufdecken, show the German for this table" : "Verdecken, cover the German",
            isOn: !covered)) { toggle() }
    }

    private func toggle() {
        if table == nil {
            table = board.pages?.current ?? 1
            board.announce("Aufdecken · Mark each word ✓ or ✗", symbol: "eye")
        } else {
            cover()
        }
    }

    private func cover() {
        table = nil
        board.announce(String.bi("Verdeckt · Covered"), symbol: "eye.slash")
    }

    private func mark(_ table: Int, _ row: Int, _ right: Bool?) {
        var marks = sheet.recallMarks
        marks.set(right, table: table, row: row)
        sheet.recallMarksData = marks.encoded
        sheet.updatedAt = Date()
        save()
    }
}
