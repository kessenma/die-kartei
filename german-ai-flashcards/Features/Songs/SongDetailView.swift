//
//  SongDetailView.swift
//  german-ai-flashcards
//
//  One song, read along with (docs/SONGS.md). The lyrics stanza by stanza with the reading
//  toolkit the job ads and stories use: double-tap a word to translate it, select a phrase, saved
//  words washed in colour, looked-up words underlined, spoken forms („hab'“, „gibt's“) dotted and
//  answered without the tutor. The tutor can put each line's English under it and explain one
//  line. Above the lyrics: how much of the song the learner's cards already cover, and the words
//  that are missing, the most sung first, to pick and turn into cards in one sheet. Lines can be
//  picked and explained together, and the tutor asked about the song (SongTutorSheets.swift).
//

import SwiftUI
import SwiftData

struct SongDetailView: View {
    @Bindable var song: Song
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    /// Opened from „Save & translate“: start putting the English under the lines on appear.
    var startTranslating = false
    #if DEBUG
    /// `-songs.debugOpen collect`: open in Collect mode with these words picked.
    var debugPicks: [String] = []
    /// `-songs.debugOpen line`: open the line sheet for this line.
    var debugLine: String? = nil
    /// `-songs.debugOpen select|passage`: open with these lines picked (and their sheet up).
    var debugLines: [String] = []
    var debugOpenPassage = false
    /// `-songs.debugOpen ask`: open the question sheet.
    var debugAsk = false
    #endif

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appTheme) private var appTheme
    @Environment(ActivityRouter.self) private var router

    @State private var inspector: WordInspectorModel?
    @State private var translator: SongTranslationService?
    @State private var phraseDraft: PhraseDraft?
    @State private var showHelp = false
    @State private var showEdit = false
    @State private var choosingTutor = false
    @State private var openLine: SongLineRef?
    @State private var autoStarted = false
    /// Picking lines to explain together: the picked places in the song (`SongFacts.lines(at:)`).
    @State private var selectingLines = false
    @State private var pickedLines: Set<Int> = []
    @State private var openPassage: SongPassageRef?
    @State private var showAsk = false
    @AppStorage("songs.showEnglish") private var showEnglish = true

    @State private var readingTimer = StoryReadingTimer()

    // Collect mode, the same basket and save sheet as the job ads.
    @State private var basket = JobVocabBasket()
    @State private var collecting = false
    @State private var spanChoice: JobVocabSpanChoice?
    @State private var showSaveSheet = false
    @State private var collectNote: String?
    @State private var addedCount: Int?

    /// The words of the song against the learner's cards (`SongVocab`), worked out on appear and
    /// after every save.
    @State private var report: SongVocabReport?
    @State private var showAllUnknown = false
    @State private var goetheLevels: [String: GoetheLevel] = [:]
    /// The spoken forms in the lyrics, dotted in the text and listed under it.
    @State private var speech: GlossaryHighlight = .none
    @State private var speechMatches: [SongSpeechMatch] = []

    /// The tutor for lookups and translations: the one chosen for this song, else the learner's
    /// story tutor, else whatever is on disk, else Apple Intelligence (`SongTutorRule`). Never
    /// starts a download.
    private var tutor: MLXModel {
        SongTutorRule.model(chosen: song.translationModel ?? song.model, fallback: modelManager.selectedStoryModel)
    }

    private var theme: ModelTheme { tutor.theme }
    private var accent: Color { appTheme.accent(model: theme) }

    var body: some View {
        List {
            headerSection.themedListRow()
            // Translating is what most songs are opened for, so it comes first.
            translateSection
            coverageSection
            lyricsSection
            askSection
            passagesSection
            speechSection
            lookupSection
            deckSection
        }
        // Where the learner is in the song: a room's Weiter opens it there again.
        .resumableScroll(key: MeinsItemRef(kind: .lieder, id: song.id.uuidString).key)
        .navRestoreStep(.item(MeinsItemRef(kind: .lieder, id: song.id.uuidString)))
        .preloadsTutor(tutor, service: mlxService)
        .themedListScreen()
        .tint(accent)
        .safeAreaInset(edge: .bottom) {
            if selectingLines {
                selectTray
            } else if collecting || !basket.isEmpty || collectNote != nil {
                collectTray
            }
        }
        .navigationTitle(song.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    withAnimation(.snappy) {
                        collecting.toggle()
                        if collecting { selectingLines = false }
                    }
                } label: {
                    Image(systemName: collecting ? "checklist.checked" : "checklist")
                }
                .accessibilityLabel(collecting ? "Stop collecting words" : "Collect words")
                Menu {
                    if let url = song.pageURL {
                        Link(destination: url) {
                            Label("Open in \(song.sourceKind.label)", systemImage: "arrow.up.right.square")
                        }
                    }
                    Button {
                        startSelecting()
                    } label: {
                        Label("Explain several lines", systemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                    Button {
                        showAsk = true
                    } label: {
                        Label("Ask about the song", systemImage: "questionmark.bubble")
                    }
                    Divider()
                    Button {
                        showEdit = true
                    } label: {
                        Label("Edit the lyrics", systemImage: "pencil")
                    }
                    Button {
                        showHelp = true
                    } label: {
                        Label("How to read along", systemImage: "info.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showHelp) {
            GestureHelpSheet(intro: "Two quick gestures help you learn while you read a song.", accent: theme.accent)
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
        .sheet(item: $phraseDraft) { draft in
            AddEditPhraseSheet(
                modelManager: modelManager,
                mlxService: mlxService,
                anchorScenario: nil,
                phrase: nil,
                initialGerman: draft.german,
                deckTarget: PhraseDeckTarget(label: "this song's deck") { german, english in
                    SongDeckStore.saveWord(german: german, english: english, song: song, context: modelContext)
                }
            )
        }
        .sheet(isPresented: $showSaveSheet) {
            JobVocabSaveSheet(
                picks: basket.picks,
                ownDeck: ownDeck,
                modelManager: modelManager,
                mlxService: mlxService
            ) { added, deckTitle, keys in
                basket.remove(keys: keys)
                refreshReport()
                flashCollectNote(added == 0 ? "Already in \(deckTitle)" : "Added \(added) to \(deckTitle)")
            }
        }
        .sheet(item: $openLine) { ref in
            SongLineSheet(
                song: song,
                line: ref.line,
                modelManager: modelManager,
                mlxService: mlxService,
                translator: translatorService,
                onPick: { phrase in
                    basket.add(phrase, example: ref.line)
                    collecting = true
                }
            )
            .tint(accent)
        }
        .sheet(item: $openPassage) { ref in
            SongPassageSheet(song: song, lines: ref.lines, tutor: tutor, translator: translatorService)
                .tint(accent)
        }
        .sheet(isPresented: $showAsk) {
            SongAskSheet(song: song, tutor: tutor, translator: translatorService)
                .tint(accent)
        }
        .sheet(isPresented: $choosingTutor) {
            ModelPickerSheet(selection: SongTutorChoiceRow.binding(song: song, current: tutor, context: modelContext),
                             modelManager: modelManager, mlxService: mlxService, only: SongTutorRule.offers)
        }
        .sheet(isPresented: $showEdit) {
            SongEditSheet(song: song) {
                setUp(force: true)
            }
        }
        .jobVocabSpanDialog($spanChoice, basket: basket)
        .onAppear {
            SyncInUse.begin(song.id)
            setUp()
            #if DEBUG
            if !debugPicks.isEmpty, basket.isEmpty {
                collecting = true
                for word in debugPicks { basket.add(word, example: JobVocabAnalyzer.sentence(containing: word, in: song.lyrics)) }
            }
            if let debugLine, openLine == nil {
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    openLine = SongLineRef(line: debugLine)
                }
            }
            if !debugLines.isEmpty, pickedLines.isEmpty {
                selectingLines = true
                let all = song.stanzas.joined().map { SongText.lineKey($0) }
                pickedLines = Set(debugLines.compactMap { line in all.lastIndex(of: SongText.lineKey(line)) })
                if debugOpenPassage {
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        openPassage = SongPassageRef(lines: debugLines)
                    }
                }
            }
            if debugAsk, !showAsk {
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    showAsk = true
                }
            }
            #endif
            readingTimer.start()
            song.lastOpenedAt = .now
            if startTranslating, !autoStarted, tutor.isDownloaded, !song.untranslatedLines.isEmpty {
                autoStarted = true
                translateAll()
            }
        }
        .onDisappear {
            SyncInUse.end(song.id)
            flushReading()
            inspector?.tearDown()
            translator?.cancel()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readingTimer.start() } else { flushReading() }
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label(song.sourceKind.label, systemImage: song.sourceKind.systemImage)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(.tertiarySystemFill), in: appTheme.pillShape)
                    Spacer()
                    tutor.logoImage
                        .resizable()
                        .scaledToFit()
                        .frame(height: 18)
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
                    Label("\(song.stanzas.joined().count) Zeilen", systemImage: "text.alignleft")
                    Label(StoryProgressService.formatClock(song.readingSeconds + readingTimer.seconds), systemImage: "timer")
                        .monospacedDigit()
                        .accessibilityLabel("Time spent with this song")
                    if let url = song.pageURL {
                        Link(destination: url) {
                            Label(song.sourceKind.label, systemImage: "play.circle")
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
                    Link("lrclib.net", destination: SongSources.lrclibAbout)
                }
            }
        }
    }

    /// Feature 2: how much of the song is already in the learner's cards, and what is missing.
    @ViewBuilder
    private var coverageSection: some View {
        Section {
            if let report, report.coverage.distinct > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your cards cover \(report.coverage.percent)% of this song")
                        .font(.subheadline.weight(.semibold))
                    ProgressView(value: report.coverage.share)
                        .tint(accent)
                    Text(report.unknown.isEmpty
                         ? "Every word in it is in your decks."
                         : "\(report.unknown.count) of its \(report.coverage.distinct) words aren't in a deck yet. The ones sung most come first.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)

                let shown = showAllUnknown ? report.unknown : Array(report.unknown.prefix(5))
                ForEach(shown) { term in
                    unknownRow(term)
                }
                if report.unknown.count > 5 {
                    Button(showAllUnknown ? "Show fewer" : "Show all \(report.unknown.count) words") {
                        withAnimation(.snappy) { showAllUnknown.toggle() }
                    }
                    .font(.subheadline)
                }
                let unpicked = report.unknown.filter { !basket.contains(word(for: $0)) }
                if unpicked.count > 1 {
                    Button {
                        for term in unpicked { pick(term) }
                        collecting = true
                    } label: {
                        Label("Pick all \(unpicked.count)", systemImage: "plus.circle.fill")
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
            BiText("Wie viel verstehst du? · What you know").themedSectionHeader()
        } footer: {
            Text("Counted against every card in your decks and the Wortschatz words you've studied. Words like „und“ and „ich“ and sung sounds like „oh“ are left out; „hab'“ counts as „habe“. Tap a word for its meaning, or the plus to pick it.")
        }
        .themedListRow()
    }

    private func unknownRow(_ term: JobVocabTerm) -> some View {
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
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                    if term.total > 1 {
                        Text("×\(term.total)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                if picked { basket.toggle(word, example: nil) } else { pick(term) }
            } label: {
                Image(systemName: picked ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(picked ? "Picked" : "Pick for the deck")
        }
    }

    @ViewBuilder
    private var lyricsSection: some View {
        let index = song.translationIndex
        let notes = song.noteIndex
        let stanzas = song.stanzas
        let starts = song.stanzaStarts
        Section {
            if stanzas.isEmpty {
                Text("These lyrics are empty. Add them under ⋯ ▸ Edit the lyrics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(stanzas.enumerated()), id: \.offset) { stanzaIndex, stanza in
                VStack(alignment: .leading, spacing: showEnglish ? 10 : 2) {
                    ForEach(Array(stanza.enumerated()), id: \.offset) { lineIndex, line in
                        lineView(line, at: starts[stanzaIndex] + lineIndex, english: showEnglish ? song.english(for: line) : nil,
                                 hasNote: notes[SongText.lineKey(line)] != nil)
                    }
                }
                .padding(.vertical, 6)
            }
        } header: {
            HStack {
                Text("Songtext").themedSectionHeader()
                Spacer()
                Button {
                    if selectingLines { stopSelecting() } else { startSelecting() }
                } label: {
                    Text(selectingLines ? "Done" : "Pick lines").font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .textCase(nil)
                .accessibilityHint("Pick a few lines for the tutor to explain together.")
                if !index.isEmpty {
                    Toggle(isOn: $showEnglish) {
                        Text("English").font(.caption)
                    }
                    .toggleStyle(.button)
                    .controlSize(.mini)
                    .textCase(nil)
                }
            }
        } footer: {
            Text(selectingLines
                 ? "Tap the lines to explain together, up to \(SongPrompts.passageLimit), then Explain in the bar below."
                 : collecting
                 ? "Collecting: tap the words you don't know, or select a phrase and choose Add to deck. Add them all from the bar below."
                 : "Double-tap a word to translate it; select a phrase to translate it, save it or add it to the deck. Dotted words are spoken German („hab'“ = habe). Tap the bubble beside a line for its English and the tutor's explanation.")
        }
        .themedListRow()
    }

    @ViewBuilder
    private func lineView(_ line: String, at position: Int, english: String?, hasNote: Bool) -> some View {
        if selectingLines {
            pickLineRow(line, at: position, english: english)
        } else {
            readLineView(line, english: english, hasNote: hasNote)
        }
    }

    /// A line while picking lines: the whole row taps it in or out.
    private func pickLineRow(_ line: String, at position: Int, english: String?) -> some View {
        let picked = pickedLines.contains(position)
        return Button {
            togglePick(position)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(picked ? accent : .secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line).font(.body).foregroundStyle(.primary)
                    if let english {
                        Text(english).font(.subheadline).italic().foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)
            .background(picked ? accent.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func readLineView(_ line: String, english: String?, hasNote: Bool) -> some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                SelectableGermanText(
                    text: line,
                    textStyle: .body,
                    tapsToInspect: collecting ? 1 : 2,
                    savedWords: savedWords,
                    glossary: speech,
                    lookedUpWords: lookedUpWords,
                    onTapWord: { word in collecting ? pickWord(word) : inspector?.inspect(word) },
                    onTranslateSelection: { inspector?.inspect($0) },
                    onSavePhrase: { phraseDraft = PhraseDraft(german: $0) },
                    markedWords: basket.markedWords,
                    markedPhrases: basket.markedPhrases,
                    onCollectSelection: { collectSelection($0) },
                    onPencilMark: { pencilMark($0) }
                )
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
                    .foregroundStyle(hasNote ? accent : .secondary)
                    .padding(.top, 3)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("This line: English and an explanation")
        }
    }

    @ViewBuilder
    private var translateSection: some View {
        let missing = song.untranslatedLines.count
        let total = song.distinctLines.count
        if total > 0, missing > 0 || translatorService.isTranslatingSong {
            Section {
                if translatorService.isTranslatingSong {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: translatorService.progress)
                        HStack {
                            Text(translatorService.statusText).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Stop") { translatorService.cancel() }
                                .font(.caption)
                        }
                    }
                } else if tutor.isDownloaded {
                    Button {
                        translateAll()
                    } label: {
                        Label(missing == total ? "Put the English under every line" : "Translate the other \(missing) lines",
                              systemImage: "character.book.closed")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .foregroundStyle(.white)
                    }
                    .listRowBackground(theme.linear)
                    SongTutorChoiceRow(tutor: tutor) { choosingTutor = true }
                    if case .failed(let message) = translatorService.phase {
                        Text(message).font(.caption).foregroundStyle(.orange)
                    } else if case .cancelled = translatorService.phase {
                        Text(translatorService.statusText).font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("No tutor is downloaded yet, so the lines can't be translated. Download one in Settings ▸ Models.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                BiText("Zeile für Zeile · Line by line").themedSectionHeader()
            } footer: {
                Text("\(tutor.rawValue) translates each line once; a chorus is done the first time it comes. Try to understand a line yourself first, then look.")
            }
            .themedListRow()
        }
    }

    /// „Frag zum Lied“: the way into the questions, with the last one asked.
    @ViewBuilder
    private var askSection: some View {
        let asked = song.questions
        if tutor.isDownloaded || !asked.isEmpty {
            Section {
                Button {
                    showAsk = true
                } label: {
                    Label(asked.isEmpty ? "Ask the tutor about this song" : "Ask another question", systemImage: "questionmark.bubble")
                }
                if let last = asked.first {
                    Button {
                        showAsk = true
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(last.question).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text(last.answer).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                            if asked.count > 1 {
                                Text("\(asked.count - 1) more").font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                BiText("Frag zum Lied · Ask about the song").themedSectionHeader()
            } footer: {
                if asked.isEmpty {
                    Text("What it's about, who sings to whom, why a line says it that way. The tutor answers from the lyrics.")
                }
            }
            .themedListRow()
        }
    }

    /// Lines explained together before, to open again.
    @ViewBuilder
    private var passagesSection: some View {
        let passages = song.passageNotes
        if !passages.isEmpty {
            Section {
                ForEach(passages) { passage in
                    Button {
                        openPassage = SongPassageRef(lines: passage.lines)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(SongPassageRef.title(passage.lines)).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text(passage.note).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                BiText("Erklärungen · Lines explained").themedSectionHeader()
            }
            .themedListRow()
        }
    }

    private var selectTray: some View {
        let count = pickedLines.count
        let tooMany = count > SongPrompts.passageLimit
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                Button("Cancel") { stopSelecting() }
                    .font(.subheadline)
                Spacer()
                Text(count == 0 ? "Tap the lines" : "\(count) \(count == 1 ? "line" : "lines")")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(count == 0 ? .secondary : .primary)
                Button {
                    openPassage = SongPassageRef(lines: song.lines(at: pickedLines))
                } label: {
                    Label("Explain", systemImage: "text.bubble")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(accent)
                .disabled(count == 0 || tooMany)
            }
            if tooMany {
                Text("Up to \(SongPrompts.passageLimit) lines at a time.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    @ViewBuilder
    private var speechSection: some View {
        if !speechMatches.isEmpty {
            Section {
                ForEach(speechMatches, id: \.form.spoken) { match in
                    HStack(spacing: 6) {
                        Text(match.span).font(.subheadline.weight(.semibold))
                        Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.secondary)
                        Text(match.form.standard).font(.subheadline)
                        if !match.form.english.isEmpty {
                            Text("· \(match.form.english)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if match.count > 1 {
                            Text("×\(match.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(match.form.explanation)
                }
            } header: {
                BiText("Umgangssprache · Song German").themedSectionHeader()
            } footer: {
                Text("Songs drop letters and run words together the way people speak. Here they are written out; in the lyrics they are dotted, and a double-tap gives the written form.")
            }
            .themedListRow()
        }
    }

    @ViewBuilder
    private var lookupSection: some View {
        let entries = song.lookups
        if !entries.isEmpty {
            Section {
                ForEach(entries) { entry in
                    HStack(spacing: 10) {
                        Text(entry.german).fontWeight(.medium)
                        Spacer()
                        Text(entry.english)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        Button {
                            SpeechService.shared.speak(entry.german)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                        }
                        .buttonStyle(.borderless)
                    }
                    .font(.subheadline)
                }
                .onDelete(perform: removeLookups)

                let saved = savedWords
                let unsaved = entries.filter { !saved.contains(CardKind.matchKey($0.german)) }.count
                Button {
                    addAllToDeck()
                } label: {
                    Label(
                        addedCount.map { "Added \($0) to the deck" }
                            ?? (unsaved == 0 ? "All in the deck" : "Add all \(unsaved) to the deck"),
                        systemImage: addedCount != nil ? "checkmark.circle.fill" : "rectangle.stack.badge.plus"
                    )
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

    @ViewBuilder
    private var deckSection: some View {
        let deck = SongDeckStore.deck(for: song, context: modelContext)
        Section {
            if let deck, !deck.cards.isEmpty {
                Button {
                    router.launch(.cardDeck(DeckStore(modelContext: modelContext).session(for: deck, style: modelManager.flashcardStyle)))
                } label: {
                    Label("Study \(deck.cards.count) cards", systemImage: "rectangle.stack.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(.white)
                }
                .listRowBackground(theme.linear)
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

    private var collectTray: some View {
        HStack(spacing: 12) {
            if let collectNote {
                Label(collectNote, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Spacer()
            } else if basket.isEmpty {
                Image(systemName: "hand.tap").foregroundStyle(.secondary)
                Text("Tap the words you don't know.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { withAnimation(.snappy) { collecting = false } }
                    .font(.subheadline)
            } else {
                Menu {
                    ForEach(basket.picks) { pick in
                        Button(role: .destructive) {
                            basket.remove(pick.id)
                        } label: {
                            Label(pick.german, systemImage: "minus.circle")
                        }
                    }
                    Divider()
                    Button("Clear all", role: .destructive) { basket.clear() }
                } label: {
                    Label("\(basket.count) picked", systemImage: "highlighter")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Button {
                    showSaveSheet = true
                } label: {
                    Label("Add to deck", systemImage: "rectangle.stack.badge.plus")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: - State

    private var savedWords: Set<String> { SongDeckStore.savedWords(for: song, context: modelContext) }
    private var lookedUpWords: Set<String> { Set(song.lookups.map { $0.german.lowercased() }) }

    /// Made on appear; the stand-in only covers the first render before it.
    private var translatorService: SongTranslationService {
        translator ?? SongTranslationService(mlxService: mlxService, modelContext: modelContext)
    }

    private var ownDeck: VocabOwnDeck {
        let song = song
        return VocabOwnDeck(
            parentID: song.id,
            title: SongDeckStore.deck(for: song, context: modelContext)?.topic ?? SongDeckStore.deckTitle(for: song),
            footer: "This song's own deck, also under Hören ▸ Lieder.",
            sourceText: song.lyrics,
            sourceNoun: "song",
            sentenceNoun: "line from the song",
            tutorWrote: song.model,
            deckID: song.deckID,
            preferredKind: .song,
            newDeckGenerator: SongDeckStore.generatorRaw,
            newDeckName: "Lieder-Wortschatz",
            coachSource: "song",
            lookups: song.lookups,
            make: { SongDeckStore.orCreateDeck(for: song, context: $0) },
            touch: { song.updatedAt = .now }
        )
    }

    private func setUp(force: Bool = false) {
        if translator == nil {
            translator = SongTranslationService(mlxService: mlxService, modelContext: modelContext)
        }
        if force || speechMatches.isEmpty && speech.isEmpty {
            speech = SongSpeech.highlight(in: song.lyrics)
            speechMatches = SongSpeech.matches(in: song.lyrics)
        }
        if inspector == nil {
            inspector = SongWordInspector.make(
                song: song,
                mlxService: mlxService,
                model: tutor,
                feedsCoach: modelManager.storyFeedsCoach,
                onSaved: { refreshReport() },
                context: modelContext
            )
        }
        inspector?.knownTranslations = SongWordInspector.knownTranslations(for: song)
        if goetheLevels.isEmpty {
            var levels: [String: GoetheLevel] = [:]
            for word in GoetheVocabService.orderedWords {
                levels[word.word.lowercased()] = levels[word.word.lowercased()] ?? word.lowestLevel
            }
            goetheLevels = levels
        }
        refreshReport()
    }

    private func refreshReport() {
        let known = SongVocab.knownWords(in: modelContext)
        let levels = goetheLevels
        let names = SongVocab.names(title: song.title, artist: song.artist) { levels[$0.lowercased()] != nil }
        let (id, title, lyrics) = (song.id, song.title, song.lyrics)
        Task {
            report = await Task.detached(priority: .utility) {
                SongVocab.report(id: id, title: title, lyrics: lyrics, known: known, ignoring: names)
            }.value
        }
    }

    private func goetheLevel(of term: JobVocabTerm) -> GoetheLevel? {
        term.forms.keys.compactMap { goetheLevels[$0.lowercased()] }.min { $0.rank < $1.rank }
    }

    /// The spelling a term is picked as: as the song sings it most, so the save sheet looks it up
    /// and the tutor gives the dictionary form.
    private func word(for term: JobVocabTerm) -> String {
        term.forms.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key ?? term.display
    }

    private func pick(_ term: JobVocabTerm) {
        let word = word(for: term)
        basket.add(word, example: line(containing: term))
    }

    /// The first line the word is sung in, from the lyrics as written.
    private func line(containing term: JobVocabTerm) -> String? {
        for form in term.forms.keys.sorted() {
            if let line = JobVocabAnalyzer.sentence(containing: form, in: song.lyrics) { return line }
        }
        return nil
    }

    private func pickWord(_ raw: String) {
        let cleaned = SingleWordTranslator.cleanWord(raw)
        guard !cleaned.isEmpty else { return }
        basket.toggle(cleaned, example: JobVocabAnalyzer.sentence(containing: cleaned, in: song.lyrics))
    }

    private func collectSelection(_ selection: String) {
        let span = selection.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard !span.isEmpty else { return }
        let example = JobVocabAnalyzer.sentence(containing: span, in: song.lyrics)
        if JobVocabAnalyzer.tokens(in: span).count <= 1 {
            basket.add(span, example: example)
        } else {
            spanChoice = JobVocabSpanChoice(span: span, words: JobVocabAnalyzer.contentWords(of: span), example: example)
        }
    }

    private func pencilMark(_ mark: PencilWordMark) {
        if mark.words.count == 1, let word = mark.words.first {
            pickWord(word)
        } else if let span = mark.span {
            collectSelection(span)
        } else {
            for word in mark.words where !GermanBasicWords.contains(word) {
                basket.add(word, example: JobVocabAnalyzer.sentence(containing: word, in: song.lyrics))
            }
        }
    }

    private func flashCollectNote(_ note: String) {
        collectNote = note
        Task {
            try? await Task.sleep(for: .seconds(2))
            collectNote = nil
        }
    }

    private func startSelecting() {
        withAnimation(.snappy) {
            collecting = false
            selectingLines = true
        }
    }

    private func stopSelecting() {
        withAnimation(.snappy) {
            selectingLines = false
            pickedLines = []
        }
    }

    private func togglePick(_ position: Int) {
        if pickedLines.contains(position) { pickedLines.remove(position) } else { pickedLines.insert(position) }
    }

    private func translateAll() {
        let service = translatorService
        let model = tutor
        Task { await service.translate(song, model: model) }
    }

    private func removeLookups(at offsets: IndexSet) {
        var entries = song.lookups
        entries.remove(atOffsets: offsets)
        song.setLookups(entries)
        try? modelContext.save()
        inspector?.knownTranslations = SongWordInspector.knownTranslations(for: song)
    }

    private func addAllToDeck() {
        let added = SongDeckStore.saveAllLookups(for: song, feedsCoach: modelManager.storyFeedsCoach, context: modelContext)
        addedCount = added
        refreshReport()
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            addedCount = nil
        }
    }

    private func flushReading() {
        let seconds = readingTimer.take()
        guard seconds > 0 else { return }
        song.readingSeconds += seconds
        try? modelContext.save()
    }
}

/// A line opened in `SongLineSheet`.
struct SongLineRef: Identifiable {
    let id = UUID()
    let line: String
}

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
