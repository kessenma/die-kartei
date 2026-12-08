//
//  SongLineSheet.swift
//  german-ai-flashcards
//
//  One line of a song up close (docs/SONGS.md ▸ Zeile für Zeile): the German, its English, the
//  spoken forms in it written out, and the tutor's explanation on request. The line itself can
//  be picked as a phrase card.
//

import SwiftUI
import SwiftData

struct SongLineSheet: View {
    @Bindable var song: Song
    let line: String
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    let translator: SongTranslationService
    /// Pick the line (or a part of it) for the deck.
    var onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var revealed = false
    @State private var choosingTutor = false

    /// The song's translation tutor (the reader's rule): the one chosen for it, else the one
    /// that answered its lookups, else the story tutor.
    private var tutor: MLXModel {
        SongTutorRule.model(chosen: song.translationModel ?? song.model, fallback: modelManager.selectedStoryModel)
    }

    private var key: String { SongText.lineKey(line) }
    private var english: String? { song.english(for: line) }
    private var note: String? { song.noteIndex[key] }
    private var forms: [SongSpeechMatch] { SongSpeech.matches(in: line) }
    private var busyHere: Bool { translator.isRunning }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .top) {
                        Text(line)
                            .font(.title3.weight(.medium))
                            .textSelection(.enabled)
                        Spacer(minLength: 8)
                        Button {
                            SpeechService.shared.speak(line)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Hear the line")
                    }
                    .padding(.vertical, 4)
                }
                .themedListRow()

                Section {
                    if translator.retranslatingLine == line {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    } else if let english {
                        if revealed || note != nil {
                            Text(english).font(.body)
                            if tutor.isDownloaded {
                                Button {
                                    Task { await translator.retranslate(line, in: song, model: tutor) }
                                } label: {
                                    Label("Translate again", systemImage: "arrow.clockwise")
                                        .font(.subheadline)
                                }
                                .disabled(busyHere)
                                SongTutorChoiceRow(tutor: tutor) { choosingTutor = true }
                                    .disabled(busyHere)
                            }
                        } else {
                            Button {
                                withAnimation(.snappy) { revealed = true }
                            } label: {
                                Label("Show the English", systemImage: "eye")
                            }
                        }
                    } else if busyHere {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    } else if tutor.isDownloaded {
                        Button {
                            Task {
                                await translator.translate(song, model: tutor, only: [line])
                                revealed = true
                            }
                        } label: {
                            Label("Translate this line", systemImage: "character.book.closed")
                        }
                    } else {
                        Text("No tutor is downloaded yet. Download one in Settings ▸ Models.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("English").themedSectionHeader()
                } footer: {
                    if english != nil, !revealed, note == nil {
                        Text("Say what you think it means first, then look.")
                    }
                }
                .themedListRow()

                if !forms.isEmpty {
                    Section {
                        ForEach(forms, id: \.form.spoken) { match in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(match.span) → \(match.form.standard)").font(.subheadline.weight(.semibold))
                                Text(match.form.explanation).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        BiText("Umgangssprache · Song German").themedSectionHeader()
                    }
                    .themedListRow()
                }

                Section {
                    if let note {
                        Text(note).font(.body)
                    } else if translator.explainingLine == line {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    } else if tutor.isDownloaded {
                        Button {
                            Task { await translator.explain(line, in: song, model: tutor) }
                        } label: {
                            Label("Explain this line", systemImage: "text.bubble")
                        }
                        .disabled(busyHere)
                        if case .failed(let message) = translator.phase {
                            Text(message).font(.caption).foregroundStyle(.orange)
                        }
                    } else {
                        Text("The tutor explains a line once one is downloaded.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    BiText("Erklärung · What's going on").themedSectionHeader()
                } footer: {
                    if note != nil {
                        Text("Written by \(tutor.rawValue). Tutors can be wrong about songs: if it sounds odd, ask your teacher.")
                    } else {
                        Text("What the line means, the spoken forms in it, and one thing worth noticing.")
                    }
                }
                .themedListRow()

                Section {
                    Button {
                        onPick(line.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)))
                        dismiss()
                    } label: {
                        Label("Pick the whole line as a phrase card", systemImage: "text.badge.plus")
                    }
                } footer: {
                    Text("To pick single words, close this and tap them in the lyrics with Collect on.")
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Zeile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        // On the sheet's root, not a row: this sheet is itself a sheet (ModelPickerButton.present).
        .sheet(isPresented: $choosingTutor) {
            ModelPickerSheet(selection: SongTutorChoiceRow.binding(song: song, current: tutor, context: modelContext),
                             modelManager: modelManager, mlxService: mlxService, only: SongTutorRule.offers)
        }
    }
}

/// „with: Gemma 4 E2B German Tutor ▾“: which tutor translates this song. Opens the shared model
/// picker limited to the German tutors and Apple Intelligence (asked with its permissive
/// guardrails, SongTutor.swift).
struct SongTutorChoiceRow: View {
    let tutor: MLXModel
    var choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 6) {
                Text("with:").foregroundStyle(.secondary)
                Text(tutor.rawValue).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
        .accessibilityLabel("Translating with \(tutor.rawValue). Choose another tutor")
    }

    /// The song's translation tutor, written where it syncs (`translationModelRaw`).
    @MainActor
    static func binding(song: Song, current: MLXModel, context: ModelContext) -> Binding<MLXModel> {
        Binding(get: { current }, set: { model in
            guard song.translationModelRaw != model.rawValue else { return }
            song.translationModelRaw = model.rawValue
            song.updatedAt = .now
            try? context.save()
        })
    }
}

/// Fix what the lyrics library got wrong, or paste the lyrics anew.
struct SongEditSheet: View {
    @Bindable var song: Song
    var onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var artist = ""
    @State private var lyrics = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Artist", text: $artist)
                }
                Section {
                    TextEditor(text: $lyrics)
                        .font(.body)
                        .frame(minHeight: 320)
                } header: {
                    Text("Songtext")
                } footer: {
                    Text("A blank line starts a new stanza. Lines you change lose their English; the tutor translates them again on request.")
                }
            }
            .navigationTitle("Edit the song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty
                                  || lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                title = song.title
                artist = song.artist
                lyrics = song.lyrics
            }
        }
    }

    private func save() {
        song.title = title.trimmingCharacters(in: .whitespaces)
        song.artist = artist.trimmingCharacters(in: .whitespaces)
        let cleaned = SongText.cleaned(lyrics)
        if cleaned != song.lyrics {
            song.lyrics = cleaned
            // Edited by hand now: the library's timed copy no longer matches.
            song.syncedLyrics = nil
        }
        song.updatedAt = .now
        try? modelContext.save()
        onSaved()
        dismiss()
    }
}
