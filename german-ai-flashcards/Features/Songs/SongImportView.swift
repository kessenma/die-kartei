//
//  SongImportView.swift
//  german-ai-flashcards
//
//  Bring a song in (docs/SONGS.md ▸ Ein Lied holen): a Spotify, YouTube, Apple Music or SoundCloud link says
//  which song it is (`SongLinkResolver`), LRCLIB finds its lyrics (`LRCLIBClient`), the learner
//  picks the right version and saves it. A search by title works the same without a link, and
//  the lyrics can always be pasted by hand.
//

import SwiftUI
import SwiftData

struct SongImportView: View {
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    /// A link handed over from outside (a debug argument for now; a share extension later).
    var initialLink: String? = nil
    /// The saved song, and whether to start translating its lines as it opens.
    var onOpen: (Song, _ translate: Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]

    enum Phase: Equatable {
        case idle
        case resolving
        case searching
        case done
        case failed(String)
    }

    @State private var linkText = ""
    @State private var queryText = ""
    @State private var phase: Phase = .idle
    /// What the link said: shown above the results, and the title and artist searched for.
    @State private var reference: SongReference?
    @State private var linkKind: SongLinkKind?
    @State private var linkURL: URL?
    @State private var matches: [LyricsMatch] = []
    @State private var startedInitial = false
    /// The best match of a link, opened as soon as its lyrics are found; Back shows the others.
    @State private var previewMatch: LyricsMatch?
    @FocusState private var focus: Field?

    enum Field { case link, query }

    private var busy: Bool { phase == .resolving || phase == .searching }

    var body: some View {
        NavigationStack {
            List {
                linkSection
                searchSection
                resultsSection
                pasteSection
            }
            .themedListScreen()
            .scrollDismissesKeyboard(.interactively)
            .navigationDestination(item: $previewMatch) { match in
                preview(match)
            }
            .navigationTitle("Ein Lied · Add a song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .onAppear {
                if let initialLink, !startedInitial {
                    startedInitial = true
                    linkText = initialLink
                    findFromLink()
                }
            }
        }
    }

    // MARK: - Sections

    private var linkSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("Spotify, YouTube, Apple Music or SoundCloud link", text: $linkText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .submitLabel(.search)
                    .focused($focus, equals: .link)
                    .onSubmit(findFromLink)
                if linkText.isEmpty {
                    PasteButton(payloadType: String.self) { strings in
                        guard let first = strings.first else { return }
                        Task { @MainActor in
                            linkText = first
                            findFromLink()
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                } else {
                    Button {
                        linkText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear the link")
                }
            }
            Button {
                findFromLink()
            } label: {
                Label("Find the lyrics", systemImage: "music.note.list")
            }
            .disabled(linkText.trimmingCharacters(in: .whitespaces).isEmpty || busy)
        } header: {
            Text("Von einem Link · From a link").themedSectionHeader()
        } footer: {
            Text("In Spotify, YouTube, Apple Music or SoundCloud, tap Share ▸ Copy link on the song, then paste it here.")
        }
        .themedListRow()
    }

    private var searchSection: some View {
        Section {
            TextField("Title and artist, e.g. Pocahontas AnnenMayKantereit", text: $queryText)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focus, equals: .query)
                .onSubmit(search)
            Button {
                search()
            } label: {
                Label("Search", systemImage: "magnifyingglass")
            }
            .disabled(queryText.trimmingCharacters(in: .whitespaces).isEmpty || busy)
        } header: {
            Text("Suchen · Search").themedSectionHeader()
        }
        .themedListRow()
    }

    @ViewBuilder
    private var resultsSection: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .resolving, .searching:
            Section {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(phase == .resolving ? "Reading the link…" : "Looking for the lyrics…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .themedListRow()
        case .failed(let message):
            Section {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
            .themedListRow()
        case .done:
            Section {
                ForEach(matches) { match in
                    NavigationLink {
                        preview(match)
                    } label: {
                        SongMatchRow(match: match, alreadySaved: existing(match) != nil)
                    }
                }
            } header: {
                if let reference {
                    Text("\(linkKind?.label ?? "Link"): \(reference.title)\(reference.artist.map { " · \($0)" } ?? "")")
                        .themedSectionHeader()
                } else {
                    Text("Gefunden · Found").themedSectionHeader()
                }
            } footer: {
                Text("The best match is first. Open one to check its lyrics before you save it.")
            }
            .themedListRow()
        }
    }

    private var pasteSection: some View {
        Section {
            NavigationLink {
                SongPasteForm(initialTitle: reference?.title ?? "", initialArtist: reference?.artist ?? "",
                              canTranslate: canTranslate) { title, artist, lyrics, translate in
                    savePasted(title: title, artist: artist, lyrics: lyrics, translate: translate)
                }
            } label: {
                Label("Paste the lyrics yourself", systemImage: "doc.on.clipboard")
            }
            Link(destination: SongSources.lrclibAbout) {
                Label("Where the lyrics come from: lrclib.net", systemImage: "arrow.up.right.square")
            }
        } footer: {
            Text(SongSources.privacyNote)
        }
        .themedListRow()
    }

    private func preview(_ match: LyricsMatch) -> some View {
        SongLyricsPreview(match: match, canTranslate: canTranslate, alreadySaved: existing(match) != nil) {
            save(match, translate: $0)
        }
    }

    // MARK: - Actions

    private func findFromLink() {
        focus = nil
        guard let url = SongLinkResolver.firstURL(in: linkText) else {
            phase = .failed(SongLinkError.notALink.errorDescription ?? "")
            return
        }
        // Saved from this link before: open it, nothing fetched.
        if let saved = SongMatch.existing(link: url, in: songs) {
            open(saved, translate: false)
            return
        }
        phase = .resolving
        matches = []
        reference = nil
        Task {
            do {
                let resolved = try await SongLinkResolver.resolve(url)
                linkKind = resolved.kind
                linkURL = url
                reference = resolved.reference
                // Saved before under another link (or from a search): no lyrics lookup.
                if let saved = SongMatch.existing(reference: resolved.reference, in: songs) {
                    phase = .idle
                    open(saved, translate: false)
                    return
                }
                phase = .searching
                let found = try await LRCLIBClient.search(
                    artist: resolved.reference.artist, title: resolved.reference.title,
                    duration: resolved.reference.durationSeconds
                )
                finish(found)
                previewMatch = matches.first
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func search() {
        focus = nil
        let query = queryText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        if let saved = SongMatch.existing(query: query, in: songs) {
            open(saved, translate: false)
            return
        }
        phase = .searching
        matches = []
        reference = nil
        linkKind = nil
        linkURL = nil
        Task {
            do {
                finish(try await LRCLIBClient.search(query: query))
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func finish(_ found: [LyricsMatch]) {
        matches = Array(found.prefix(12))
        phase = matches.isEmpty ? .failed(LyricsError.nothingFound.errorDescription ?? "") : .done
    }

    private func existing(_ match: LyricsMatch) -> Song? {
        SongMatch.existing(match, in: songs)
    }

    /// A German tutor is on this device, so „Save & translate“ can start straight away.
    private var canTranslate: Bool { StoryStudyService.readyModel != nil }

    private func save(_ match: LyricsMatch, translate: Bool) {
        if let existing = existing(match) {
            open(existing, translate: translate)
            return
        }
        let song = Song(
            title: match.trackName,
            artist: match.artistName,
            lyrics: match.text,
            sourceKind: linkKind.map(Song.SourceKind.init(link:)) ?? .search
        )
        song.album = match.albumName
        song.durationSeconds = match.duration ?? reference?.durationSeconds
        song.syncedLyrics = match.hasSyncedLyrics ? match.syncedLyrics : nil
        song.lyricsProviderRaw = "lrclib"
        song.lyricsProviderID = String(match.id)
        song.sourceURL = linkURL?.absoluteString
        modelContext.insert(song)
        try? modelContext.save()
        open(song, translate: translate)
    }

    private func savePasted(title: String, artist: String, lyrics: String, translate: Bool) {
        let song = Song(title: title, artist: artist, lyrics: SongText.cleaned(lyrics),
                        sourceKind: linkKind.map(Song.SourceKind.init(link:)) ?? .paste)
        song.sourceURL = linkURL?.absoluteString
        song.durationSeconds = reference?.durationSeconds
        modelContext.insert(song)
        try? modelContext.save()
        open(song, translate: translate)
    }

    private func open(_ song: Song, translate: Bool) {
        dismiss()
        DispatchQueue.main.async { onOpen(song, translate) }
    }
}

struct SongMatchRow: View {
    let match: LyricsMatch
    var alreadySaved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(match.trackName).font(.body.weight(.medium)).lineLimit(1)
                if alreadySaved {
                    Text("Saved").font(.caption2.weight(.semibold)).foregroundStyle(.green)
                }
            }
            Text([match.artistName, match.albumName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            HStack(spacing: 10) {
                if let duration = match.durationLabel {
                    Label(duration, systemImage: "clock")
                }
                Label("\(match.lineCount) Zeilen", systemImage: "text.alignleft")
                if match.hasSyncedLyrics {
                    Label("timed", systemImage: "music.mic")
                }
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            if let first = SongText.stanzas(of: match.text).first?.first {
                Text(first)
                    .font(.caption)
                    .italic()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

/// The bar under a song about to be saved: Back on the left, and on the right „Save“ and
/// „Save & translate“ (the second opens the song with the tutor already putting the English under
/// its lines; without a tutor on the device only „Save“ is offered). A song saved already gets one
/// „Open“ instead.
struct SongSaveBar: View {
    var canTranslate: Bool
    var disabled = false
    var alreadySaved = false
    var onBack: (() -> Void)? = nil
    var onSave: (_ translate: Bool) -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").frame(minWidth: 22)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Back")
                }
                Spacer(minLength: 0)
                Group {
                    if alreadySaved {
                        Button {
                            onSave(false)
                        } label: {
                            Label("Open the song", systemImage: "music.note.list")
                        }
                        .buttonStyle(.borderedProminent)
                    } else if canTranslate {
                        Button {
                            onSave(false)
                        } label: {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            onSave(true)
                        } label: {
                            Label("Save & translate", systemImage: "character.book.closed")
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        // Alone, it is the screen's one action.
                        Button {
                            onSave(false)
                        } label: {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .disabled(disabled)
            }
            .controlSize(.large)
            if alreadySaved {
                Text("This song is in your songs already.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if !canTranslate {
                Text("Download a German tutor in Settings ▸ Models to translate the lines.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// The lyrics of one search result, to check before saving.
struct SongLyricsPreview: View {
    let match: LyricsMatch
    var canTranslate = false
    var alreadySaved = false
    var onSave: (_ translate: Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                SongMatchRow(match: match)
            }
            .themedListRow()
            Section {
                ForEach(Array(SongText.stanzas(of: match.text).enumerated()), id: \.offset) { _, stanza in
                    Text(stanza.joined(separator: "\n"))
                        .font(.body)
                        .padding(.vertical, 4)
                }
            } header: {
                Text("Songtext").themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(match.trackName)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            SongSaveBar(canTranslate: canTranslate, alreadySaved: alreadySaved, onBack: { dismiss() }, onSave: onSave)
        }
    }
}

/// Lyrics typed or pasted in.
struct SongPasteForm: View {
    var initialTitle = ""
    var initialArtist = ""
    var canTranslate = false
    var onSave: (_ title: String, _ artist: String, _ lyrics: String, _ translate: Bool) -> Void

    @State private var title = ""
    @State private var artist = ""
    @State private var lyrics = ""
    @State private var loaded = false
    @Environment(\.dismiss) private var dismiss

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section {
                TextField("Title", text: $title)
                TextField("Artist", text: $artist)
            }
            Section {
                TextEditor(text: $lyrics)
                    .font(.body)
                    .frame(minHeight: 280)
            } header: {
                Text("Songtext")
            } footer: {
                Text("Paste the lyrics from anywhere. A blank line starts a new stanza; labels like [Refrain] are taken out.")
            }
        }
        .navigationTitle("Paste the lyrics")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            SongSaveBar(canTranslate: canTranslate, disabled: !canSave, onBack: { dismiss() }) { translate in
                onSave(title.trimmingCharacters(in: .whitespaces), artist.trimmingCharacters(in: .whitespaces), lyrics, translate)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            title = initialTitle
            artist = initialArtist
        }
    }
}
