//
//  ActivityCategoryView.swift
//  german-ai-flashcards
//
//  The spoke half of the Home hub. `HomeHubView`'s "All Activities" mode used to be one long
//  scrolling list of every tool grouped under six section headers — the tester's "too long a scroll".
//  Those six headers are now six tiles, and each tile pushes here: one category, its tools, nothing
//  else. The rows themselves are unchanged, just moved down a level.
//
//  Only categories holding more than one tool get this page. Speaking, Listening, and Batch hold
//  exactly one each, and a list of one is a tap in the way — their tiles push the tool itself.
//  Grammar does the same: its tile pushes the Grammar hub, which already holds every grammar tool.
//  `ActivityCategoryDestination` is the one place that decides which of the two a tile gets.
//
//  Card-producing launchers still route into the shared flashcard player via `ActivityRouter`;
//  reading tools are still pushed directly.
//

import SwiftUI
import SwiftData

// `ActivityCategory`, `ActivityRow` and `ActivityCategoryTile` are in ActivityCategoryTile.swift
// (shared with Android).

// MARK: - Destination

/// What a hub tile pushes to.
///
/// Vocabulary and Reading hold several tools each, so their tiles push the category page below — a
/// screen worth landing on. Speaking, Listening, and Batch hold exactly one tool, so their tiles
/// push that tool straight away rather than a page offering a single row. Grammar pushes its hub
/// directly for the same reason: the hub is already the page of grammar tools. Keeping the choice
/// here means `HomeHubView` builds every tile the same way.
///
/// The `.grammar` arm looks unused on iPhone and is not: Grammatik has a tab of its own there, so
/// `HomeHubView`'s tile raises that tab instead of pushing. This arm is how the **Mac sidebar**
/// reaches the hub (`MacSidebarShell.destinationView` resolves `MacDestination.grammar` through
/// `destination.category`), so deleting it breaks the Mac.
struct ActivityCategoryDestination: View {
    let category: ActivityCategory
    @Bindable var coordinator: GenerationCoordinator
    /// Forwarded to the Create screen, which lives under Vocabulary.
    var onGenerationComplete: () -> Void

    var body: some View {
        switch category {
        case .vocabulary, .reading, .spiele:
            ActivityCategoryView(
                category: category,
                coordinator: coordinator,
                onGenerationComplete: onGenerationComplete
            )
        case .grammar:
            GrammarHubView(
                modelManager: coordinator.modelManager,
                mlxService: coordinator.mlxService
            )
        case .speaking:
            ConversationListView(
                modelManager: coordinator.modelManager,
                mlxService: coordinator.mlxService
            )
        case .listening:
            PhraseLibraryView(
                modelManager: coordinator.modelManager,
                mlxService: coordinator.mlxService
            )
        case .batch:
            BatchQueueView(coordinator: coordinator)
        }
    }
}

// MARK: - Category page

struct ActivityCategoryView: View {
    let category: ActivityCategory
    @Bindable var coordinator: GenerationCoordinator
    /// Forwarded to the Create screen, which is the one tool here that produces cards inline.
    var onGenerationComplete: () -> Void

    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    /// Vocabulary ▸ Flashcards from a document.
    @State private var showDocumentDeck = false

    private var deckStore: DeckStore { DeckStore(modelContext: modelContext) }

    var body: some View {
        List {
            Section {
                rows
            } footer: {
                Text(category.subtitle).font(.caption2)
            }
            .themedListRow()
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .sheet(isPresented: $showDocumentDeck) {
            DocumentDeckImportView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService) { deck in
                // Let the sheet finish dismissing before the player covers the screen.
                DispatchQueue.main.async {
                    router.launch(.cardDeck(deckStore.session(for: deck, style: coordinator.modelManager.flashcardStyle)))
                }
            }
        }
    }

    // MARK: Rows (moved verbatim from HomeHubView's old sections)

    @ViewBuilder
    private var rows: some View {
        switch category {
        case .vocabulary:
            NavigationLink {
                HomeView(service: coordinator, onGenerationComplete: onGenerationComplete)
            } label: {
                ActivityRow("Generate Flashcards", "Create AI vocabulary on any topic", "sparkles")
            }
            Button {
                showDocumentDeck = true
            } label: {
                ActivityRow("Flashcards from a Document", "A vocab sheet, a handout, a story: paired or highlighted", "doc.plaintext")
            }
            .buttonStyle(.plain)
            NavigationLink {
                WortschatzHubView(coordinator: coordinator)
            } label: {
                ActivityRow("Wortschatz · Goethe", "A1–B1 word lists · due today · your word box", "archivebox")
            }
            NavigationLink {
                MatchingDeckPickerView(modelManager: coordinator.modelManager)
            } label: {
                ActivityRow("Card Matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
            }

        case .reading:
            NavigationLink {
                StoryListView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
            } label: {
                ActivityRow("Read a Short Story", "The AI writes at your level, then quizzes you", "book.pages")
            }
            NavigationLink {
                PaperListView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
            } label: {
                ActivityRow("Study a Paper or Link", "Import a PDF or web page to study", "doc.text.magnifyingglass")
            }
            NavigationLink {
                PhotoScanListView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
            } label: {
                ActivityRow("Scan a Photo", "Extract German text from an image", "camera.viewfinder")
            }

        case .spiele:
            NavigationLink {
                HangmanSetupView(modelManager: coordinator.modelManager)
            } label: {
                ActivityRow("Galgenmännchen", "Guess the word letter by letter", "figure.stand")
            }
            NavigationLink {
                VocabGameSetupView(kind: .popper)
            } label: {
                ActivityRow("Popper", SpielKind.popper.blurb, SpielKind.popper.symbol)
            }
            NavigationLink {
                VocabGameSetupView(kind: .runner)
            } label: {
                ActivityRow("Runner", SpielKind.runner.blurb, SpielKind.runner.symbol)
            }
            // Matching and Der · Die · Das keep their homes under Vocabulary and in the Grammatik
            // hub; the room links them so "Spiele" is the whole set rather than only the new ones.
            NavigationLink {
                MatchingDeckPickerView(modelManager: coordinator.modelManager)
            } label: {
                ActivityRow("Card Matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
            }
            NavigationLink {
                ArticleGameSetupView(modelManager: coordinator.modelManager,
                                     mlxService: coordinator.mlxService)
            } label: {
                ActivityRow("Der · Die · Das", "Every noun's gender, timed", "textformat.abc")
            }

        // One tool apiece (Grammar: its own hub), so their tiles push it directly
        // (`ActivityCategoryDestination`) and this page is never built for them.
        case .grammar, .speaking, .listening, .batch:
            EmptyView()
        }
    }
}

// MARK: - Previews

@MainActor
private func categoryPreview(_ theme: AppTheme) -> some View {
    NavigationStack {
        ActivityCategoryView(
            category: .vocabulary,
            coordinator: GenerationCoordinator(modelManager: MLXModelManager()),
            onGenerationComplete: {}
        )
    }
    .environment(ActivityRouter())
    .environment(\.appTheme, theme)
    .inMemoryModelContainer(for: [SavedDeck.self, StudyDay.self])
}

#Preview("Category · System")   { categoryPreview(.klar) }
#Preview("Category · Notebook") { categoryPreview(.kritzel) }
#Preview("Category · Bauhaus")  { categoryPreview(.grundform) }
