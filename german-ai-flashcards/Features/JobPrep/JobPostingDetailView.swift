//
//  JobPostingDetailView.swift
//  german-ai-flashcards
//
//  One job posting, read the way a tutor reads it with you: word by word, translating what you
//  don't know. Three surfaces show the same posting (the text, the saved PDF, the live page); a
//  double tap on any of them opens the same inspector, every lookup is kept with the posting, and
//  saved words build the posting's own flashcard deck. From here the learner can also rehearse an
//  interview for this posting.
//
//  Sammeln · Collect is the fast way to the deck: with it on, one tap picks a word (no inspector),
//  a selection asks „one phrase card or a card per word?“, and the tray at the bottom turns
//  everything picked into cards in one sheet. The Apple Pencil collects on the text and PDF surfaces
//  whether the mode is on or not: tap a word, run over a few, or circle them.
//

import SwiftUI
import SwiftData

struct JobPostingDetailView: View {
    @Bindable var posting: JobPosting
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    #if DEBUG
    /// `-jobPrep.debugOpen collect`: open in Collect mode with these words picked.
    var debugPicks: [String] = []
    /// `-jobPrep.debugOpen pdf`: open on the saved PDF.
    var debugSurface: JobReadingSurfaceKind? = nil
    #endif

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appTheme) private var appTheme
    @Environment(ActivityRouter.self) private var router

    @Query(sort: \SavedDeck.createdAt, order: .reverse) private var decks: [SavedDeck]
    // See `ChatConversation.interviewModeRaw` for the literal.
    @Query(filter: #Predicate<ChatConversation> { $0.modeRaw == "Interview" },
           sort: \ChatConversation.updatedAt, order: .reverse)
    private var interviews: [ChatConversation]

    @State private var inspector: WordInspectorModel?
    @State private var phraseDraft: PhraseDraft?
    @State private var showHelp = false
    @State private var surface: JobReadingSurfaceKind = .text
    /// The words and deck sections, as a sheet over the full-screen surfaces.
    @State private var showWords = false
    @State private var showInterviewSetup = false
    @State private var activeChat: ActiveChat?
    /// The live page, created the first time that surface is chosen and torn down with the screen.
    @State private var webModel: JobReadingWebModel?
    /// Briefly the count after "Add all to deck", to confirm.
    @State private var addedCount: Int?
    /// Set when the web surface had to drop the tutor to make room for the page.
    @State private var memoryNote: String?

    // Time on posting: runs while the screen is up and the app is in the foreground.
    @State private var readingTimer = StoryReadingTimer()
    @State private var wordsSaved = 0

    // Collect mode (`JobVocabBasket`).
    @State private var basket = JobVocabBasket()
    @State private var collecting = false
    @State private var spanChoice: JobVocabSpanChoice?
    @State private var showSaveSheet = false
    /// Briefly what the last bulk save did.
    @State private var collectNote: String?
    /// The usual job-ad phrases in this ad (`JobAdGlossary`): dotted in the text, listed below.
    @State private var adGlossary: GlossaryHighlight = .none
    @State private var adFormulas: [JobAdFormula] = []
    /// How much of the ad the learner's decks cover (`JobVocabCoverage`), worked out on appear.
    @State private var coverage: JobVocabCoverage?

    /// The tutor the lookups run on: the one that answered earlier lookups here, else the
    /// learner's story tutor, else whatever is on disk. Never starts a download for one word.
    private var postingModel: MLXModel {
        StoryStudyService.followUpModel(wrote: posting.model, fallback: modelManager.selectedStoryModel)
    }

    /// The live page shares memory with the tutor, so lookups there run on the lightest tutor on
    /// the device instead of the best one.
    private var webModelChoice: MLXModel {
        StoryStudyService.runnableModels.filter(\.isDownloaded).min { $0.minimumRAMGB < $1.minimumRAMGB } ?? postingModel
    }

    private func lookupModel(for kind: JobReadingSurfaceKind) -> MLXModel {
        kind == .web ? webModelChoice : postingModel
    }

    private var theme: ModelTheme { postingModel.theme }
    private var accent: Color { appTheme.accent(model: theme) }

    var body: some View {
        Group {
            if surface == .text {
                textLayout
            } else {
                immersiveLayout
            }
        }
        .tint(accent)
        .navigationTitle(posting.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    withAnimation(.snappy) { collecting.toggle() }
                } label: {
                    Image(systemName: collecting ? "checklist.checked" : "checklist")
                }
                .accessibilityLabel(collecting ? "Stop collecting words" : "Collect words")
                if let pageURL = posting.pageURL {
                    Link(destination: pageURL) {
                        Image(systemName: "safari")
                    }
                    .accessibilityLabel("Open the posting in Safari")
                }
                Button {
                    showHelp = true
                } label: {
                    Image(systemName: "info.circle")
                }
            }
        }
        .sheet(isPresented: $showHelp) {
            GestureHelpSheet(
                intro: "Two quick gestures help you learn while you read a job ad.",
                accent: theme.accent
            )
        }
        .sheet(isPresented: Binding(
            get: { inspector?.inspectedWord != nil },
            set: { if !$0 { inspector?.dismissInspector() } }
        )) {
            if let inspector {
                WordInspectorSheet(
                    source: inspector,
                    footer: "Saved words go into a flashcard deck for this posting. Find it here, under Job prep, or in Library ▸ Decks."
                )
            }
        }
        .sheet(item: $phraseDraft) { draft in
            AddEditPhraseSheet(
                modelManager: modelManager,
                mlxService: mlxService,
                anchorScenario: .jobInterview,
                phrase: nil,
                initialGerman: draft.german,
                deckTarget: PhraseDeckTarget(label: "this job ad's deck") { german, english in
                    JobDeckStore.saveWord(german: german, english: english, posting: posting, context: modelContext)
                }
            )
        }
        .sheet(isPresented: $showSaveSheet) {
            JobVocabSaveSheet(
                picks: basket.picks,
                posting: posting,
                modelManager: modelManager,
                mlxService: mlxService
            ) { added, deckTitle, keys in
                wordsSaved += added
                basket.remove(keys: keys)
                refreshCoverage()
                flashCollectNote(added == 0 ? "Already in \(deckTitle)" : "Added \(added) to \(deckTitle)")
            }
        }
        .jobVocabSpanDialog($spanChoice, basket: basket)
        .sheet(isPresented: $showWords) {
            NavigationStack {
                List {
                    lookupSection
                    formulaSection
                    deckSection
                    wordListSection
                    interviewSection
                }
                .themedListScreen()
                .navigationTitle("Wörter & Deck")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showWords = false }
                    }
                }
            }
            .tint(accent)
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showInterviewSetup) {
            ConversationSetupView(
                modelManager: modelManager,
                mlxService: mlxService,
                onResume: { convo in
                    showInterviewSetup = false
                    resume(convo)
                },
                onStart: { config in
                    showInterviewSetup = false
                    startNewChat(with: config)
                },
                fixedMode: .interview,
                initialCapture: captureForInterview,
                initialSnapshotFile: posting.snapshotFile,
                jobPostingID: posting.id
            )
        }
        .fullScreenCover(item: $activeChat) { chat in
            ConversationView(
                conversation: chat.conversation,
                config: chat.config,
                modelManager: modelManager,
                mlxService: mlxService
            )
        }
        .onAppear {
            SyncInUse.begin(posting.id)
            setUp()
            #if DEBUG
            if let debugSurface, surface != debugSurface, posting.availableSurfaces.contains(debugSurface) {
                surface = debugSurface
            }
            if !debugPicks.isEmpty, basket.isEmpty {
                collecting = true
                for word in debugPicks { basket.add(word, example: JobVocabAnalyzer.sentence(containing: word, in: posting.text)) }
            }
            #endif
            readingTimer.start()
            posting.lastOpenedAt = .now
        }
        .onDisappear {
            SyncInUse.end(posting.id)
            flushReading()
            webModel?.tearDown()
            webModel = nil
            // A lookup still waiting on a model load has no one to report to now.
            inspector?.tearDown()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readingTimer.start() } else { flushReading() }
        }
        .onChange(of: surface) { _, newValue in
            switchSurface(to: newValue)
        }
    }

    // MARK: - Layouts

    private var textLayout: some View {
        List {
            headerSection.themedListRow()
            if posting.availableSurfaces.count > 1 {
                surfaceSection
            }
            readSection.themedListRow()
            lookupSection
            formulaSection
            deckSection
            wordListSection
            interviewSection
        }
        .themedListScreen()
        .safeAreaInset(edge: .bottom) {
            if collecting || !basket.isEmpty || collectNote != nil {
                collectTray
            }
        }
    }

    /// The PDF and the live page want the whole screen; the words and the deck move into a sheet
    /// reached from the bar at the bottom.
    private var immersiveLayout: some View {
        VStack(spacing: 0) {
            surfacePicker
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            if let memoryNote {
                Text(memoryNote)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
            }
            surfaceView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .themedScreen()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if collecting || !basket.isEmpty || collectNote != nil {
                    collectTray
                }
                immersiveBar
            }
        }
    }

    @ViewBuilder
    private var surfaceView: some View {
        switch surface {
        case .text:
            ScrollView {
                JobPostingTextSurface(text: posting.text, decorations: decorations, callbacks: callbacks)
                    .padding(.horizontal, 16)
            }
        case .pdf:
            if let file = posting.snapshotFile, JobPostingSnapshotStore.exists(file) {
                JobPostingPDFSurface(
                    url: JobPostingSnapshotStore.url(for: file),
                    decorations: decorations,
                    callbacks: callbacks,
                    accent: accent
                )
            } else {
                ContentUnavailableView("No saved copy", systemImage: "doc.richtext",
                                       description: Text("This posting has no PDF copy."))
            }
        case .web:
            if let webModel, let url = posting.sourceURL {
                JobPostingWebSurface(model: webModel, url: url, decorations: decorations, accent: accent)
            } else {
                ContentUnavailableView("No link", systemImage: "safari",
                                       description: Text("This posting has no page to load."))
            }
        }
    }

    private var immersiveBar: some View {
        HStack(spacing: 12) {
            Button {
                showWords = true
            } label: {
                Label("\(posting.lookups.count) unbekannte Wörter", systemImage: "character.book.closed")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            if let deck = JobDeckStore.deck(for: posting, context: modelContext) {
                Button {
                    studyDeck(deck)
                } label: {
                    Label("Deck (\(deck.cards.count))", systemImage: "rectangle.stack.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            Spacer()
            Label(StoryProgressService.formatClock(posting.readingSeconds + readingTimer.seconds), systemImage: "timer")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: - Sections

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label(posting.sourceKind.label, systemImage: posting.sourceKind.systemImage)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(.tertiarySystemFill), in: appTheme.pillShape)
                    Spacer()
                    postingModel.logoImage
                        .resizable()
                        .scaledToFit()
                        .frame(height: 18)
                }
                if !posting.detailLine.isEmpty {
                    Text(posting.detailLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Label("\(posting.wordCount) Wörter", systemImage: "text.alignleft")
                    Label(StoryProgressService.formatClock(posting.readingSeconds + readingTimer.seconds), systemImage: "timer")
                        .monospacedDigit()
                        .accessibilityLabel("Time spent with this posting")
                    if let file = posting.snapshotFile, JobPostingSnapshotStore.exists(file) {
                        ShareLink(item: JobPostingSnapshotStore.url(for: file)) {
                            Label("PDF", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    private var surfaceSection: some View {
        Section {
            surfacePicker
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
        } footer: {
            Text(surface.blurb)
        }
    }

    private var surfacePicker: some View {
        Picker("Surface", selection: $surface) {
            ForEach(posting.availableSurfaces) { kind in
                Label(kind.rawValue, systemImage: kind.systemImage).tag(kind)
            }
        }
        .pickerStyle(.segmented)
    }

    private var readSection: some View {
        Section {
            JobPostingTextSurface(text: posting.text, decorations: decorations, callbacks: callbacks)
        } header: {
            Text("Stellenanzeige").themedSectionHeader()
        } footer: {
            Text(collecting
                 ? "Collecting: tap the words you don't know, or select a phrase and choose Add to deck. Picked words are marked yellow; add them all from the bar below. With the Apple Pencil, tap, underline or circle words."
                 : "Double-tap a word to translate it; select a phrase to translate, save it, or add it to the deck. Words you've saved are washed in color, words you looked up get a red dashed line, the usual job-ad phrases a dotted one. To pick many words at once, turn on Collect (the list button above) or use the Apple Pencil.")
        }
    }

    /// The words this learner double-tapped in this posting, kept with it.
    @ViewBuilder
    private var lookupSection: some View {
        let entries = posting.lookups
        Section {
            if entries.isEmpty {
                Text("Nothing looked up yet. Double-tap a word in the posting.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries) { entry in
                    HStack(spacing: 10) {
                        Text(entry.german)
                            .fontWeight(.medium)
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

                let unsaved = entries.filter { !savedWords.contains(JobDeckStoreKey.key($0.german)) }.count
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
            }
        } header: {
            Text("Unbekannte Wörter").themedSectionHeader()
        } footer: {
            if !entries.isEmpty {
                Text("Words and phrases you looked up here. Double-tapping one again answers straight from this list, with no wait. Swipe to remove.")
            }
        }
        .themedListRow()
    }

    @ViewBuilder
    private var deckSection: some View {
        let deck = JobDeckStore.deck(for: posting, context: modelContext)
        Section {
            if let deck, !deck.cards.isEmpty {
                Button {
                    studyDeck(deck)
                } label: {
                    Label("Study \(deck.cards.count) cards", systemImage: "rectangle.stack.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(.white)
                }
                .listRowBackground(theme.linear)
            } else {
                Text("Words you save while reading become a flashcard deck for this posting.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Flashcards").themedSectionHeader()
        }
        .themedListRow()
    }

    /// The usual job-ad phrases this ad uses, with what they mean. A tap on the plus puts one with
    /// the picks.
    @ViewBuilder
    private var formulaSection: some View {
        if !adFormulas.isEmpty {
            Section {
                ForEach(adFormulas) { formula in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(formula.german).font(.subheadline.weight(.medium))
                            Text(formula.english).font(.subheadline).foregroundStyle(.secondary)
                            if let note = formula.note {
                                Text(note).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 6)
                        let picked = basket.contains(formula.german)
                        Button {
                            if picked {
                                basket.toggle(formula.german, example: nil)
                            } else {
                                basket.add(formula.german, example: formulaExample(formula))
                            }
                        } label: {
                            Image(systemName: picked ? "checkmark.circle.fill" : "plus.circle")
                                .font(.title3)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(picked ? "Picked" : "Pick for the deck")
                    }
                }
                let unpicked = adFormulas.filter { !basket.contains($0.german) }
                if unpicked.count > 1 {
                    Button {
                        for formula in unpicked { basket.add(formula.german, example: formulaExample(formula)) }
                    } label: {
                        Label("Pick all \(unpicked.count)", systemImage: "plus.circle.fill")
                    }
                }
            } header: {
                Text("Formeln").themedSectionHeader()
            } footer: {
                Text("The set phrases German job ads are written in, dotted in the text. Double-tap one for its meaning.")
            }
            .themedListRow()
        }
    }

    private func formulaExample(_ formula: JobAdFormula) -> String? {
        JobAdGlossary.matches(in: posting.text).first { $0.formula == formula }
            .flatMap { JobVocabAnalyzer.sentence(containing: $0.span, in: posting.text) }
    }

    /// Every word of the ad, counted, to tick the unknown ones in one pass.
    private var wordListSection: some View {
        Section {
            if let coverage, coverage.distinct > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Your decks cover \(coverage.percent)% of this ad")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                    ProgressView(value: coverage.share)
                        .tint(accent)
                    Text(coverage.missing == 0
                         ? "Every word here is in a deck."
                         : "\(coverage.missing) of its \(coverage.distinct) words aren't in a deck yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
            NavigationLink {
                JobVocabAnalysisView(modelManager: modelManager, mlxService: mlxService, initialSelection: [posting.id])
            } label: {
                Label("Every word in this ad, by count", systemImage: "list.number")
            }
        } header: {
            Text("Wortliste").themedSectionHeader()
        } footer: {
            Text("Basic words and words already in your decks are hidden. Tick the ones you don't know and add them in one go; add more ads there to see the words they share.")
        }
        .themedListRow()
    }

    /// What has been picked, and the one button that makes cards of it.
    private var collectTray: some View {
        HStack(spacing: 12) {
            if let collectNote {
                Label(collectNote, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Spacer()
            } else if basket.isEmpty {
                Image(systemName: "hand.tap")
                    .foregroundStyle(.secondary)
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

    /// Interviews rehearsed for this posting: linked by id, or by the same link for chats from
    /// before the link existed.
    @ViewBuilder
    private var interviewSection: some View {
        let related = interviews.filter {
            $0.jobPostingID == posting.id || (posting.pageURL != nil && JobURL.same($0.jobURL, posting.sourceURL))
        }
        Section {
            Button {
                showInterviewSetup = true
            } label: {
                Label("Practice an interview for this posting", systemImage: "briefcase.fill")
            }
            ForEach(related) { convo in
                Button {
                    resume(convo)
                } label: {
                    ConversationRow(conversation: convo)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Interview").themedSectionHeader()
        } footer: {
            Text(related.isEmpty
                 ? "The recruiter reads this posting; the chat is in German."
                 : "Tap an earlier interview to pick it up again.")
        }
        .themedListRow()
    }

    // MARK: - Reading toolkit

    private var callbacks: JobReadingCallbacks {
        JobReadingCallbacks(
            onTapWord: { word in collecting ? pick(word) : inspect(word) },
            onTranslateSelection: { inspect($0) },
            onSavePhrase: { phraseDraft = PhraseDraft(german: $0) },
            onCollectSelection: { collectSelection($0) },
            onPencilMark: { pencilMark($0) }
        )
    }

    private var decorations: JobReadingDecorations {
        JobReadingDecorations(
            savedWords: savedWords,
            lookedUpWords: Set(posting.lookups.map { $0.german.lowercased() }),
            glossary: adGlossary,
            markedWords: basket.markedWords,
            markedPhrases: basket.markedPhrases,
            collecting: collecting
        )
    }

    // MARK: - Collect

    /// A tap in Collect mode: in the basket, or out again.
    private func pick(_ word: String) {
        let cleaned = SingleWordTranslator.cleanWord(word)
        guard !cleaned.isEmpty else { return }
        basket.toggle(cleaned, example: JobVocabAnalyzer.sentence(containing: cleaned, in: posting.text))
    }

    /// A selection to make cards of. One word goes straight in; several ask whether they are one
    /// phrase, a card each, or both.
    private func collectSelection(_ selection: String) {
        let span = selection.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard !span.isEmpty else { return }
        let example = JobVocabAnalyzer.sentence(containing: span, in: posting.text)
        let words = JobVocabAnalyzer.contentWords(of: span)
        if JobVocabAnalyzer.tokens(in: span).count <= 1 {
            basket.add(span, example: example)
        } else {
            spanChoice = JobVocabSpanChoice(span: span, words: words, example: example)
        }
    }

    /// The Pencil: one word toggles like a tap; words side by side ask like a selection; words
    /// circled apart from each other go in one by one.
    private func pencilMark(_ mark: PencilWordMark) {
        if mark.words.count == 1, let word = mark.words.first {
            pick(word)
        } else if let span = mark.span {
            collectSelection(span)
        } else {
            for word in mark.words where !GermanBasicWords.contains(word) {
                basket.add(word, example: JobVocabAnalyzer.sentence(containing: word, in: posting.text))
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

    /// Lowercased German words already saved to this posting's deck.
    private var savedWords: Set<String> {
        JobDeckStore.savedWords(for: posting, context: modelContext)
    }

    private func inspect(_ word: String) {
        inspector?.inspect(word)
    }

    private func setUp() {
        if adFormulas.isEmpty, adGlossary.isEmpty {
            adGlossary = JobAdGlossary.highlight(in: posting.text)
            adFormulas = JobAdGlossary.formulas(in: posting.text)
        }
        if inspector == nil {
            inspector = makeInspector(for: surface)
        }
        inspector?.knownTranslations = knownTranslations
        refreshCoverage()
    }

    /// The posting's own lookups, then the job-ad formulas it uses.
    private var knownTranslations: [String: KnownTranslation] {
        JobWordInspector.knownTranslations(for: posting)
            .merging(JobAdGlossary.knownTranslations(in: posting.text)) { lookup, _ in lookup }
    }

    private func refreshCoverage() {
        let source = posting.asVocabSource
        let deckWords = JobVocabDeckWords.fetch(in: modelContext)
        Task {
            coverage = await Task.detached(priority: .utility) {
                JobVocabCoverage.of([source], deckWords: deckWords)
            }.value
        }
    }

    private func makeInspector(for kind: JobReadingSurfaceKind) -> WordInspectorModel {
        JobWordInspector.make(
            posting: posting,
            mlxService: mlxService,
            model: lookupModel(for: kind),
            feedsCoach: modelManager.storyFeedsCoach,
            onSaved: {
                wordsSaved += 1
                refreshCoverage()
            },
            context: modelContext
        )
    }

    private func switchSurface(to kind: JobReadingSurfaceKind) {
        memoryNote = nil
        // The inspector's tutor may change with the surface; the answers so far carry over.
        let known = inspector?.knownTranslations ?? [:]
        inspector = makeInspector(for: kind)
        inspector?.knownTranslations.merge(known) { current, _ in current }
        inspector?.knownTranslations.merge(knownTranslations) { current, _ in current }

        if kind == .web {
            if webModel == nil { webModel = makeWebModel() }
            // WebKit's content process is the first thing iOS reclaims when memory is tight, and
            // a loaded tutor is most of this app's footprint. Under pressure, drop the tutor now;
            // the first lookup reloads it (the inspector says so while it does).
            if MemoryPressureMonitor.shared.level > .normal, mlxService.isModelLoaded {
                mlxService.unloadModel()
                MemorySaver.releaseCaches()
                memoryNote = "Memory is tight: the tutor was unloaded to make room for the page and reloads on the first lookup."
            }
        } else {
            webModel?.tearDown()
            webModel = nil
        }
    }

    private func makeWebModel() -> JobReadingWebModel {
        let model = JobReadingWebModel()
        model.onWordTap = { word in collecting ? pick(word) : inspect(word) }
        model.onTranslateSelection = { inspect($0) }
        model.onSavePhrase = { phraseDraft = PhraseDraft(german: $0) }
        return model
    }

    private func removeLookups(at offsets: IndexSet) {
        var entries = posting.lookups
        entries.remove(atOffsets: offsets)
        posting.setLookups(entries)
        try? modelContext.save()
        inspector?.knownTranslations = knownTranslations
    }

    private func addAllToDeck() {
        let added = JobDeckStore.saveAllLookups(for: posting, feedsCoach: modelManager.storyFeedsCoach, context: modelContext)
        wordsSaved += added
        addedCount = added
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            addedCount = nil
        }
    }

    private func studyDeck(_ deck: SavedDeck) {
        router.launch(.cardDeck(DeckStore(modelContext: modelContext).session(for: deck, style: modelManager.flashcardStyle)))
    }

    /// Close the current stretch of reading and add it to the posting.
    private func flushReading() {
        let seconds = readingTimer.take()
        guard seconds > 0 else { return }
        posting.readingSeconds += seconds
        try? modelContext.save()
    }

    // MARK: - Interview

    /// The posting as the setup screen expects a captured one, so "Practice an interview" starts
    /// with everything filled in. The chat caps the text to the tutor's window on Start.
    private var captureForInterview: JobPostingCapture {
        JobPostingCapture(
            title: posting.title,
            text: posting.text,
            company: posting.company ?? "",
            location: posting.location ?? "",
            url: posting.sourceURL ?? ""
        )
    }

    private func startNewChat(with config: ConversationConfig) {
        let convo = ChatConversation(config: config)
        modelContext.insert(convo)
        try? modelContext.save()
        DispatchQueue.main.async {
            activeChat = ActiveChat(conversation: convo, config: config)
        }
    }

    private func resume(_ convo: ChatConversation) {
        DispatchQueue.main.async {
            activeChat = ActiveChat(conversation: convo, config: convo.makeConfig(modelManager: modelManager, decks: decks))
        }
    }
}

/// How a lookup entry is matched against the deck: article stripped, lowercased, the same key
/// `JobDeckStore` stores cards under.
private enum JobDeckStoreKey {
    static func key(_ german: String) -> String { CardKind.matchKey(german) }
}

// MARK: - Preview

@MainActor
private func jobPostingDetailPreview() -> some View {
    let posting = JobPosting(
        title: "Werkstudent:in Softwareentwicklung (m/w/d)",
        text: "Deine Aufgaben\nDu entwickelst gemeinsam mit dem Team neue Funktionen für unsere Plattform und übernimmst eigenverantwortlich kleinere Projekte.\n\nDein Profil\nDu studierst Informatik oder ein vergleichbares Fach und bringst erste Erfahrung mit Swift mit. Zuverlässigkeit und Teamfähigkeit zeichnen dich aus.",
        sourceKind: .paste
    )
    posting.company = "Beispiel GmbH"
    posting.location = "Berlin"
    posting.setLookups([
        GlossaryEntry(german: "eigenverantwortlich", english: "on one's own responsibility"),
        GlossaryEntry(german: "Zuverlässigkeit", english: "reliability")
    ])
    return ForEach(AppTheme.allCases) { theme in
        NavigationStack {
            JobPostingDetailView(
                posting: posting,
                modelManager: MLXModelManager(),
                mlxService: MLXGenerationService()
            )
        }
        .environment(ActivityRouter())
        .environment(\.appTheme, theme)
        .inMemoryModelContainer(for: [JobPosting.self, SavedDeck.self, SavedCard.self, ChatConversation.self])
    }
}

#Preview("Job posting · 4 themes") { jobPostingDetailPreview() }
