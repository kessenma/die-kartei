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

// MARK: - Nacherzählen · Retell (docs/ON_DEVICE_AI.md ▸ 5)

/// The story screen's last row: opens Nacherzählen. `pictures` is false where stories have no
/// pictures (Android): the cues are then the story's words.
struct StoryRetellEntrySection: View {
    var pictures = true
    let onOpen: () -> Void

    var body: some View {
        Section {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Image(systemName: "text.bubble")
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nacherzählen · Retell")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(pictures
                             ? "Tell it again in 3–5 German sentences, with the pictures as cues."
                             : "Tell it again in 3–5 German sentences, with words from the story as cues.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } footer: {
            Text("The text hides while you write. The tutor checks your German; you tick the key points.")
        }
        .themedListRow()
    }
}

/// Under Hören's compare card once Fertig is pressed: on to Nacherzählen.
struct StoryRetellContinueButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Weiter: Nacherzählen · Retell it", decorativeSystemImage: "text.bubble")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }
}
