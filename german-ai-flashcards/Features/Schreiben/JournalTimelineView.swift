//
//  JournalTimelineView.swift
//  german-ai-flashcards
//
//  Every entry, newest first, by month. The rows read only scalar fields off the row (title,
//  first line, counts), never the ink, so listing never opens a file.
//

import SwiftData
import SwiftUI

struct JournalTimelineView: View {
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService

    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\JournalEntry.day, order: .reverse),
                  SortDescriptor(\JournalEntry.updatedAt, order: .reverse)])
    private var entries: [JournalEntry]

    @State private var filter: Filter = .all

    typealias Filter = JournalEntries.Filter

    private var shown: [JournalEntry] { entries.filter { filter.includes($0) } }

    /// (month label, entries) newest month first (`JournalEntries.months`, shared with Android).
    private var months: [(label: String, entries: [JournalEntry])] { JournalEntries.months(shown) }

    var body: some View {
        List {
            Section {
                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases) { f in Text(f.label).tag(f) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if shown.isEmpty {
                Section {
                    ContentUnavailableView("Noch nichts geschrieben", systemImage: "square.and.pencil",
                                           description: Text("Your entries and essays will be listed here, month by month."))
                }
                .listRowBackground(Color.clear)
            }

            ForEach(months, id: \.label) { month in
                Section {
                    ForEach(month.entries) { entry in
                        NavigationLink {
                            JournalEntryView(entry: entry, modelManager: modelManager, mlxService: mlxService)
                        } label: {
                            JournalEntryRow(entry: entry)
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { JournalEntryStore.delete(month.entries[index], in: modelContext) }
                    }
                } header: {
                    Text(month.label).themedSectionHeader()
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Alle Einträge")
    }
}
