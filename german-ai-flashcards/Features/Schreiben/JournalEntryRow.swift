//
//  JournalEntryRow.swift
//  german-ai-flashcards
//
//  One entry in a list (the hub's Zuletzt, the timeline): kind, title or first line, date, and
//  what has happened to it. Reads only scalar fields, never the ink. Shared with Android, which
//  passes its journal records (`JournalEntryFacts`).
//

import SwiftUI

/// One entry in a list: kind, title or first line, date, and what has happened to it.
struct JournalEntryRow: View {
    let entry: any JournalEntryFacts

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: entry.kind.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(SchreibenTile.tint)
                .frame(width: 28)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.displayTitle)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(entry.dateLine)
                    Text("·")
                    Text("\(entry.wordCount) \(entry.wordCount == 1 ? "word" : "words")")
                    if entry.hasInk {
                        Image(systemName: "pencil.tip").spokenAs("Handwritten")
                    }
                    if entry.hasCheck {
                        Image(systemName: entry.checkIsStale ? "checkmark.circle.trianglebadge.exclamationmark" : "checkmark.circle")
                            .spokenAs(entry.checkIsStale ? "Checked, edited since" : "Checked")
                    }
                    if entry.sharedWithCoachAt != nil {
                        Image(systemName: "person.crop.circle.badge.checkmark").spokenAs("Shared with the coach")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
