//
//  SongTutorSheets.swift
//  german-ai-flashcards
//
//  The tutor on more than one line (docs/SONGS.md ▸ Erklärungen): a few lines picked in the
//  reader explained together (`SongPassageSheet`), and the learner's own questions about the
//  song (`SongAskSheet`). Both are kept with the song in its notes (SongFacts.swift ▸
//  SongNoteKey), so they sync like a line's explanation and open again without the tutor.
//

import SwiftUI
import SwiftData

/// A few lines explained together. Explains them on appear when they haven't been before.
struct SongPassageSheet: View {
    @Bindable var song: Song
    let lines: [String]
    let tutor: MLXModel
    let translator: SongTranslationService

    @Environment(\.dismiss) private var dismiss

    private var note: String? { song.passageNote(for: lines) }
    private var working: Bool { translator.explainingPassage != nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line).font(.body.weight(.medium))
                            if let english = song.english(for: line) {
                                Text(english).font(.subheadline).italic().foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("\(lines.count) Zeilen · Lines").themedSectionHeader()
                }
                .themedListRow()

                Section {
                    if working {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    } else if let note {
                        Text(note).font(.body).textSelection(.enabled)
                        if tutor.isDownloaded {
                            Button {
                                explain()
                            } label: {
                                Label("Explain again", systemImage: "arrow.clockwise").font(.subheadline)
                            }
                        }
                    } else if tutor.isDownloaded {
                        Button {
                            explain()
                        } label: {
                            Label("Explain these lines", systemImage: "text.bubble")
                        }
                    } else {
                        Text("The tutor explains lines once one is downloaded. Download one in Settings ▸ Models.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if case .failed(let message) = translator.phase, !working {
                        Text(message).font(.caption).foregroundStyle(.orange)
                    }
                } header: {
                    BiText("Erklärung · What's going on").themedSectionHeader()
                } footer: {
                    Text(note == nil
                         ? "What the lines say together, the spoken forms in them, and one thing worth noticing."
                         : "Written by \(tutor.rawValue) and kept with the song. Tutors can be wrong about songs: if it sounds odd, ask your teacher.")
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Erklärung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            if note == nil, tutor.isDownloaded, !translator.isRunning { explain() }
        }
    }

    private func explain() {
        let (service, song, lines, tutor) = (translator, song, lines, tutor)
        Task { await service.explain(lines: lines, in: song, model: tutor) }
    }
}

/// „Frag zum Lied“: the learner's questions about the song, answered from its lyrics.
struct SongAskSheet: View {
    @Bindable var song: Song
    let tutor: MLXModel
    let translator: SongTranslationService

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @FocusState private var typing: Bool

    private var asking: String? { translator.askingQuestion }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if tutor.isDownloaded {
                        TextField("Ask in English or German", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .focused($typing)
                            .submitLabel(.send)
                            .onSubmit(send)
                            .disabled(asking != nil)
                        Button {
                            send()
                        } label: {
                            Label("Ask", systemImage: "paperplane")
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || asking != nil)
                    } else {
                        Text("No tutor is downloaded yet. Download one in Settings ▸ Models to ask about songs.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    BiText("Deine Frage · Your question").themedSectionHeader()
                } footer: {
                    Text("The tutor reads the lyrics and answers from them. It knows nothing about the band beyond what it was trained on, so it may be wrong about facts.")
                }
                .themedListRow()

                if tutor.isDownloaded, asking == nil, draft.isEmpty {
                    Section {
                        ForEach(SongPrompts.suggestedQuestions, id: \.self) { question in
                            Button {
                                draft = question
                                send()
                            } label: {
                                Label(question, systemImage: "text.bubble")
                                    .font(.subheadline)
                            }
                        }
                    } header: {
                        BiText("Zum Beispiel · For example").themedSectionHeader()
                    }
                    .themedListRow()
                }

                if let asking {
                    Section {
                        Text(asking).font(.subheadline.weight(.semibold))
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .themedListRow()
                } else if case .failed(let message) = translator.phase {
                    Section {
                        Text(message).font(.caption).foregroundStyle(.orange)
                    }
                    .themedListRow()
                }

                let answered = song.questions.filter { $0.question != asking }
                if !answered.isEmpty {
                    Section {
                        ForEach(answered) { pair in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(pair.question).font(.subheadline.weight(.semibold))
                                Text(pair.answer).font(.body).textSelection(.enabled)
                            }
                            .padding(.vertical, 2)
                        }
                    } header: {
                        BiText("Gefragt · Asked before").themedSectionHeader()
                    } footer: {
                        Text("Kept with the song. Ask the same question again for a new answer.")
                    }
                    .themedListRow()
                }
            }
            .themedListScreen()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Frag zum Lied")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { typing = false }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func send() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, asking == nil else { return }
        typing = false
        draft = ""
        let (service, song, tutor) = (translator, song, tutor)
        Task { await service.ask(question, in: song, model: tutor) }
    }
}
