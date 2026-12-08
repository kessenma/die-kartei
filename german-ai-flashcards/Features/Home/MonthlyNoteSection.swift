//
//  MonthlyNoteSection.swift
//  german-ai-flashcards
//
//  Monatsbericht (roadmap item 10, DLI-TI: "at least once a month, this feedback will be in
//  writing"). A short written note beside the week in review: what got better over about a month
//  and what to do next. Built from the weekly snapshots ("Dein Weg"), no tutor needed. Earned fill
//  only: a blueprint estimate is never reported as progress. The note's rules are MonthlyNote.swift
//  (DieKarteiCore); this section is shared with Android.
//

import SwiftUI

struct MonthlyNoteSection: View {
    @State var note: MonthlyNote?
    @State var expanded = false

    var body: some View {
        Group {
            if let note {
                Section {
                    DisclosureGroup(isExpanded: $expanded) {
                        VStack(alignment: .leading, spacing: 10) {
                            if !note.better.isEmpty {
                                Text(verbatim: BilingualLabel.text("Besser geworden · What got better")).font(.subheadline.weight(.semibold))
                                ForEach(note.better, id: \.self) { Label($0, decorativeSystemImage: "arrow.up.right").font(.callout) }
                            }
                            Text(verbatim: BilingualLabel.text("Als Nächstes · What to do next")).font(.subheadline.weight(.semibold))
                                .padding(.top, 4)
                            ForEach(note.next, id: \.self) { Label($0, decorativeSystemImage: "arrow.right").font(.callout) }
                        }
                        .padding(.vertical, 4)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: BilingualLabel.text("Monatsbericht · Your month")).font(.headline)
                            Text("\(note.from.formatted(date: .abbreviated, time: .omitted)) – \(note.to.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text("Written from your weekly snapshots: only progress you earned, never an estimate.")
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .task { note = MonthlyNoteBuilder.note(snapshots: ProgressSnapshotStore.document().snapshots) }
    }
}
