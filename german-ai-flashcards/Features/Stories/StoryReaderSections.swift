import SwiftUI

// Shared with the Android app (DieKarteiAndroid/shared_views.txt). The story reader's plain
// sections, moved out of StoryDetailView.swift so both apps' readers draw them: the stats line
// under the header, the glossary, the looked-up words and the Start Questions row.

/// "140 Wörter · Best: 80% · 3:05" under the story's header.
struct StoryStatsLine: View {
    let wordCount: Int
    let bestScore: Int?
    /// Seconds with this story so far, the running clock.
    let seconds: Int

    var body: some View {
        HStack(spacing: 12) {
            Label("\(wordCount) Wörter", decorativeSystemImage: "text.alignleft")
            if let best = bestScore {
                Label("Best: \(best)%", decorativeSystemImage: "checkmark.seal")
            }
            Label(StoryProgressService.formatClock(seconds),
                  decorativeSystemImage: "timer")
                .monospacedDigit()
                .accessibilityLabel("Time spent with this story")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// The model's glossary for the story, each word with a speaker button.
struct StoryGlossarySection: View {
    let entries: [GlossaryEntry]
    /// The glossary's words are marked in the text above (the footer says so).
    var marksWords = false

    var body: some View {
        if !entries.isEmpty {
            Section {
                ForEach(StoryWordKey.keyed(entries, "glossary")) { key in
                    StoryWordRow(entry: key.entry)
                }
            } header: {
                Text("Glossar").themedSectionHeader()
            } footer: {
                if marksWords {
                    Text("The dotted words in the story above are the ones listed here.")
                }
            }
            .themedListRow()
        }
    }
}

/// The words this learner double-tapped in this story, kept with it. Separate from the glossary:
/// that one is what the model thought would be hard, this one is what actually was.
struct StoryLookupSection: View {
    let entries: [GlossaryEntry]
    let onDelete: (IndexSet) -> Void

    var body: some View {
        if !entries.isEmpty {
            Section {
                ForEach(StoryWordKey.keyed(entries, "lookup")) { key in
                    StoryWordRow(entry: key.entry)
                }
                .onDelete(perform: onDelete)
            } header: {
                Text("Unbekannte Wörter").themedSectionHeader()
            } footer: {
                Text("Words you looked up here, marked in the story with a red dashed underline. Double-tapping one again answers straight from this list, with no wait. Swipe to remove.")
            }
            .themedListRow()
        }
    }
}

/// A word row's identity, named by its section too: Android's List keys the rows of every section
/// together, and a word can be in both the glossary and the looked-up words.
struct StoryWordKey: Identifiable {
    let id: String
    let entry: GlossaryEntry

    static func keyed(_ entries: [GlossaryEntry], _ section: String) -> [StoryWordKey] {
        // The offset too: a tutor's glossary can list a word twice, and SkipUI's List aborts on a
        // repeated key („Key … was already used“).
        entries.enumerated().map { StoryWordKey(id: section + "|\($0.offset)|" + $0.element.id, entry: $0.element) }
    }
}

/// One glossary or looked-up word: German, English, and a speaker button.
struct StoryWordRow: View {
    let entry: GlossaryEntry

    var body: some View {
        HStack(spacing: 10) {
            Text(entry.german)
                .fontWeight(.medium)
            Spacer()
            Text(entry.english)
                .foregroundStyle(.secondary)
            Button {
                SpeechService.shared.speak(entry.german)
            } label: {
                Image(systemName: "speaker.wave.2")
                    .spokenAs("Listen")
            }
            .buttonStyle(.borderless)
        }
        .font(.subheadline)
    }
}

/// Start Questions, or a note that the story has none.
struct StoryQuestionsSection: View {
    let count: Int
    /// Hören mode: the footer says to answer from what was heard.
    let isListening: Bool
    let background: LinearGradient
    let onStart: () -> Void

    var body: some View {
        Section {
            if count == 0 {
                Label("No questions were generated for this story.", decorativeSystemImage: "questionmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button(action: onStart) {
                    Label("Start Questions (\(count))", decorativeSystemImage: "checklist")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(.white)
                }
                .listRowBackground(background)
            }
        } footer: {
            if count > 0 {
                Text(isListening
                     ? "Answer from what you heard — you can replay the audio during the questions."
                     : "The story stays within reach during the questions, like the real exam.")
            }
        }
    }
}
