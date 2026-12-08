//
//  TeacherReportView.swift
//  german-ai-flashcards
//
//  Bericht für die Lehrerin (roadmap item 15, DLI-TI: feedback in writing that names the
//  deficiencies and the actions). One page per course since the last session: time practised, words
//  learned, words that keep failing, weak grammar with two real examples each, homework, the open
//  questions. The learner reads and edits it before sharing; nothing is sent automatically.
//  Shared with Android: each app gathers the report and shares it in TeacherReportView+Platform.swift
//  (the text itself is the core's `TeacherReport`).
//

#if !os(Android)
import SwiftData
#endif
import SwiftUI

struct TeacherReportView: View {
    let course: TeacherReportCourse

    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @State var text = ""

    var body: some View {
        List {
            Section {
                TextEditor(text: $text)
                    .font(.callout)
                    .frame(minHeight: 360)
            } header: {
                Text(verbatim: BilingualLabel.text("Bericht · Your report")).themedSectionHeader()
            } footer: {
                Text("Built from what the app saw since your last session. Read it, change anything, then share it. Nothing is sent for you.")
            }
            .themedListRow()

            Section {
                shareRows
                Button {
                    text = buildReport()
                } label: {
                    Label("Start over from the data", decorativeSystemImage: "arrow.counterclockwise")
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle("Bericht für die Lehrerin")
        .onAppear {
            if text.isEmpty { text = buildReport() }
        }
    }
}
