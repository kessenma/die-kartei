//
//  StoryRetellPencilSheet.swift
//  german-ai-flashcards
//
//  Nacherzählen by Pencil (iPad): a ruled page, then "Read my handwriting", which is the
//  Schreiben page's reading (`JournalInkReader` in bands, the line-by-line confirm sheet
//  `JournalHandwritingSheet`). Only the confirmed text reaches the retelling; the ink is kept by
//  the retell screen while it is up and never written to disk.
//

import SwiftUI

struct StoryRetellPencilSheet: View {
    @Binding var ink: Data?
    /// What is already typed, so the reading can replace it or go after it.
    let typedText: String
    let accent: Color
    /// The confirmed text, replacing the retelling's text (the confirm sheet asked how).
    let onText: (String) -> Void
    /// "Take the text and check it".
    let onCheck: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reading = false

    /// A page about two thirds of an upright iPad: room for five sentences in a large hand.
    static let pageSize = CGSize(width: JournalInkStore.pageWidth, height: 704)

    var body: some View {
        // The pad goes away before the reading starts, which hands over its last strokes (the
        // pad saves on a debounce and on the way out).
        if reading {
            JournalHandwritingSheet(source: .init(
                ink: { ink.map { ($0, Self.pageSize.height) } },
                typedText: { typedText },
                take: { text, _ in onText(text) },
                cancel: { reading = false }
            )) { check in
                if check { onCheck() }
            }
        } else {
            NavigationStack {
                PencilPad(ink: ink, size: Self.pageSize, lines: true, accent: accent) { data in
                    ink = data
                }
                .navigationTitle("Stift · Pencil")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Schließen") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Lesen · Read my handwriting") { reading = true }
                    }
                }
            }
        }
    }
}
