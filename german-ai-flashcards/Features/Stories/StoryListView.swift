import SwiftUI
import SwiftData

/// Browse AI-written short stories and start a new one. Reached from Home ▸ Reading and
/// Library ▸ Reading.
struct StoryListView: View {
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    @Query(sort: \StudyStory.createdAt, order: .reverse) private var allStories: [StudyStory]
    @Query private var readingSessions: [StoryReadingSession]
    /// Handouts brought over from these stories, to say which course each went to.
    @Query private var handouts: [ClassMaterial]
    @Environment(\.modelContext) private var modelContext

    @State private var filter = StoryListFilter()

    /// `storyID → seconds read`, so each row can show how much time it has actually taken.
    /// One query for the whole list beats a fetch per row.
    private var secondsByStory: [UUID: Int] {
        StoryReadingTotals.secondsByStory(readingSessions)
    }

    /// Stories that finished generating; stopped/failed runs are deleted by the setup screen,
    /// and anything orphaned mid-generation stays hidden here.
    private var stories: [StudyStory] { allStories.filter(\.generationComplete) }

    /// The rows actually shown. `stories` stays the denominator — which pills the bar offers, and
    /// the "n of m" count — so the filters describe the whole library, not the current cut of it.
    private var visibleStories: [StudyStory] {
        filter.isActive ? stories.filter(filter.matches) : stories
    }

    private var presentLevels: [CEFRLevel] {
        let present = Set(stories.map(\.level))
        return CEFRLevel.allCases.filter(present.contains)
    }

    private var presentGenres: [StoryGenre] {
        let present = Set(stories.map(\.genre))
        return StoryGenre.allCases.filter(present.contains)
    }

    private var anyPictures: Bool { stories.contains { $0.coverImage != nil } }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    StorySetupView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    Label("New Story", systemImage: "plus.circle.fill")
                        .font(.headline)
                }
            } footer: {
                Text("The German Tutor writes a short story at your level, then quizzes you on it — like the Lesen and Hören parts of the Goethe exams.")
            }
            .themedListRow()

            // One story can't be filtered into anything but itself.
            if stories.count > 1 {
                filterSection
            }

            if !stories.isEmpty {
                storiesSection
            }
        }
        .themedListScreen()
        .biNavigationTitle("Geschichten", "Stories")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    private var filterSection: some View {
        Section {
            StoryFilterBar(
                filter: $filter,
                levels: presentLevels,
                genres: presentGenres,
                hasPictures: anyPictures
            )
            // The pills are their own chrome — a row card behind them would box in a strip that is
            // meant to scroll past the section's edges.
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } header: {
            HStack {
                Text("Filter").themedSectionHeader()
                Spacer()
                if filter.isActive {
                    Button("Clear") {
                        withAnimation(.snappy(duration: 0.25)) { filter = StoryListFilter() }
                    }
                    .font(.caption.weight(.semibold))
                    .textCase(nil)          // grouped headers uppercase their text; a button isn't a header
                }
            }
        }
    }

    @ViewBuilder
    private var storiesSection: some View {
        if visibleStories.isEmpty {
            Section {
                ContentUnavailableView {
                    Label("No stories match", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("Nothing in your library fits these filters yet.")
                } actions: {
                    Button("Clear filters") {
                        withAnimation(.snappy(duration: 0.25)) { filter = StoryListFilter() }
                    }
                }
            }
            .themedListRow()
        } else {
            let onCourses = ClassMaterialOrigins.courseNames(handouts)
            Section {
                ForEach(visibleStories, id: \.id) { story in
                    NavigationLink {
                        StoryDetailView(story: story, modelManager: modelManager, mlxService: mlxService)
                    } label: {
                        StoryRow(story: story, secondsRead: secondsByStory[story.id] ?? 0, courses: onCourses[story.id])
                    }
                }
                .onDelete(perform: delete)
            } header: {
                HStack {
                    Text("Your Stories").themedSectionHeader()
                    Spacer()
                    if filter.isActive {
                        Text("\(visibleStories.count) of \(stories.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .themedListRow()
        }
    }

    // MARK: - Delete

    /// Offsets come from the rows on screen, so they index the filtered list — resolving them
    /// against `stories` would delete a different story whenever a filter is on.
    private func delete(at offsets: IndexSet) {
        let shown = visibleStories
        for story in offsets.compactMap({ $0 < shown.count ? shown[$0] : nil }) {
            StoryImageStore.deleteImages(for: story.id)
            modelContext.delete(story)
        }
        try? modelContext.save()
    }
}

// The row is `StoryRow` (StoryRows.swift, shared with Android).

// MARK: - Preview

#Preview("Short stories · 4 themes") {
    let container = try! ModelContainer(
        for: StudyStory.self, StoryReadingSession.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )
    // Enough spread that every filter has something to bite on. The picture files don't exist in a
    // preview, so illustrated rows show the placeholder — which is the row height that matters.
    let samples: [(String, CEFRLevel, StoryGenre, Int?, Bool)] = [
        ("Der verlorene Schlüssel", .a2, .krimi, 80, true),
        ("Ein Tag im Park", .a1, .alltag, nil, true),
        ("Die Reise zum Mars", .b2, .scifi, 100, false),
        ("Der Fuchs und die Krähe", .b1, .fabel, nil, false),
    ]
    for (title, level, genre, score, illustrated) in samples {
        let story = StudyStory(topic: title, level: level, genre: genre)
        story.title = title
        story.storyText = Array(repeating: "Wort", count: 140).joined(separator: " ")
        story.generationComplete = true
        story.bestScore = score
        if illustrated {
            story.setImages([
                StoryImageRecord(fileName: "00.png", prompt: "", paragraphAnchorIndex: nil)
            ])
        }
        container.mainContext.insert(story)
    }

    return ForEach(AppTheme.allCases) { theme in
        NavigationStack {
            StoryListView(modelManager: MLXModelManager(), mlxService: MLXGenerationService())
        }
        .environment(\.appTheme, theme)
        .modelContainer(container)
    }
}
