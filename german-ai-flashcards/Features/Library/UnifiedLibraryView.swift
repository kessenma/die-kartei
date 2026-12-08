//
//  UnifiedLibraryView.swift
//  german-ai-flashcards
//
//  The Library tab: a content archive for everything the user has made — flashcard decks,
//  conversations, imported papers/scans, and saved phrases. Purely browse/manage; launching
//  new activities lives on the Home hub. Replaces the flashcard-only SavedDecksView.
//

import SwiftUI
import SwiftData

struct UnifiedLibraryView: View {
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    enum Segment: String, CaseIterable, Identifiable {
        case decks = "Decks"
        case chats = "Chats"
        case reading = "Reading"
        case phrases = "Phrases"
        var id: String { rawValue }
    }

    /// One section on its own, pushed from Meins (the rooms layout): no segment picker and no
    /// stack of its own, the title is the section's.
    var only: Segment? = nil

    @State private var segment: Segment = .decks
    private var shownSegment: Segment { only ?? segment }
    @Query(sort: \SavedDeck.createdAt, order: .reverse) private var decks: [SavedDeck]
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @State private var deckForStats: SavedDeck?
    /// The deck whose course is being chosen (the leading swipe's Course action).
    @State private var deckForCourse: SavedDeck?
    @State private var showingDeckMix = false
    /// Decks picked in the mix sheet, launched once the sheet is gone (a cover can't present
    /// over a sheet that's still dismissing).
    @State private var pendingMix: [SavedDeck] = []

    // Where each deck belongs and comes from, for the rows.
    @Query(sort: \ClassCourse.sortOrder) private var courses: [ClassCourse]
    @Query private var stories: [StudyStory]
    @Query private var papers: [StudyPaper]
    @Query private var handouts: [ClassMaterial]

    private var deckStore: DeckStore { DeckStore(modelContext: modelContext) }
    private var browsableDecks: [SavedDeck] { decks.filter(\.isBrowsableContent) }
    private var mixableDecks: [SavedDeck] { browsableDecks.filter { !$0.cards.isEmpty } }

    var body: some View {
        if only != nil {
            content
        } else {
            NavigationStack { content }
        }
    }

    private var content: some View {
            Group {
                switch shownSegment {
                case .decks:
                    decksList
                case .chats:
                    ConversationListView(modelManager: modelManager, mlxService: mlxService, showsCreateActions: false)
                case .reading:
                    readingList
                case .phrases:
                    PhraseLibraryView(modelManager: modelManager, mlxService: mlxService, embedded: true)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if only == nil {
                    ToolbarItem(placement: .principal) {
                        Picker("Section", selection: $segment) {
                            ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 340)
                    }
                }
            }
            .modifier(OnlyTitle(only: only))
            .sheet(isPresented: $showingDeckMix, onDismiss: launchPendingMix) {
                DeckMixPickerSheet(decks: mixableDecks) { pendingMix = $0 }
            }
            .sheet(item: $deckForStats) { deck in
                DeckStatsSheet(deck: deck, sortedResults: deck.quizResults.sorted { $0.date > $1.date })
            }
            .confirmationDialog(
                "Which course is it for?",
                isPresented: Binding(get: { deckForCourse != nil }, set: { if !$0 { deckForCourse = nil } }),
                titleVisibility: .visible,
                presenting: deckForCourse
            ) { deck in
                ForEach(courses.filter { !$0.isArchived && $0.id != deck.courseID }) { course in
                    Button(course.name) { setCourse(course, for: deck) }
                }
                if let current = courses.first(where: { $0.id == deck.courseID }) {
                    Button("Take it off \(current.name)", role: .destructive) { setCourse(nil, for: deck) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { deck in
                Text("\(deck.topic) shows on the course's page under Deutschkurs. A deck is on one course at a time.")
            }
    }

    // MARK: - Decks

    @ViewBuilder
    private var decksList: some View {
        List {
            if browsableDecks.isEmpty {
                ContentUnavailableView(
                    "No Saved Decks",
                    systemImage: "tray",
                    description: Text("Generate vocabulary and it will be saved here automatically.")
                )
                // A Mac list row doesn't stretch its content; without this the message sits left.
                .frame(maxWidth: .infinity)
            } else {
                let links = DeckLinks(courses: courses, stories: stories, papers: papers, handouts: handouts, decks: browsableDecks)
                if mixableDecks.count >= 2 {
                    // Its own section, so it has all four corners and the decks' section starts
                    // cleanly under the legend.
                    Section {
                        Button {
                            showingDeckMix = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "square.stack.3d.up.fill")
                                    .font(.title3)
                                    .foregroundStyle(.tint)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Mix decks")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.primary)
                                    Text("Study several decks as one session")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .themedListRow()
                    }
                }
                Section {
                    ForEach(browsableDecks, id: \.id) { deck in
                        HStack(spacing: 0) {
                            Button {
                                router.launch(.cardDeck(deckStore.session(for: deck, style: modelManager.flashcardStyle)))
                            } label: {
                                SavedDeckRow(deck: deck, course: links.course(of: deck), source: links.source(of: deck))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, alignment: .leading)

                            DeckRowTrailing(hasResults: !deck.quizResults.isEmpty) { deckForStats = deck }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 0))
                        .themedListRow()
                        .contextMenu {
                            if !deck.quizResults.isEmpty {
                                Button {
                                    deckForStats = deck
                                } label: {
                                    Label("Stats", systemImage: "info.circle")
                                }
                            }
                        }
                        // Leading edge, so the trailing swipe stays Delete where muscle memory puts
                        // it. `document(for:)` is nil for a deck that can't travel between devices.
                        .swipeActions(edge: .leading) {
                            if let document = DeckTransfer.document(for: deck) {
                                ShareLink(
                                    item: document,
                                    preview: SharePreview(
                                        deck.topic,
                                        image: Image(systemName: "rectangle.stack.fill")
                                    )
                                ) {
                                    Label("Share", systemImage: "square.and.arrow.up")
                                }
                                .tint(.blue)
                            }
                            // A course's own word deck stays on its course.
                            if !courses.isEmpty, !links.isCourseOwnDeck(deck) {
                                Button {
                                    deckForCourse = deck
                                } label: {
                                    Label("Course", systemImage: "graduationcap")
                                }
                                .tint(ClassNotesTile.tint)
                            }
                            if !deck.quizResults.isEmpty {
                                Button {
                                    deckForStats = deck
                                } label: {
                                    Label("Stats", systemImage: "info.circle")
                                }
                                .tint(.indigo)
                            }
                        }
                    }
                    .onDelete(perform: deleteDecks)
                } header: {
                    // The badges' key heads the decks it explains (gone at accessibility sizes).
                    DeckIconLegend()
                        .textCase(nil)
                        .themedPlainInset()
                }
            }
        }
        .themedListScreen(plain: true)
    }

    private func launchPendingMix() {
        guard pendingMix.count >= 2 else { return }
        let mix = pendingMix
        pendingMix = []
        router.launch(.cardDeck(deckStore.mixSession(for: mix, style: modelManager.flashcardStyle)))
    }

    private func setCourse(_ course: ClassCourse?, for deck: SavedDeck) {
        deck.courseID = course?.id
        course?.updatedAt = .now
        try? modelContext.save()
        deckForCourse = nil
    }

    private func deleteDecks(at offsets: IndexSet) {
        for index in offsets {
            let deck = browsableDecks[index]
            // Stop an illustration run on this deck before the model objects go away, then drop
            // the whole picture directory — cards cascade-delete but their PNGs don't.
            if DeckIllustrationService.shared.illustratingDeckUUID == deck.id {
                DeckIllustrationService.shared.stop()
            }
            CardImageStore.deleteImages(for: deck.id)
            // A handout made from the document has its own copy of the file.
            ClassMaterialStore.delete(deck.sourceFile)
            modelContext.delete(deck)
        }
        try? modelContext.save()
    }

    // MARK: - Reading

    private var readingList: some View {
        List {
            Section {
                NavigationLink {
                    StoryListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label(bi: "Geschichten · Stories", systemImage: "book.pages")
                }
                NavigationLink {
                    PaperListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label(bi: "Texte & Links · Texts and links", systemImage: "doc.text.magnifyingglass")
                }
                NavigationLink {
                    PhotoScanListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label(bi: "Foto scannen · Scan a photo", systemImage: "camera.viewfinder")
                }
                NavigationLink {
                    JobPostingListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label("Job Postings", systemImage: "briefcase.fill")
                }
                NavigationLink {
                    SongListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label("Songs", systemImage: "music.note.list")
                }
                NavigationLink {
                    ClassMaterialListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label("Class Handouts", systemImage: "graduationcap.fill")
                }
            } footer: {
                Text("AI-written stories at your level, German texts you've imported or scanned, the job ads you're studying, the songs you read along with, and the handouts from your German class. Open one to study its vocabulary and practice questions, or discuss it with the AI.")
                    .themedSectionFooter()
            }
            .themedListRow()
        }
        .themedListScreen(plain: true)
    }

}

/// The title a lone section takes when Meins pushes it.
private struct OnlyTitle: ViewModifier {
    let only: UnifiedLibraryView.Segment?

    func body(content: Content) -> some View {
        if only == .decks {
            content.biNavigationTitle("Decks", nil)
        } else {
            content
        }
    }
}

// MARK: - Deck row components (moved from the retired SavedDecksView)

// The legend, the row's look, the badges and the stats list are shared with Android:
// `DeckIconLegend`, `LibraryDeckRow`, `DeckModeIcon`, `DeckStatsList` (LibraryRows.swift), drawn
// from `DeckRowFacts` (Models/LibraryRowFacts.swift, which also holds `DeckSource`).

/// What the Library says about where a deck belongs and where it came from: its course, and the
/// story, paper, scan or handout behind it. Built once per list render from four queries.
private struct DeckLinks {
    private let courseNames: [UUID: String]
    private let courseOwnDecks: Set<UUID>
    private let sources: [UUID: DeckSource]

    init(courses: [ClassCourse], stories: [StudyStory], papers: [StudyPaper], handouts: [ClassMaterial],
         decks: [SavedDeck]) {
        courseNames = Dictionary(courses.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        courseOwnDecks = Set(courses.compactMap(\.deckID))
        var sources: [UUID: DeckSource] = [:]
        // A handout read with the deck says the least about where it came from, so it goes in
        // first and a story or paper that made the deck overwrites it.
        for handout in handouts {
            if let id = handout.glossaryDeckID {
                sources[id] = DeckSource(text: "Vocab for \u{201C}\(handout.title)\u{201D}", symbol: "doc.text")
            }
        }
        for paper in papers {
            if let id = paper.deckID {
                sources[id] = DeckSource(text: "From \u{201C}\(paper.title)\u{201D}", symbol: paper.sourceSymbol)
            }
        }
        for story in stories {
            if let id = story.deckID {
                sources[id] = DeckSource(text: "From the story \u{201C}\(story.title)\u{201D}", symbol: "book.pages")
            }
        }
        // A document deck names its own origin, since nothing else in the Library points at it.
        // Last, and only where nothing more specific was found: a deck read with a handout is
        // better described by that handout than by the file it happens to keep.
        for deck in decks where deck.kind == .document && deck.hasSourceFile && sources[deck.id] == nil {
            let kind = ClassMaterial.SourceKind.forFile(deck.sourceFile)
            sources[deck.id] = DeckSource(
                text: kind == .photo ? "From a photo" : "From a PDF",
                symbol: kind.systemImage
            )
        }
        self.sources = sources
    }

    func course(of deck: SavedDeck) -> String? {
        deck.courseID.flatMap { courseNames[$0] }
    }

    func source(of deck: SavedDeck) -> DeckSource? {
        sources[deck.id]
    }

    func isCourseOwnDeck(_ deck: SavedDeck) -> Bool {
        courseOwnDecks.contains(deck.id)
    }
}

private struct SavedDeckRow: View {
    let deck: SavedDeck
    var course: String? = nil
    var source: DeckSource? = nil

    private var latestResult: QuizResult? {
        deck.quizResults.max(by: { $0.date < $1.date })
    }

    private var facts: DeckRowFacts {
        DeckRowFacts(
            topic: deck.topic,
            cardCount: deck.cards.count,
            includeExamples: deck.includeExamples,
            includeConjugations: deck.includeConjugations,
            showsVerbs: DeckRowFacts.showsVerbs(deck.wordTypeFilter),
            hasPausedSession: deck.hasPausedSession,
            createdAt: deck.createdAt,
            generationTimeSeconds: deck.generationTimeSeconds,
            logoName: deck.generatorLogoName,
            kindSymbol: deck.kindSymbol,
            course: course,
            source: source,
            latest: latestResult?.facts
        )
    }

    /// This deck's pictures are being drawn (`DeckPicturesPill` shows the same run).
    private var progress: DeckRowProgress? {
        let illustration = DeckIllustrationService.shared
        guard illustration.illustratingDeckUUID == deck.id, illustration.isDeckRun else { return nil }
        return DeckRowProgress(
            fraction: illustration.progress,
            label: illustration.totalCount > 0
                ? "Drawing pictures · \(min(illustration.completedCount + 1, illustration.totalCount)) of \(illustration.totalCount)"
                : "Drawing pictures…"
        )
    }

    var body: some View {
        LibraryDeckRow(facts: facts, progress: progress, courseTint: ClassNotesTile.tint)
    }
}

private struct DeckStatsSheet: View {
    let deck: SavedDeck
    let sortedResults: [QuizResult]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DeckStatsList(cardCount: deck.cards.count, results: sortedResults.map(\.facts))
            .navigationTitle(deck.topic)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let document = DeckTransfer.document(for: deck) {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(
                            item: document,
                            preview: SharePreview(
                                deck.topic,
                                image: Image(systemName: "rectangle.stack.fill")
                            )
                        )
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
