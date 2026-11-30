//
//  GameSetupSections.swift
//  german-ai-flashcards
//
//  The source rows of the Spiele setup screen (`GameSetupView`), as a Section-bodied view so both
//  apps draw the same rows: iOS from its SwiftData decks and courses, Android from its deck
//  records. Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).
//

import SwiftUI

/// One group of sources: the Goethe lists, the learner's decks, the Deutschkurs courses.
struct GameSourceSection: View {
    let rows: [GameSourceSummary]
    let header: String
    var footer: String? = nil
    let choose: (GameSourceSummary) -> Void

    var body: some View {
        Section {
            ForEach(rows) { row in
                Button {
                    choose(row)
                } label: {
                    SourcePickerRow(title: row.title, subtitle: row.subtitle,
                                    icon: Self.icon(for: row.source), isEnough: row.isEnough)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text(header).themedSectionHeader()
        } footer: {
            if let footer { Text(footer).font(.caption2) }
        }
        .themedListRow()
    }

    static func icon(for source: GameWordSource) -> String {
        switch source {
        case .goethe:   "text.book.closed"
        case .deck:     "rectangle.stack"
        case .deckMix:  "square.stack.3d.up"
        case .course:   "graduationcap"
        case .aiTopic:  "sparkles"
        }
    }
}

extension GameSourceSummary {
    /// Which section of the setup screen the row goes in.
    var isGoethe: Bool { if case .goethe = source { true } else { false } }
    var isDeck: Bool { if case .deck = source { true } else { false } }
    var isCourse: Bool { if case .course = source { true } else { false } }
}
