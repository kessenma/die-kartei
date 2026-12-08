import Foundation
import SwiftUI
@testable import DieKarteiCore

// Lieder · Songs on Android (docs/SONGS.md ▸ Android): iOS's song list, add sheet, reader, line
// sheet and edit sheet (Features/Songs/), with iOS's structure and labels. The iOS files read
// SwiftData and the MLX tutor directly, so these are Android's copies of the screens; everything
// they decide with is the shared core's: `SongLinkResolver` and `LRCLIBClient` (which song, which
// lyrics), `SongSpeech` (spoken forms), `SongVocab` (coverage), `SongLineTranslator` (line by line,
// echo check and one-line retry, explain), `SongRecord`/`SongFacts` (the synced song).

// MARK: - List (iOS SongListView)

struct SongListView: View {
    /// Meins ▸ + ▸ Lied hinzufügen: the add sheet comes up once the list is on screen (iOS `startsAdding`).
    var startsAdding = false
    @State var library = SongLibrary.shared
    @State var showImport = false
    @State var openedSong: UUID?
    /// „Save & translate“: the song opens with its lines being translated.
    @State var translateOnOpen = false
    @State var filterText = ""
    @AppStorage(SongShelf.orderKey) var orderRaw = SongOrder.recent.rawValue
    @AppStorage(SongShelf.showAddedKey) var showAdded = false

    var order: SongOrder { SongOrder(rawValue: orderRaw) ?? .recent }

    /// The songs as listed: filtered by the field above them, in the chosen order.
    var shown: [SongRecord] { SongShelf.sorted(SongShelf.filter(library.songs, filterText), by: order) }

    var body: some View {
        List {
            if library.songs.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "music.note")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text("No songs yet").font(.headline)
                        Text("Share a German song from Spotify, YouTube, Apple Music or SoundCloud, or search for one, and read its lyrics line by line.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Add a song") { showImport = true }
                            .buttonStyle(.borderedProminent)
                            .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .themedListRow()
            } else {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                        TextField("Title or artist", text: $filterText)
                            .autocorrectionDisabled()
                        if !filterText.isEmpty {
                            Button {
                                filterText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).spokenAs("Clear the filter")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                .themedListRow()
                if shown.isEmpty {
                    Section {
                        Text("No song matches „\(filterText)“.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .themedListRow()
                }
                Section {
                    ForEach(shown, id: \.id) { song in
                        NavigationLink {
                            SongDetailView(songID: song.id)
                        } label: {
                            SongRow(song: song, cardCount: library.deck(for: song).map { library.cards(of: $0.id).count } ?? 0,
                                    added: showAdded ? SongShelf.addedLabel(song.createdAt) : nil)
                        }
                    }
                    .onDelete { offsets in
                        let listed = shown
                        let ids = offsets.map { listed[$0].id }
                        for id in ids { library.delete(id) }
                    }
                } footer: {
                    Text("Swipe to remove a song. Its flashcard deck stays in the Library.")
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .biNavigationTitle("Lieder · Songs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !library.songs.isEmpty {
                    Menu {
                        ForEach(SongOrder.allCases) { option in
                            Button(option == order ? "✓ \(option.label)" : option.label) { orderRaw = option.rawValue }
                        }
                        Divider()
                        Button(showAdded ? "✓ Show when added" : "Show when added") { showAdded.toggle() }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle").spokenAs("Order and dates")
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showImport = true
                } label: {
                    Image(systemName: "plus").spokenAs("Add a song")
                }
            }
        }
        .navigationDestination(isPresented: Binding(get: { openedSong != nil }, set: { if !$0 { openedSong = nil } })) {
            if let openedSong { SongDetailView(songID: openedSong, startTranslating: translateOnOpen) }
        }
        .sheet(isPresented: $showImport) {
            SongImportView { id, translate in
                translateOnOpen = translate
                openedSong = id
            }
        }
        .onAppear { library.reload() }
        .startsOnce(startsAdding) { showImport = true }
    }
}

struct SongRow: View {
    let song: SongRecord
    let cardCount: Int
    /// „Added 3 Dec“, when the list shows dates.
    var added: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: song.sourceKind.systemImage)
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.body.weight(.medium)).lineLimit(1)
                if !song.artist.isEmpty {
                    Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let added {
                    Text(added).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 10) {
                    if !song.lookups.isEmpty {
                        Label("\(song.lookups.count)", decorativeSystemImage: "character.book.closed")
                    }
                    if cardCount > 0 {
                        Label("\(cardCount)", decorativeSystemImage: "rectangle.stack")
                    }
                    if song.isTranslated {
                        Label("English", decorativeSystemImage: "text.bubble")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

/// The row that leads to the songs, for the Hören room and the Library.
struct SongsEntryRow: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note.list")
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                BiText("Lieder · Songs").font(.body.weight(.medium)).foregroundStyle(.primary)
                Text("Read a German song's lyrics line by line, and see how much of it you already know.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Add sheet (iOS SongImportView)

struct SongImportView: View {
    /// The saved song, and whether to start translating its lines as it opens.
    var onOpen: (UUID, _ translate: Bool) -> Void

    @Environment(\.dismiss) var dismiss
    @State var library = SongLibrary.shared

    enum Phase: Equatable {
        case idle, resolving, searching, done
        case failed(String)
    }

    enum Field: Hashable { case link, query }

    @State var linkText = ""
    @State var queryText = ""
    @State var phase: Phase = .idle
    /// What the link said: shown above the results, and the title and artist searched for.
    @State var reference: SongReference?
    @State var linkKind: SongLinkKind?
    @State var linkURL: URL?
    @State var matches: [LyricsMatch] = []
    /// The best match of a link, opened as soon as its lyrics are found; Back shows the others.
    @State var previewMatch: LyricsMatch?
    @FocusState var focus: Field?

    var busy: Bool { phase == .resolving || phase == .searching }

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
            .navigationDestination(isPresented: Binding(get: { previewMatch != nil }, set: { if !$0 { previewMatch = nil } })) {
                if let previewMatch { preview(previewMatch) }
            }
            .biNavigationTitle("Ein Lied · Add a song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                // iOS puts Done on the keyboard's bar; Android keyboards have none, so it sits
                // in the title bar while a field is being typed in.
                ToolbarItem(placement: .topBarTrailing) {
                    if focus != nil {
                        Button("Done") { focus = nil }
                    }
                }
            }
        }
        // A Skip sheet keeps its state between presentations. On the stack, not its List: the
        // List appears again when a pushed song's Back returns to the results.
        .onAppear {
            linkText = ""
            queryText = ""
            phase = .idle
            reference = nil
            linkKind = nil
            linkURL = nil
            matches = []
            previewMatch = nil
        }
    }

    // MARK: Sections

    var linkSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("Spotify, YouTube, Apple Music or SoundCloud link", text: $linkText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .submitLabel(.search)
                    .focused($focus, equals: .link)
                    // SkipUI hands the keyboard's Search key over as the `.search` trigger.
                    .onSubmit(of: SubmitTriggers.text.union(.search)) { findFromLink() }
                if linkText.isEmpty {
                    Button {
                        guard let pasted = UIPasteboard.general.string, !pasted.isEmpty else { return }
                        linkText = pasted
                        findFromLink()
                    } label: {
                        Image(systemName: "doc.on.clipboard").spokenAs("Paste the link")
                    }
                    .buttonStyle(.borderless)
                } else {
                    Button {
                        linkText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).spokenAs("Clear the link")
                    }
                    .buttonStyle(.borderless)
                }
            }
            Button {
                findFromLink()
            } label: {
                Label("Find the lyrics", decorativeSystemImage: "music.note.list")
            }
            .disabled(linkText.trimmingCharacters(in: .whitespaces).isEmpty || busy)
        } header: {
            BiSectionHeader("Von einem Link · From a link")
        } footer: {
            Text("In Spotify, YouTube, Apple Music or SoundCloud, tap Share ▸ Copy link on the song, then paste it here.")
        }
        .themedListRow()
    }

    var searchSection: some View {
        Section {
            TextField("Title and artist, e.g. Pocahontas AnnenMayKantereit", text: $queryText)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focus, equals: .query)
                .onSubmit(of: SubmitTriggers.text.union(.search)) { search() }
            Button {
                search()
            } label: {
                Label("Search", decorativeSystemImage: "magnifyingglass")
            }
            .disabled(queryText.trimmingCharacters(in: .whitespaces).isEmpty || busy)
        } header: {
            BiSectionHeader("Suchen · Search")
        }
        .themedListRow()
    }

    @ViewBuilder
    var resultsSection: some View {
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
                Label(message, decorativeSystemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
            .themedListRow()
        case .done:
            Section {
                ForEach(matches, id: \.id) { match in
                    NavigationLink {
                        preview(match)
                    } label: {
                        SongMatchRow(match: match, alreadySaved: library.existing(match) != nil)
                    }
                }
            } header: {
                if let reference {
                    Text("\(linkKind?.label ?? "Link"): \(reference.title)\(reference.artist.map { " · \($0)" } ?? "")")
                        .themedSectionHeader()
                } else {
                    BiSectionHeader("Gefunden · Found")
                }
            } footer: {
                Text("The best match is first. Open one to check its lyrics before you save it.")
            }
            .themedListRow()
        }
    }

    var pasteSection: some View {
        Section {
            NavigationLink {
                SongPasteForm(initialTitle: reference?.title ?? "", initialArtist: reference?.artist ?? "",
                              canTranslate: canTranslate) { title, artist, lyrics, translate in
                    savePasted(title: title, artist: artist, lyrics: lyrics, translate: translate)
                }
            } label: {
                Label("Paste the lyrics yourself", decorativeSystemImage: "doc.on.clipboard")
            }
            Link(destination: SongSources.lrclibAbout) {
                Label("Where the lyrics come from: lrclib.net", decorativeSystemImage: "arrow.up.right.square")
            }
        } footer: {
            Text(SongSources.privacyNote)
        }
        .themedListRow()
    }

    func preview(_ match: LyricsMatch) -> some View {
        SongLyricsPreview(match: match, canTranslate: canTranslate, alreadySaved: library.existing(match) != nil) {
            save(match, translate: $0)
        }
    }

    // MARK: Actions

    func findFromLink() {
        focus = nil
        guard let url = SongLinkResolver.firstURL(in: linkText) else {
            phase = .failed(SongLinkError.notALink.errorDescription ?? "")
            return
        }
        // Saved from this link before: open it, nothing fetched.
        if let saved = SongMatch.existing(link: url, in: library.songs) {
            open(saved.id, translate: false)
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
                if let saved = SongMatch.existing(reference: resolved.reference, in: library.songs) {
                    phase = .idle
                    open(saved.id, translate: false)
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

    func search() {
        focus = nil
        let query = queryText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        if let saved = SongMatch.existing(query: query, in: library.songs) {
            open(saved.id, translate: false)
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

    func finish(_ found: [LyricsMatch]) {
        matches = Array(found.prefix(12))
        phase = matches.isEmpty ? .failed(LyricsError.nothingFound.errorDescription ?? "") : .done
    }

    /// A tutor is on this phone, so „Save & translate“ can start straight away.
    var canTranslate: Bool { TutorStore.shared.available != nil }

    func save(_ match: LyricsMatch, translate: Bool) {
        if let existing = library.existing(match) {
            open(existing.id, translate: translate)
            return
        }
        let song = SongRecord.from(match, link: linkKind, url: linkURL, reference: reference)
        guard library.save(song) else { return }
        open(song.id, translate: translate)
    }

    func savePasted(title: String, artist: String, lyrics: String, translate: Bool) {
        let song = SongRecord.pasted(title: title, artist: artist, lyrics: lyrics, link: linkKind, url: linkURL, reference: reference)
        guard library.save(song) else { return }
        open(song.id, translate: translate)
    }

    func open(_ id: UUID, translate: Bool) {
        dismiss()
        Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            onOpen(id, translate)
        }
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
                    Label(duration, decorativeSystemImage: "clock")
                }
                Label("\(match.lineCount) Zeilen", decorativeSystemImage: "text.alignleft")
                if match.hasSyncedLyrics {
                    Label("timed", decorativeSystemImage: "music.mic")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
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

/// The bar under a song about to be saved (iOS `SongSaveBar`): Back on the left, „Save“ and
/// „Save & translate“ on the right; only „Save“ without a tutor on the phone, one „Open“ for a
/// song saved already.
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
                    Button {
                        onBack()
                    } label: {
                        Image(systemName: "chevron.left").spokenAs("Back")
                    }
                    .buttonStyle(.bordered)
                }
                Spacer(minLength: 0)
                if alreadySaved {
                    Button {
                        onSave(false)
                    } label: {
                        Label("Open the song", decorativeSystemImage: "music.note.list")
                    }
                    .buttonStyle(.borderedProminent)
                } else if canTranslate {
                    Button {
                        onSave(false)
                    } label: {
                        Label("Save", decorativeSystemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .disabled(disabled)
                    Button {
                        onSave(true)
                    } label: {
                        Label("Save & translate", decorativeSystemImage: "character.book.closed")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(disabled)
                } else {
                    // Alone, it is the screen's one action.
                    Button {
                        onSave(false)
                    } label: {
                        Label("Save", decorativeSystemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(disabled)
                }
            }
            if alreadySaved {
                Text("This song is in your songs already.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if !canTranslate {
                Text("Download a tutor in Settings ▸ Model & Downloads to translate the lines.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeSystemColor.overlayCard)
    }
}

/// The lyrics of one search result, to check before saving.
struct SongLyricsPreview: View {
    let match: LyricsMatch
    var canTranslate = false
    var alreadySaved = false
    var onSave: (_ translate: Bool) -> Void

    @Environment(\.dismiss) var dismiss

    var body: some View {
        List {
            Section {
                SongMatchRow(match: match)
            }
            .themedListRow()
            Section {
                ForEach(Array(SongText.stanzas(of: match.text).enumerated()), id: \.offset) { item in
                    Text(item.element.joined(separator: "\n"))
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

    @State var title = ""
    @State var artist = ""
    @State var lyrics = ""
    @State var loaded = false
    @FocusState var editing: Bool
    @Environment(\.dismiss) var dismiss

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        List {
            Section {
                TextField("Title", text: $title).focused($editing)
                TextField("Artist", text: $artist).focused($editing)
            }
            .themedListRow()
            Section {
                TextField("Paste the lyrics here…", text: $lyrics, axis: .vertical)
                    .lineLimit(12...40)
                    .focused($editing)
            } header: {
                Text("Songtext").themedSectionHeader()
            } footer: {
                Text("Paste the lyrics from anywhere. A blank line starts a new stanza; labels like [Refrain] are taken out.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .scrollDismissesKeyboard(.interactively)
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

// MARK: - Reader (iOS SongDetailView)

/// A line opened in `SongLineSheet`.
struct SongLineRef: Identifiable {
    let id = UUID()
    let line: String
}

struct SongDetailView: View {
    let songID: UUID
    /// Opened from „Save & translate“: start putting the English under the lines on appear.
    var startTranslating = false
    @State var autoStarted = false
    @State var library = SongLibrary.shared
    @State var tutors = TutorStore.shared
    @State var translator = SongLineTranslator(tutor: TutorStore.shared)
    @State var inspector: WordInspectorModel?
    @State var showEdit = false
    @State var openLine: SongLineRef?
    @AppStorage("songs.showEnglish") var showEnglish = true
    @State var readingTimer = StoryReadingTimer()
    /// Picking lines to explain together: the picked places in the song (`SongFacts.lines(at:)`).
    @State var selectingLines = false
    @State var pickedLines: Set<Int> = []
    @State var openPassage: SongPassageRef?
    @State var showAsk = false

    // Collect mode, the same basket and save sheet as the job ads.
    @State var basket = JobVocabBasket()
    @State var collecting = false
    @State var showSaveSheet = false
    @State var collectNote: String?
    @State var addedCount: Int?
    @State var studying: DeckRecord?

    /// The words of the song against the learner's cards (`SongVocab`), worked out on appear and
    /// after every save.
    @State var report: SongVocabReport?
    @State var showAllUnknown = false
    @State var goetheLevels: [String: GoetheLevel] = [:]
    /// The spoken forms in the lyrics, underlined in the text and listed under it.
    @State var speechWords: Set<String> = []
    @State var speechMatches: [SongSpeechMatch] = []
    @State var savedWords: Set<String> = []
    @Environment(\.scenePhase) var scenePhase

    var song: SongRecord? { library.song(songID) }

    /// The song's translation tutor when it's on this phone, else the phone's tutor. Never starts a
    /// download.
    var tutor: MLXModel? { song.flatMap { SongTutorMenu.tutor(for: $0) } ?? tutors.available }

    var body: some View {
        List {
            if let song {
                headerSection(song).themedListRow()
                // Translating is what most songs are opened for, so it comes first.
                translateSection(song)
                coverageSection
                lyricsSection(song)
                askSection(song)
                passagesSection(song)
                speechSection
                lookupSection(song)
                deckSection(song)
            }
        }
        .themedListScreen()
        .navigationTitle(song?.title ?? "Lied")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    collecting.toggle()
                    if collecting { selectingLines = false }
                } label: {
                    Image(systemName: collecting ? "checklist.checked" : "checklist")
                        .spokenAs(collecting ? "Stop collecting words" : "Collect words")
                }
                Menu {
                    if let song, let url = song.pageURL {
                        Link(destination: url) {
                            Label("Open in \(song.sourceKind.label)", decorativeSystemImage: "arrow.up.right.square")
                        }
                    }
                    Button {
                        startSelecting()
                    } label: {
                        Label("Explain several lines", decorativeSystemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                    Button {
                        showAsk = true
                    } label: {
                        Label("Ask about the song", decorativeSystemImage: "questionmark.bubble")
                    }
                    Button {
                        showEdit = true
                    } label: {
                        Label("Edit the lyrics", decorativeSystemImage: "pencil")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").spokenAs("More")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selectingLines {
                selectTray
            } else if collecting || !basket.isEmpty || collectNote != nil {
                collectTray
            }
        }
        .sheet(isPresented: Binding(
            get: { inspector?.inspectedWord != nil },
            set: { if !$0 { inspector?.dismissInspector() } }
        )) {
            if let inspector {
                WordInspectorSheet(
                    source: inspector,
                    footer: "Saved words go into a flashcard deck for this song. Find it here, under Hören ▸ Lieder, or in Library ▸ Decks."
                )
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            JobVocabSaveSheet(picks: basket.picks, songID: songID) { added, deckTitle, keys in
                basket.remove(keys: keys)
                refresh()
                flashCollectNote(added == 0 ? "Already in \(deckTitle)" : "Added \(added) to \(deckTitle)")
            }
        }
        .sheet(item: $openLine) { ref in
            SongLineSheet(songID: songID, line: ref.line, translator: translator) { phrase in
                basket.add(phrase, example: ref.line)
                collecting = true
            }
        }
        .sheet(isPresented: $showEdit) {
            SongEditSheet(songID: songID) {
                setUp(force: true)
            }
        }
        .sheet(item: $openPassage) { ref in
            SongPassageSheet(songID: songID, lines: ref.lines, translator: translator)
        }
        .sheet(isPresented: $showAsk) {
            SongAskSheet(songID: songID, translator: translator)
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .onAppear {
            setUp()
            readingTimer.start()
            library.addReading(0, to: songID, opened: Date())
            if startTranslating, !autoStarted, let tutor, let song, !song.untranslatedLines.isEmpty {
                autoStarted = true
                Task { await translator.translate(SongRecordHost(id: songID), model: tutor) }
            }
        }
        .onDisappear {
            flushReading()
            inspector?.tearDown()
            translator.cancel()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readingTimer.start() } else { flushReading() }
        }
    }

    // MARK: Sections

    func headerSection(_ song: SongRecord) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label(song.sourceKind.label, decorativeSystemImage: song.sourceKind.systemImage)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.14), in: Capsule())
                    Spacer()
                }
                if !song.artist.isEmpty {
                    Text(song.artist)
                        .font(.title3.weight(.semibold))
                }
                if let album = song.album, !album.isEmpty, album.caseInsensitiveCompare(song.artist) != .orderedSame {
                    Text(album)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Label("\(song.stanzas.joined().count) Zeilen", decorativeSystemImage: "text.alignleft")
                    Label(StoryProgressService.formatClock(song.readingSeconds + readingTimer.seconds), decorativeSystemImage: "timer")
                        .monospacedDigit()
                    if let url = song.pageURL {
                        Link(destination: url) {
                            Label(song.sourceKind.label, decorativeSystemImage: "play.circle")
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        } footer: {
            if song.lyricsProviderRaw == "lrclib" {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lyrics from LRCLIB, a free library its listeners write. If a line is wrong, fix it under ⋯ ▸ Edit the lyrics.")
                    Link(destination: SongSources.lrclibAbout) {
                        Text("lrclib.net").underline()
                    }
                }
            }
        }
    }

    /// How much of the song is already in the learner's cards, and what is missing.
    var coverageSection: some View {
        Section {
            if let report, report.coverage.distinct > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your cards cover \(report.coverage.percent)% of this song")
                        .font(.subheadline.weight(.semibold))
                    CoverageBar(share: report.coverage.share)
                    Text(report.unknown.isEmpty
                         ? "Every word in it is in your decks."
                         : "\(report.unknown.count) of its \(report.coverage.distinct) words aren't in a deck yet. The ones sung most come first.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)

                let shown = showAllUnknown ? report.unknown : Array(report.unknown.prefix(5))
                ForEach(shown, id: \.id) { term in
                    unknownRow(term)
                }
                if report.unknown.count > 5 {
                    Button(showAllUnknown ? "Show fewer" : "Show all \(report.unknown.count) words") {
                        showAllUnknown.toggle()
                    }
                    .font(.subheadline)
                }
                let unpicked = report.unknown.filter { !basket.contains(word(for: $0)) }
                if unpicked.count > 1 {
                    Button {
                        for term in unpicked { pick(term) }
                        collecting = true
                    } label: {
                        Label("Pick all \(unpicked.count)", decorativeSystemImage: "plus.circle.fill")
                    }
                }
            } else if report == nil {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Counting the words…").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("No words to count in these lyrics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            BiSectionHeader("Wie viel verstehst du? · What you know")
        } footer: {
            Text("Counted against every card in your decks and the Wortschatz words you've studied. Words like „und“ and „ich“ and sung sounds like „oh“ are left out; „hab'“ counts as „habe“. Tap a word for its meaning, or the plus to pick it.")
        }
        .themedListRow()
    }

    func unknownRow(_ term: JobVocabTerm) -> some View {
        let word = word(for: term)
        let picked = basket.contains(word)
        return HStack(spacing: 10) {
            Button {
                inspector?.inspect(word)
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(term.display)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        if !term.otherForms.isEmpty {
                            Text(term.otherForms.prefix(3).joined(separator: " · "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 4)
                    if let level = goetheLevel(of: term) {
                        Text(level.rawValue)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.secondary.opacity(0.14), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                    if term.total > 1 {
                        Text("×\(term.total)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            Button {
                if picked { basket.toggle(word, example: nil) } else { pick(term) }
            } label: {
                Image(systemName: picked ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3)
                    .spokenAs(picked ? "Picked" : "Pick for the deck")
            }
            .buttonStyle(.borderless)
        }
    }

    func lyricsSection(_ song: SongRecord) -> some View {
        let notes = song.noteIndex
        let lookedUp = Set(song.lookups.map { $0.german.lowercased() })
        return Section {
            if song.stanzas.isEmpty {
                Text("These lyrics are empty. Add them under ⋯ ▸ Edit the lyrics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            // One List keys every row of every section together (Compose LazyColumn): offsets
            // here and in the lookups would both be 0, so each section's rows carry their own keys.
            ForEach(ListRowKey.keyed(Array(zip(song.stanzaStarts, song.stanzas)), "stanza"), id: \.id) { stanza in
                VStack(alignment: .leading, spacing: showEnglish ? 10 : 4) {
                    ForEach(Array(stanza.value.1.enumerated()), id: \.offset) { item in
                        lineView(item.element, at: stanza.value.0 + item.offset, english: showEnglish ? song.english(for: item.element) : nil,
                                 hasNote: notes[SongText.lineKey(item.element)] != nil, lookedUp: lookedUp)
                    }
                }
                .padding(.vertical, 6)
            }
        } header: {
            HStack {
                Text("Songtext").themedSectionHeader()
                Spacer()
                Button(selectingLines ? "Done" : "Pick lines") {
                    if selectingLines { stopSelecting() } else { startSelecting() }
                }
                .font(.caption)
                .textCase(nil)
                if !song.translationIndex.isEmpty {
                    Button(showEnglish ? "Hide English" : "Show English") { showEnglish.toggle() }
                        .font(.caption)
                        .textCase(nil)
                }
            }
        } footer: {
            Text(selectingLines
                 ? "Tap the lines to explain together, up to \(SongPrompts.passageLimit), then Explain in the bar below."
                 : collecting
                 ? "Collecting: tap the words you don't know. Picked words are marked yellow; add them all from the bar below."
                 : "Double-tap a word to translate it and save it. Underlined words are spoken German („hab'“ = habe); a double-tap gives the written form. Tap the bubble beside a line for its English and the tutor's explanation.")
                .font(.caption2)
        }
        .themedListRow()
    }

    @ViewBuilder
    func lineView(_ line: String, at position: Int, english: String?, hasNote: Bool, lookedUp: Set<String>) -> some View {
        if selectingLines {
            pickLineRow(line, at: position, english: english)
        } else {
            readLineView(line, english: english, hasNote: hasNote, lookedUp: lookedUp)
        }
    }

    /// A line while picking lines: the whole row taps it in or out (iOS `pickLineRow`).
    func pickLineRow(_ line: String, at position: Int, english: String?) -> some View {
        let picked = pickedLines.contains(position)
        return Button {
            togglePick(position)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(picked ? Color.accentColor : Color.secondary)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line).font(.body).foregroundStyle(.primary)
                    if let english {
                        Text(english).font(.subheadline).italic().foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)
            .background(picked ? Color.accentColor.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked ? .isButton.union(.isSelected) : .isButton)
    }

    func readLineView(_ line: String, english: String?, hasNote: Bool, lookedUp: Set<String>) -> some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                if collecting {
                    WrapLayout(spacing: 4) {
                        ForEach(Array(JobVocabAnalyzer.tokens(in: line).enumerated()), id: \.offset) { token in
                            wordChip(token.element.text)
                        }
                    }
                } else {
                    TappableGermanText(text: line, savedWords: savedWords, lookedUpWords: lookedUp,
                                       glossaryWords: speechWords) { word in
                        // iOS's text view hands over „hab'“ as „hab“: the spoken forms are keyed so.
                        inspector?.inspect(Self.bare(word))
                    }
                }
                if let english {
                    Text(english)
                        .font(.subheadline)
                        .italic()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                openLine = SongLineRef(line: line)
            } label: {
                Image(systemName: hasNote ? "text.bubble.fill" : "text.bubble")
                    .font(.footnote)
                    .foregroundStyle(hasNote ? Color.accentColor : Color.secondary)
                    .padding(.top, 3)
                    .spokenAs("This line: English and an explanation")
            }
            .buttonStyle(.borderless)
        }
    }

    /// One word in Collect mode: a tap puts it in the basket or takes it out (iOS `pickWord`).
    func wordChip(_ word: String) -> some View {
        let picked = basket.markedWords.contains(SingleWordTranslator.cleanWord(word).lowercased())
        return Button {
            pickWord(word)
        } label: {
            Text(word)
                .font(.body)
                .foregroundStyle(.primary)
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(picked ? Color.yellow.opacity(0.55) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    func translateSection(_ song: SongRecord) -> some View {
        let missing = song.untranslatedLines.count
        let total = song.distinctLines.count
        if total > 0, missing > 0 || translator.isTranslatingSong {
            Section {
                if translator.isTranslatingSong {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: translator.progress)
                        HStack {
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Stop") { translator.cancel() }
                                .font(.caption)
                        }
                    }
                } else if let tutor {
                    Button {
                        Task { await translator.translate(SongRecordHost(id: songID), model: tutor) }
                    } label: {
                        Label(missing == total ? "Put the English under every line" : "Translate the other \(missing) lines",
                              decorativeSystemImage: "character.book.closed")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    SongTutorMenu(songID: songID, tutor: tutor)
                    if case .failed(let message) = translator.phase {
                        Text(message).font(.caption).foregroundStyle(.orange)
                    } else if case .cancelled = translator.phase {
                        Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("No tutor is downloaded yet, so the lines can't be translated. Download one in Settings ▸ Model & Downloads.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                BiSectionHeader("Zeile für Zeile · Line by line")
            } footer: {
                Text("\(tutor?.displayName ?? "The tutor") translates each line once; a chorus is done the first time it comes. Try to understand a line yourself first, then look.")
            }
            .themedListRow()
        }
    }

    @ViewBuilder
    var speechSection: some View {
        if !speechMatches.isEmpty {
            Section {
                ForEach(ListRowKey.keyed(speechMatches, "speech"), id: \.id) { row in
                    let match = row.value
                    HStack(spacing: 6) {
                        Text(match.span).font(.subheadline.weight(.semibold))
                        Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.secondary).accessibilityHidden(true)
                        Text(match.form.standard).font(.subheadline)
                        if !match.form.english.isEmpty {
                            Text("· \(match.form.english)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if match.count > 1 {
                            Text("×\(match.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                BiSectionHeader("Umgangssprache · Song German")
            } footer: {
                Text("Songs drop letters and run words together the way people speak. Here they are written out; in the lyrics they are underlined, and a double-tap gives the written form.")
            }
            .themedListRow()
        }
    }

    @ViewBuilder
    func lookupSection(_ song: SongRecord) -> some View {
        let entries = song.lookups
        if !entries.isEmpty {
            Section {
                ForEach(ListRowKey.keyed(entries, "lookup"), id: \.id) { item in
                    HStack(spacing: 10) {
                        Text(item.value.german).fontWeight(.medium)
                        Spacer()
                        Text(item.value.english)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        Button {
                            SpeechService.shared.speak(item.value.german)
                        } label: {
                            Image(systemName: "speaker.wave.2").spokenAs("Hear it")
                        }
                        .buttonStyle(.borderless)
                    }
                    .font(.subheadline)
                }
                .onDelete { offsets in
                    library.removeLookups(at: offsets, from: songID)
                    inspector?.knownTranslations = library.song(songID)?.knownTranslations ?? [:]
                }
                let unsaved = entries.filter { !savedWords.contains(CardKind.matchKey($0.german)) }.count
                Button {
                    addedCount = library.saveAllLookups(of: songID)
                    refresh()
                    Task {
                        try? await Task.sleep(nanoseconds: 1_600_000_000)
                        addedCount = nil
                    }
                } label: {
                    Label(addedCount.map { "Added \($0) to the deck" }
                          ?? (unsaved == 0 ? "All in the deck" : "Add all \(unsaved) to the deck"),
                          decorativeSystemImage: addedCount != nil ? "checkmark.circle.fill" : "rectangle.stack.badge.plus")
                }
                .disabled(unsaved == 0 || addedCount != nil)
            } header: {
                Text("Unbekannte Wörter").themedSectionHeader()
            } footer: {
                Text("Words and phrases you looked up in this song. Swipe to remove.")
            }
            .themedListRow()
        }
    }

    func deckSection(_ song: SongRecord) -> some View {
        Section {
            if let deck = library.deck(for: song), !savedWords.isEmpty {
                Button {
                    studying = deck
                } label: {
                    Label("Study \(savedWords.count) cards", decorativeSystemImage: "rectangle.stack.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            } else {
                Text("Words you save from this song become its own flashcard deck, each with the line it was sung in.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Flashcards").themedSectionHeader()
        }
        .themedListRow()
    }

    /// What has been picked, and the one button that makes cards of it (iOS `collectTray`).
    /// „Frag zum Lied“: the way into the questions, with the last one asked (iOS `askSection`).
    @ViewBuilder
    func askSection(_ song: SongRecord) -> some View {
        let asked = song.questions
        if tutor != nil || !asked.isEmpty {
            Section {
                Button {
                    showAsk = true
                } label: {
                    Label(asked.isEmpty ? "Ask the tutor about this song" : "Ask another question", decorativeSystemImage: "questionmark.bubble")
                }
                if let last = asked.first {
                    Button {
                        showAsk = true
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(last.question).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text(last.answer).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                            if asked.count > 1 {
                                Text("\(asked.count - 1) more").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                BiSectionHeader("Frag zum Lied · Ask about the song")
            } footer: {
                if asked.isEmpty {
                    Text("What it's about, who sings to whom, why a line says it that way. The tutor answers from the lyrics.")
                        .font(.caption2)
                }
            }
            .themedListRow()
        }
    }

    /// Lines explained together before, to open again.
    @ViewBuilder
    func passagesSection(_ song: SongRecord) -> some View {
        let passages = song.passageNotes
        if !passages.isEmpty {
            Section {
                ForEach(ListRowKey.keyed(passages, "passage"), id: \.id) { row in
                    Button {
                        openPassage = SongPassageRef(lines: row.value.lines)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(SongPassageRef.title(row.value.lines)).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text(row.value.note).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                BiSectionHeader("Erklärungen · Lines explained")
            }
            .themedListRow()
        }
    }

    var selectTray: some View {
        let count = pickedLines.count
        let tooMany = count > SongPrompts.passageLimit
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                Button("Cancel") { stopSelecting() }
                    .font(.subheadline)
                Spacer()
                Text(count == 0 ? "Tap the lines" : "\(count) \(count == 1 ? "line" : "lines")")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(count == 0 ? Color.secondary : Color.primary)
                Button {
                    if let song { openPassage = SongPassageRef(lines: song.lines(at: pickedLines)) }
                } label: {
                    Label("Explain", decorativeSystemImage: "text.bubble")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .disabled(count == 0 || tooMany)
            }
            if tooMany {
                Text("Up to \(SongPrompts.passageLimit) lines at a time.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeSystemColor.overlayCard)
    }

    func startSelecting() {
        collecting = false
        selectingLines = true
    }

    func stopSelecting() {
        selectingLines = false
        pickedLines = []
    }

    func togglePick(_ position: Int) {
        if pickedLines.contains(position) { pickedLines.remove(position) } else { pickedLines.insert(position) }
    }

    var collectTray: some View {
        HStack(spacing: 12) {
            if let collectNote {
                Label(collectNote, decorativeSystemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Spacer()
            } else if basket.isEmpty {
                Image(systemName: "hand.tap")
                    .accessibilityHidden(true)
                    .foregroundStyle(.secondary)
                Text("Tap the words you don't know.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { collecting = false }
                    .font(.subheadline)
            } else {
                Menu {
                    ForEach(basket.picks, id: \.id) { pick in
                        Button("– \(pick.german)") { basket.remove(pick.id) }
                    }
                    Button("Clear all", role: .destructive) { basket.clear() }
                } label: {
                    Label("\(basket.count) picked", decorativeSystemImage: "highlighter")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Button {
                    showSaveSheet = true
                } label: {
                    Label("Add to deck", decorativeSystemImage: "rectangle.stack.badge.plus")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeSystemColor.overlayCard)
    }

    // MARK: State

    /// A word without the apostrophes at its edges, as iOS's text view hands a word over.
    static func bare(_ word: String) -> String {
        let trimmed = word.trimmingCharacters(in: CharacterSet(charactersIn: "'’‘´"))
        return trimmed.isEmpty ? word : trimmed
    }

    func setUp(force: Bool = false) {
        library.reload()
        guard let song else { return }
        if force || speechMatches.isEmpty && speechWords.isEmpty {
            let highlight = SongSpeech.highlight(in: song.lyrics)
            var words = Set(highlight.words.keys)
            // Forms with an apostrophe at the edge („hab'“) reach the text as the bare word.
            for phrase in highlight.phrases {
                let straight = SongSpeech.straighten(phrase).lowercased()
                words.insert(phrase.lowercased())
                words.insert(straight)
                words.insert(straight.trimmingCharacters(in: CharacterSet(charactersIn: "'")))
            }
            speechWords = words
            speechMatches = SongSpeech.matches(in: song.lyrics)
        }
        if inspector == nil {
            inspector = SongWordInspector.make(songID: songID) { refresh() }
        }
        inspector?.knownTranslations = song.knownTranslations
        if goetheLevels.isEmpty {
            var levels: [String: GoetheLevel] = [:]
            for word in GoetheVocabService.orderedWords {
                levels[word.word.lowercased()] = levels[word.word.lowercased()] ?? word.lowestLevel
            }
            goetheLevels = levels
        }
        refresh()
    }

    /// The deck's words and the coverage, after a save (iOS `refreshReport`).
    func refresh() {
        library.reload()
        guard let song else { return }
        savedWords = library.savedWords(for: song)
        let known = library.knownWords()
        let levels = goetheLevels
        let names = SongVocab.names(title: song.title, artist: song.artist) { levels[$0.lowercased()] != nil }
        let (id, title, lyrics) = (song.id, song.title, song.lyrics)
        Task {
            report = await Task.detached(priority: .utility) {
                SongVocab.report(id: id, title: title, lyrics: lyrics, known: known, ignoring: names)
            }.value
        }
    }

    func goetheLevel(of term: JobVocabTerm) -> GoetheLevel? {
        term.forms.keys.compactMap { goetheLevels[$0.lowercased()] }.min { JobVocabAnalysisView.rank($0) < JobVocabAnalysisView.rank($1) }
    }

    /// The spelling a term is picked as: as the song sings it most, so the save sheet looks it up
    /// and the tutor gives the dictionary form.
    func word(for term: JobVocabTerm) -> String {
        term.forms.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key ?? term.display
    }

    func pick(_ term: JobVocabTerm) {
        basket.add(word(for: term), example: line(containing: term))
    }

    /// The first line the word is sung in, from the lyrics as written.
    func line(containing term: JobVocabTerm) -> String? {
        guard let lyrics = song?.lyrics else { return nil }
        for form in term.forms.keys.sorted() {
            if let line = JobVocabAnalyzer.sentence(containing: form, in: lyrics) { return line }
        }
        return nil
    }

    func pickWord(_ raw: String) {
        let cleaned = SingleWordTranslator.cleanWord(raw)
        guard !cleaned.isEmpty, let song else { return }
        basket.toggle(cleaned, example: JobVocabAnalyzer.sentence(containing: cleaned, in: song.lyrics))
    }

    func flashCollectNote(_ note: String) {
        collectNote = note
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            collectNote = nil
        }
    }

    func flushReading() {
        let seconds = readingTimer.take()
        guard seconds > 0 else { return }
        library.addReading(seconds, to: songID)
    }
}

/// „with: Gemma 4 E2B German Tutor ▾“ (iOS `SongTutorChoiceRow`): which tutor translates this
/// song, from the tutors on this phone. Kept in `translationModelRaw`, so it syncs. Android's
/// runtime holds one tutor at a time, so translating with it also makes it the phone's tutor
/// (Settings ▸ Model), as every tutor feature's load does.
struct SongTutorMenu: View {
    let songID: UUID
    let tutor: MLXModel
    @State var tutors = TutorStore.shared

    var onPhone: [MLXModel] { MLXModel.ggufTutors.filter { tutors.isOnDevice($0) } }

    var body: some View {
        Menu {
            ForEach(onPhone, id: \.rawValue) { model in
                Button(model == tutor ? "✓ \(model.displayName)" : model.displayName) { choose(model) }
            }
        } label: {
            HStack(spacing: 6) {
                Text("with:").foregroundStyle(.secondary)
                Text(tutor.displayName).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
        }
    }

    func choose(_ model: MLXModel) {
        let library = SongLibrary.shared
        guard var song = library.song(songID), song.translationModelRaw != model.rawValue else { return }
        song.translationModelRaw = model.rawValue
        song.updatedAt = Date()
        library.save(song)
    }

    /// The song's chosen translation tutor, when its file is on this phone.
    @MainActor
    static func tutor(for song: SongRecord) -> MLXModel? {
        guard let model = song.translationModel, model.gguf != nil, TutorStore.shared.isOnDevice(model) else { return nil }
        return model
    }
}

// MARK: - Line sheet (iOS SongLineSheet)

struct SongLineSheet: View {
    let songID: UUID
    let line: String
    let translator: SongLineTranslator
    /// Pick the line (or a part of it) for the deck.
    var onPick: (String) -> Void

    @Environment(\.dismiss) var dismiss
    @State var library = SongLibrary.shared
    @State var tutors = TutorStore.shared
    @State var revealed = false

    var song: SongRecord? { library.song(songID) }
    var key: String { SongText.lineKey(line) }
    var english: String? { song?.english(for: line) }
    var note: String? { song?.noteIndex[key] }
    var forms: [SongSpeechMatch] { SongSpeech.matches(in: line) }
    var busyHere: Bool { translator.isRunning }
    var tutor: MLXModel? { song.flatMap { SongTutorMenu.tutor(for: $0) } ?? tutors.available }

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
                            Image(systemName: "speaker.wave.2").spokenAs("Hear the line")
                        }
                        .buttonStyle(.borderless)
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
                            if let tutor {
                                Button {
                                    Task { await translator.retranslate(line, in: SongRecordHost(id: songID), model: tutor) }
                                } label: {
                                    Label("Translate again", decorativeSystemImage: "arrow.clockwise")
                                        .font(.subheadline)
                                }
                                .disabled(busyHere)
                                SongTutorMenu(songID: songID, tutor: tutor)
                                    .disabled(busyHere)
                            }
                        } else {
                            Button {
                                revealed = true
                            } label: {
                                Label("Show the English", decorativeSystemImage: "eye")
                            }
                        }
                    } else if busyHere {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                        }
                    } else if let tutor {
                        Button {
                            Task {
                                await translator.translate(SongRecordHost(id: songID), model: tutor, only: [line])
                                revealed = true
                            }
                        } label: {
                            Label("Translate this line", decorativeSystemImage: "character.book.closed")
                        }
                    } else {
                        Text("No tutor is downloaded yet. Download one in Settings ▸ Model & Downloads.")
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
                        BiSectionHeader("Umgangssprache · Song German")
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
                    } else if let tutor {
                        Button {
                            Task { await translator.explain(line, in: SongRecordHost(id: songID), model: tutor) }
                        } label: {
                            Label("Explain this line", decorativeSystemImage: "text.bubble")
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
                    BiSectionHeader("Erklärung · What's going on")
                } footer: {
                    if note != nil {
                        Text("Written by \(tutor?.displayName ?? "the tutor"). Tutors can be wrong about songs: if it sounds odd, ask your teacher.")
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
                        Label("Pick the whole line as a phrase card", decorativeSystemImage: "text.badge.plus")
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { revealed = false }
        }
    }
}

// MARK: - Edit sheet (iOS SongEditSheet)

/// Fix what the lyrics library got wrong, or paste the lyrics anew.
struct SongEditSheet: View {
    let songID: UUID
    var onSaved: () -> Void

    @Environment(\.dismiss) var dismiss
    @State var library = SongLibrary.shared
    @State var title = ""
    @State var artist = ""
    @State var lyrics = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Title", text: $title)
                    TextField("Artist", text: $artist)
                }
                .themedListRow()
                Section {
                    TextField("Songtext", text: $lyrics, axis: .vertical)
                        .lineLimit(12...200)
                } header: {
                    Text("Songtext").themedSectionHeader()
                } footer: {
                    Text("A blank line starts a new stanza. Lines you change lose their English; the tutor translates them again on request.")
                }
                .themedListRow()
            }
            .themedListScreen()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit the song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty
                                  || lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                // A Skip sheet keeps its state between presentations: load the song each time.
                guard let song = library.song(songID) else { return }
                title = song.title
                artist = song.artist
                lyrics = song.lyrics
            }
        }
    }

    func save() {
        guard var song = library.song(songID) else { return }
        song.edit(title: title, artist: artist, lyrics: lyrics)
        library.save(song)
        onSaved()
        dismiss()
    }
}

// MARK: - Lines explained together, questions (iOS SongTutorSheets.swift)

/// Lines opened together in `SongPassageSheet`.
struct SongPassageRef: Identifiable {
    let id = UUID()
    let lines: [String]

    /// „first line … last line“, for the list of explanations.
    static func title(_ lines: [String]) -> String {
        guard let first = lines.first else { return "" }
        guard lines.count > 1, let last = lines.last else { return first }
        return "\(first) … \(last)"
    }
}

/// A few lines explained together. Explains them on appear when they haven't been before.
struct SongPassageSheet: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    let songID: UUID
    let lines: [String]
    let translator: SongLineTranslator

    @Environment(\.dismiss) var dismiss
    @State var library = SongLibrary.shared
    @State var tutors = TutorStore.shared

    var song: SongRecord? { library.song(songID) }
    var tutor: MLXModel? { song.flatMap { SongTutorMenu.tutor(for: $0) } ?? tutors.available }
    var note: String? { song?.passageNote(for: lines) }
    var working: Bool { translator.explainingPassage != nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ListRowKey.keyed(lines, "line"), id: \.id) { row in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.value).font(.body.weight(.medium))
                            if let english = song?.english(for: row.value) {
                                Text(english).font(.subheadline).italic().foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text(verbatim: "\(lines.count) " + BilingualLabel.text(de: "Zeilen", en: "Lines", mode: labelMode)).themedSectionHeader()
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
                        if tutor != nil {
                            Button {
                                explain()
                            } label: {
                                Label("Explain again", decorativeSystemImage: "arrow.clockwise").font(.subheadline)
                            }
                        }
                    } else if tutor != nil {
                        Button {
                            explain()
                        } label: {
                            Label("Explain these lines", decorativeSystemImage: "text.bubble")
                        }
                    } else {
                        Text("The tutor explains lines once one is downloaded. Download one in Settings ▸ Model & Downloads.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if case .failed(let message) = translator.phase, !working {
                        Text(message).font(.caption).foregroundStyle(.orange)
                    }
                } header: {
                    BiSectionHeader("Erklärung · What's going on")
                } footer: {
                    Text(note == nil
                         ? "What the lines say together, the spoken forms in them, and one thing worth noticing."
                         : "Written by \(tutor?.displayName ?? "the tutor") and kept with the song. Tutors can be wrong about songs: if it sounds odd, ask your teacher.")
                        .font(.caption2)
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Erklärung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear {
            if note == nil, tutor != nil, !translator.isRunning { explain() }
        }
    }

    func explain() {
        guard let tutor else { return }
        let (translator, lines, id) = (translator, lines, songID)
        Task { await translator.explain(lines: lines, in: SongRecordHost(id: id), model: tutor) }
    }
}

/// „Frag zum Lied“: the learner's questions about the song, answered from its lyrics.
struct SongAskSheet: View {
    let songID: UUID
    let translator: SongLineTranslator

    @Environment(\.dismiss) var dismiss
    @State var library = SongLibrary.shared
    @State var tutors = TutorStore.shared
    @State var draft = ""
    @FocusState var typing: Bool

    var song: SongRecord? { library.song(songID) }
    var tutor: MLXModel? { song.flatMap { SongTutorMenu.tutor(for: $0) } ?? tutors.available }
    var asking: String? { translator.askingQuestion }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if tutor != nil {
                        TextField("Ask in English or German", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .focused($typing)
                            .submitLabel(.send)
                            .onSubmit { send() }
                            .disabled(asking != nil)
                        Button {
                            send()
                        } label: {
                            Label("Ask", decorativeSystemImage: "paperplane")
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || asking != nil)
                    } else {
                        Text("No tutor is downloaded yet. Download one in Settings ▸ Model & Downloads to ask about songs.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    BiSectionHeader("Deine Frage · Your question")
                } footer: {
                    Text("The tutor reads the lyrics and answers from them. It knows nothing about the band beyond what it was trained on, so it may be wrong about facts.")
                        .font(.caption2)
                }
                .themedListRow()

                if tutor != nil, asking == nil, draft.isEmpty {
                    Section {
                        ForEach(ListRowKey.keyed(SongPrompts.suggestedQuestions, "suggested"), id: \.id) { row in
                            Button {
                                draft = row.value
                                send()
                            } label: {
                                Label(row.value, decorativeSystemImage: "text.bubble")
                                    .font(.subheadline)
                            }
                        }
                    } header: {
                        BiSectionHeader("Zum Beispiel · For example")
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

                let answered = (song?.questions ?? []).filter { $0.question != asking }
                if !answered.isEmpty {
                    Section {
                        ForEach(ListRowKey.keyed(answered, "asked"), id: \.id) { row in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(row.value.question).font(.subheadline.weight(.semibold))
                                Text(row.value.answer).font(.body).textSelection(.enabled)
                            }
                            .padding(.vertical, 2)
                        }
                    } header: {
                        BiSectionHeader("Gefragt · Asked before")
                    } footer: {
                        Text("Kept with the song. Ask the same question again for a new answer.")
                            .font(.caption2)
                    }
                    .themedListRow()
                }
            }
            .themedListScreen()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Frag zum Lied")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if typing {
                        Button("Hide keyboard") { typing = false }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    func send() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, asking == nil, let tutor else { return }
        typing = false
        draft = ""
        let (translator, id) = (translator, songID)
        Task { await translator.ask(question, in: SongRecordHost(id: id), model: tutor) }
    }
}
