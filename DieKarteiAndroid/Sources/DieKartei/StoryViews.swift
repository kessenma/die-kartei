@testable import DieKarteiCore
import SwiftUI

/// Home ▸ Reading ▸ Read a Short Story, as iOS's `StoryListView`: iOS's rows (`StoryRow`) and filter
/// bar (`StoryFilterBar`, shown once there are two stories), over `StoryLibrary`'s records, and New
/// Story (`StorySetupView`, written by the phone's tutor).
struct StoryListView: View {
    @State var library = StoryLibrary.shared
    @State var filter = StoryListFilter()

    var body: some View {
        let stories = library.stories
        let visible = filter.isActive ? stories.filter { filter.matches($0) } : stories
        List {
            Section {
                NavigationLink {
                    StorySetupView()
                } label: {
                    Label("New Story", decorativeSystemImage: "plus.circle.fill")
                        .font(.headline)
                }
            } footer: {
                Text("The German Tutor writes a short story at your level, then quizzes you on it — like the Lesen and Hören parts of the Goethe exams.")
            }
            .themedListRow()

            Section {
                NavigationLink {
                    StoryQueueView()
                } label: {
                    Label(queueTitle, decorativeSystemImage: "moon.stars.fill")
                }
                NavigationLink {
                    StoryProgressView()
                } label: {
                    Label("Reading progress", decorativeSystemImage: "chart.bar.xaxis")
                }
            }
            .themedListRow()

            if stories.count > 1 {
                filterSection(stories)
            }

            if !stories.isEmpty {
                storiesSection(stories: stories, visible: visible)
            }
        }
        .themedListScreen()
        .navigationTitle("Short Stories")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { library.reload() }
    }

    /// „Batch Queue“, with how many stories wait (iOS: Home ▸ All Activities ▸ Batch).
    var queueTitle: String {
        let waiting = StoryQueue.shared.queued.count
        return waiting > 0 ? "Batch Queue · \(waiting) waiting" : "Batch Queue"
    }

    func filterSection(_ stories: [StudyStoryRecord]) -> some View {
        Section {
            StoryFilterBar(
                filter: $filter,
                levels: CEFRLevel.allCases.filter { level in stories.contains { $0.level == level } },
                genres: StoryGenre.allCases.filter { genre in stories.contains { $0.genre == genre } },
                hasPictures: stories.contains { $0.coverImage != nil }
            )
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } header: {
            HStack {
                Text("Filter").themedSectionHeader()
                Spacer()
                if filter.isActive {
                    Button("Clear") { filter = StoryListFilter() }
                        .font(.caption.weight(.semibold))
                }
            }
        }
    }

    @ViewBuilder
    func storiesSection(stories: [StudyStoryRecord], visible: [StudyStoryRecord]) -> some View {
        if visible.isEmpty {
            Section {
                VStack(spacing: 8) {
                    Text("No stories match").font(.headline)
                    Text("Nothing in your library fits these filters yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Clear filters") { filter = StoryListFilter() }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .themedListRow()
        } else {
            let seconds = library.secondsByStory
            Section {
                ForEach(visible, id: \.id) { story in
                    NavigationLink {
                        StoryDetailView(storyID: story.id)
                    } label: {
                        StoryRow(story: story, secondsRead: seconds[story.id] ?? 0)
                    }
                }
                // Offsets index the rows on screen (the filtered list), as on iOS.
                .onDelete { offsets in
                    for story in offsets.compactMap({ $0 < visible.count ? visible[$0] : nil }) {
                        library.delete(story)
                    }
                }
            } header: {
                HStack {
                    Text("Your Stories").themedSectionHeader()
                    Spacer()
                    if filter.isActive {
                        Text("\(visible.count) of \(stories.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .themedListRow()
        }
    }
}

/// One story, as iOS's `StoryDetailView`: the header (level, style, words, best score, the time
/// clock), then Lesen or Hören.
///
/// Lesen: the text in German or English (written by the tutor the first time Englisch is picked,
/// as iOS translates on demand), Vorlesen & mitlesen (`StoryReadAloudView`), the glossary.
/// Hören: iOS's Worum geht's? (`StoryGistFlow.swift`, linked): guess words, listen with the text
/// hidden, say the gist, compare it with the key points (written by the tutor for a story that has
/// none), the attempt saved as a Hören round. Both: the words looked up here, and iOS's quiz
/// (`StoryQuizView`, linked) with written answers graded by the phone's tutor. Time with the story
/// is logged as iOS logs it, under the mode it was spent in. Both: Nacherzählen as the last row,
/// and „Weiter: Nacherzählen“ under Hören's compare card once it's done (iOS's `StoryRetellView`,
/// linked; StoryRetell+Android.swift). A double-tap on a word in the German
/// text opens iOS's word inspector (`TappableGermanText`, `WordInspectorSheet`): its English, and
/// a save into the story's deck; lookups and saves count with the reading, as iOS. Dialogue and
/// E-Mail stories read each speaker in their role's voice. Not here yet: pictures.
struct StoryDetailView: View {
    let storyID: UUID

    enum StudyMode: String, CaseIterable {
        case read = "Lesen"
        case listen = "Hören"
    }

    enum StoryLanguage: String, CaseIterable {
        case german = "Deutsch"
        case english = "Englisch"
    }

    init(storyID: UUID, initialMode: StudyMode = .read) {
        self.storyID = storyID
        _mode = State(initialValue: initialMode)
    }

    @State var library = StoryLibrary.shared
    @State var tutors = TutorStore.shared
    @State var readingTimer = StoryReadingTimer()
    @State var previousSeconds = 0
    @State var mode: StudyMode
    @State var language: StoryLanguage = .german
    /// The story whose questions are open (pushed, as iOS pushes them).
    @State var quizStory: StudyStoryRecord?
    @State var quizRun = UUID()
    /// The full-screen read-aloud player (`StoryReadAloudView`).
    @State var showReadAloud = false
    /// Hören's predict → listen → summary → compare flow.
    @State var gist = StoryGistSession()
    /// Hören's round play button: the whole story, the spoken word marked in the transcript.
    @State var listener: StoryReadAloudPlayer?
    @State var playSlow = false
    /// Translation and key points are written by the phone's tutor on demand.
    @State var translationFailed = false
    @State var makingKeyPoints = false
    /// Double-tap lookups (iOS's `StoryWordInspector`), and what this stretch of reading used.
    @State var inspector: WordInspectorModel?
    @State var savedWords: Set<String> = []
    @State var lookups = 0
    @State var wordsSaved = 0
    /// Nacherzählen · Retell (iOS's `StoryRetellView`, linked), pushed like the quiz.
    @State var retellStory: StudyStoryRecord?
    @State var retellRun = UUID()
    @AppStorage(StoryRetell.settingKey) var retellOn = StoryRetell.settingDefault
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.appTheme) var appTheme

    var body: some View {
        Group {
            if let story = library.story(storyID) {
                reader(story)
            } else {
                Text("This story is no longer in your library.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            previousSeconds = library.secondsRead(storyID: storyID)
            readingTimer.start()
            if inspector == nil {
                inspector = StoryWordInspector.make(storyID: storyID) {
                    wordsSaved += 1
                    refreshSavedWords()
                }
            }
            refreshSavedWords()
        }
        .onDisappear {
            listener?.stop()
            inspector?.tearDown()
            // The read-aloud player covers this screen rather than replacing it; following along
            // there is still time with the story.
            guard !showReadAloud else { return }
            flushReading()
        }
        .onChange(of: scenePhase) { _, phase in
            // Flush rather than merely pause on the way out, as iOS does: a stopped app can be
            // killed without another chance to save.
            if phase == .active { readingTimer.start() } else { flushReading() }
        }
        .onChange(of: language) { _, newValue in
            if newValue == .english { ensureTranslation() }
        }
        .onChange(of: mode) { oldMode, _ in
            listener?.stop()
            // Close the stretch under the mode it was actually spent in, so reading and
            // listening time stay separable.
            flushReading(asListening: oldMode == .listen)
            readingTimer.start()
        }
    }

    func reader(_ story: StudyStoryRecord) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        CEFRLevelChip(level: story.level)
                        Text(story.genre.label)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.secondary.opacity(0.15), in: appTheme.pillShape)
                        Spacer()
                    }
                    StoryStatsLine(wordCount: story.wordCount, bestScore: story.bestScore,
                                   seconds: previousSeconds + readingTimer.seconds)
                }
                .padding(.vertical, 2)
            }
            .themedListRow()

            Section {
                Picker("Mode", selection: $mode) {
                    ForEach(StudyMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }

            if mode == .read {
                readSections(story)
            } else {
                listenSections(story)
            }

            StoryLookupSection(entries: story.lookups) { offsets in
                var updated = story
                var entries = story.lookups
                for index in offsets.sorted(by: >) where index < entries.count {
                    entries.remove(at: index)
                }
                updated.setLookups(entries)
                library.save(updated)
            }
            StoryQuestionsSection(count: story.questions.count, isListening: mode == .listen,
                                  background: theme(story).linear) {
                var updated = story
                updated.lastStudiedAsListening = (mode == .listen)
                library.save(updated)
                quizRun = UUID()
                quizStory = updated
            }
            if showsRetell(story) {
                StoryRetellEntrySection(pictures: false) { openRetell(story) }
            }
        }
        .navigationDestination(isPresented: Binding(get: { quizStory != nil }, set: { if !$0 { quizStory = nil } })) {
            if let quizStory {
                // Keyed per run: Skip keeps a pushed view's state between pushes.
                StoryQuizView(host: AndroidStoryQuizHost(story: quizStory), isListening: mode == .listen)
                    .id(quizRun)
            }
        }
        .navigationDestination(isPresented: Binding(get: { retellStory != nil }, set: { if !$0 { retellStory = nil } })) {
            if let retellStory {
                // Keyed per run: Skip keeps a pushed view's state between pushes.
                StoryRetellView(host: AndroidStoryRetellHost(story: retellStory))
                    .id(retellRun)
            }
        }
        .sheet(isPresented: Binding(
            get: { inspector?.inspectedWord != nil },
            set: { if !$0 { inspector?.dismissInspector() } }
        )) {
            if let inspector {
                WordInspectorSheet(
                    source: inspector,
                    footer: "Saved words go into a flashcard deck for this story — find it under Library ▸ Decks."
                )
            }
        }
        .fullScreenCover(isPresented: $showReadAloud) {
            StoryReadAloudView(title: story.title, text: story.storyText, accent: theme(story).accent,
                               speakers: story.genre.hasNamedSpeakers ? VoiceChoice.speakers(story.speakers) : nil)
        }
        .tint(appTheme.accent(model: theme(story)))
        .themedListScreen()
        .navigationTitle(story.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Lesen

    @ViewBuilder
    func readSections(_ story: StudyStoryRecord) -> some View {
        Section {
            Picker("Language", selection: $language) {
                ForEach(StoryLanguage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
        }

        Section {
            if language == .german {
                VStack(alignment: .leading, spacing: 14) {
                    readAloudButton(story)
                    tappableParagraphs(story)
                }
                .padding(.vertical, 4)
            } else if let english = story.englishText, !english.isEmpty {
                paragraphs(english)
                    .padding(.vertical, 4)
            } else if isTranslating {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Translating…")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } else if translationFailed || tutors.available == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Label(tutors.available == nil ? "Translating needs a tutor model on this phone." : "Translation failed.",
                          decorativeSystemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.red)
                    if tutors.available != nil {
                        Button("Try Again") { ensureTranslation() }
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("Geschichte").themedSectionHeader()
        } footer: {
            if language == .german {
                Text("Double-tap a word for its English and to save it to this story's deck.")
            } else if language == .english {
                Text("The English is a check after reading.")
            } else if isTranslating {
                Text("The English translation is being written in the background.")
            }
        }
        .themedListRow()

        StoryGlossarySection(entries: story.glossary)
    }

    /// The German text, word by word: a double-tap inspects a word; saved words are in the accent,
    /// looked-up words underlined in red, glossary words in grey (iOS's marks).
    func tappableParagraphs(_ story: StudyStoryRecord) -> some View {
        let glossary = Set(StoryGlossaryHighlighter.highlight(for: story.glossary, in: story.storyText).words.keys)
        let looked = Set(story.lookups.map { $0.german.lowercased() })
        let accent = appTheme.accent(model: theme(story))
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(Self.paragraphs(story.storyText), id: \.self) { paragraph in
                TappableGermanText(text: paragraph, savedWords: savedWords, lookedUpWords: looked,
                                   glossaryWords: glossary, accent: accent) { word in
                    lookups += 1
                    inspector?.inspect(word)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    func refreshSavedWords() {
        guard let story = library.story(storyID) else { return }
        savedWords = library.savedWords(for: story)
        if let inspector {
            inspector.knownTranslations = library.knownTranslations(for: story)
        }
    }

    func paragraphs(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Self.paragraphs(text), id: \.self) { paragraph in
                Text(paragraph)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Opens the full-screen read-aloud player (iOS's: follow-along highlight, auto-scroll, controls).
    func readAloudButton(_ story: StudyStoryRecord) -> some View {
        Button {
            // Following along shows the text: in Hören that is revealing it early.
            if mode == .listen, !gist.transcriptVisible { gist.revealedEarly = true }
            listener?.stop()
            showReadAloud = true
        } label: {
            Label("Vorlesen & mitlesen", decorativeSystemImage: "play.circle.fill")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .foregroundStyle(.white)
                .background(theme(story).linear, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(12), style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Hören (Worum geht's?)

    /// Hören, as DLI teaches it: predict, listen with the text hidden, say the gist, compare.
    /// The transcript appears once the summary is written or skipped (or on "Text zeigen").
    @ViewBuilder
    func listenSections(_ story: StudyStoryRecord) -> some View {
        if gist.phase == .predict {
            Section {
                GistPredictCard(story: story, session: gist) {
                    if listener?.isPlaying != true { togglePlay(story) }
                }
            }
            .themedListRow()
        }
        listenSection(story).themedListRow()
        if gist.phase == .summary {
            Section {
                GistSummaryCard(session: gist) {
                    gist.compare(points: story.keyPoints.count)
                    if !story.hasKeyPoints { ensureTranslation() }
                }
            }
            .themedListRow()
        }
        if gist.phase == .compare || gist.phase == .done {
            Section {
                compareCard(story)
                if gist.phase == .done, showsRetell(story) {
                    StoryRetellContinueButton { openRetell(story) }
                }
            } header: {
                Text("Vergleichen · Compare").themedSectionHeader()
            }
            .themedListRow()
        }
        if gist.transcriptVisible {
            Section {
                transcript(story)
                    .padding(.vertical, 4)
            } header: {
                Text("Zum Text").themedSectionHeader()
            }
            .themedListRow()
        } else {
            Section {
                GistHiddenTranscript(session: gist) {
                    listener?.stop()
                    gist.finishListening(story: story)
                }
            } header: {
                Text("Zum Text").themedSectionHeader()
            }
            .themedListRow()
        }
    }

    func compareCard(_ story: StudyStoryRecord) -> some View {
        #if DEBUG
        GistCompareCard(
            story: story, session: gist, makingPoints: makingKeyPoints,
            canMakePoints: tutors.available != nil,
            onMakePoints: { makeKeyPoints(story) }, onFinish: { finishGist(story) },
            onJudge: nil
        )
        #else
        GistCompareCard(
            story: story, session: gist, makingPoints: makingKeyPoints,
            canMakePoints: tutors.available != nil,
            onMakePoints: { makeKeyPoints(story) }, onFinish: { finishGist(story) }
        )
        #endif
    }

    func listenSection(_ story: StudyStoryRecord) -> some View {
        let playing = listener?.isPlaying == true
        return Section {
            VStack(spacing: 14) {
                readAloudButton(story)

                HStack(spacing: 28) {
                    Toggle(isOn: $playSlow) {
                        Label("Langsam", decorativeSystemImage: "tortoise.fill")
                            .font(.subheadline)
                    }
                    .disabled(playing)

                    Button {
                        togglePlay(story)
                    } label: {
                        Image(systemName: playing ? "stop.fill" : "play.fill")
                            .font(.title)
                            .frame(width: 64, height: 64)
                            .foregroundStyle(.white)
                            .background(theme(story).linear, in: Circle())
                            .spokenAs(playing ? "Stop" : "Play the story")
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 8)
        } header: {
            Text("Hören").themedSectionHeader()
        } footer: {
            Text("Listen as often as you like. Tap Vorlesen & mitlesen to follow along with each word highlighted as it's read, or use the round button to just listen.")
        }
    }

    /// The whole story with the spoken word marked, as iOS's listen-mode transcript.
    func transcript(_ story: StudyStoryRecord) -> some View {
        var attributed = AttributedString(story.storyText)
        if let spoken = listener?.spokenRange, let range = Range(spoken, in: attributed) {
            attributed[range].foregroundColor = theme(story).accent
            attributed[range].font = .body.bold()
        }
        return Text(attributed)
            .font(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    func togglePlay(_ story: StudyStoryRecord) {
        if let listener, listener.isPlaying {
            listener.stop()
            return
        }
        if mode == .listen {
            gist.plays += 1
            if gist.phase == .predict { gist.startListening() }
        }
        let player = StoryReadAloudPlayer(text: story.storyText, voice: AppVoice.player,
                                          speakers: story.genre.hasNamedSpeakers ? VoiceChoice.speakers(story.speakers) : nil)
        player.setSlow(playSlow)
        // Heard to the end: on to the summary (never on a stop or a mode switch).
        player.onFinish = { [gist] in
            if mode == .listen { gist.finishListening(story: story) }
        }
        listener = player
        player.start(at: 0)
    }

    func finishGist(_ story: StudyStoryRecord) {
        gist.save(story: library.story(story.id) ?? story, points: story.keyPoints)
        gist.phase = .done
    }

    // MARK: - Nacherzählen

    /// The setting is on and there is a story to retell (iOS's `showsRetell`).
    func showsRetell(_ story: StudyStoryRecord) -> Bool {
        retellOn && !story.storyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func openRetell(_ story: StudyStoryRecord) {
        listener?.stop()
        retellRun = UUID()
        retellStory = story
    }

    // MARK: - The tutor on demand

    var isTranslating: Bool { StoryTranslationTracker.shared.isTranslating(storyID) }

    /// iOS's `ensureTranslation`: the English written once, the first time it's wanted.
    func ensureTranslation() {
        guard let story = library.story(storyID), story.englishText?.isEmpty != false, !isTranslating,
              let model = tutors.available else { return }
        translationFailed = false
        let draft = StoryRecordDraft(story)
        let library = self.library
        let writer = StoryWriter(tutor: tutors, model: model) { library.saveWritten(draft.record) }
        Task {
            let ok = await writer.translateIfNeeded(for: draft)
            translationFailed = !ok
        }
    }

    /// Key points for a story made without them (Hören's compare step).
    func makeKeyPoints(_ story: StudyStoryRecord) {
        guard !makingKeyPoints, let model = tutors.available else { return }
        makingKeyPoints = true
        let draft = StoryRecordDraft(library.story(story.id) ?? story)
        let library = self.library
        let writer = StoryWriter(tutor: tutors, model: model) { library.saveWritten(draft.record) }
        Task {
            await writer.makeKeyPoints(for: draft)
            makingKeyPoints = false
            gist.ticks = Array(repeating: nil, count: draft.keyPoints.count)
        }
    }

    // MARK: - Helpers

    /// The colours of the tutor that wrote the story, or the phone's tutor.
    func theme(_ story: StudyStoryRecord) -> ModelTheme {
        (story.modelRaw.flatMap { MLXModel(rawValue: $0) } ?? TutorStore.shared.available ?? .gemma4_E4B_german).theme
    }

    /// The text's paragraphs, as iOS splits it.
    static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// iOS's `flushReading`: the stretch is logged once, under the mode it was spent in; one too
    /// short to keep goes back to the timer to join the next.
    func flushReading(asListening: Bool? = nil) {
        let seconds = readingTimer.take()
        guard let story = library.story(storyID) else { return }
        if library.recordReading(story: story, seconds: seconds, wasListening: asListening ?? (mode == .listen),
                                 lookups: lookups, wordsSaved: wordsSaved) != nil {
            previousSeconds += seconds
            lookups = 0
            wordsSaved = 0
        } else {
            readingTimer.giveBack(seconds)
        }
    }
}
