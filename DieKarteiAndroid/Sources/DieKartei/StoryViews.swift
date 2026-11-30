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

/// One story, as iOS's `StoryDetailView` in Lesen mode: the header (level, style, words, best score,
/// the time clock), the text in German or, when it has one, English, the glossary and the words
/// looked up here. Time with the story is logged as iOS logs it (`StoryReadingTimer` →
/// `StoryLibrary.recordReading`). Start Questions opens iOS's quiz (`StoryQuizView`, linked), with
/// written answers graded by the phone's tutor. Vorlesen & mitlesen opens the read-aloud player
/// (`StoryReadAloudView`). Not here yet: Hören mode and Worum geht's?, double-tap lookups and
/// saving words, translating on demand, pictures.
struct StoryDetailView: View {
    let storyID: UUID

    enum StoryLanguage: String, CaseIterable {
        case german = "Deutsch"
        case english = "Englisch"
    }

    @State var library = StoryLibrary.shared
    @State var readingTimer = StoryReadingTimer()
    @State var previousSeconds = 0
    @State var language: StoryLanguage = .german
    /// The story whose questions are open (pushed, as iOS pushes them).
    @State var quizStory: StudyStoryRecord?
    @State var quizRun = UUID()
    /// The full-screen read-aloud player (`StoryReadAloudView`).
    @State var showReadAloud = false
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
        }
        .onDisappear { flushReading() }
        .onChange(of: scenePhase) { _, phase in
            // Flush rather than merely pause on the way out, as iOS does: a stopped app can be
            // killed without another chance to save.
            if phase == .active { readingTimer.start() } else { flushReading() }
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

            if story.englishText?.isEmpty == false {
                Section {
                    Picker("Language", selection: $language) {
                        ForEach(StoryLanguage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
            }

            Section {
                let text = language == .english ? (story.englishText ?? "") : story.storyText
                VStack(alignment: .leading, spacing: 14) {
                    if language == .german {
                        readAloudButton(story)
                    }
                    ForEach(Self.paragraphs(text), id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("Geschichte").themedSectionHeader()
            } footer: {
                if language == .english {
                    Text("The English is a check after reading.")
                }
            }
            .themedListRow()

            StoryGlossarySection(entries: story.glossary)
            StoryLookupSection(entries: story.lookups) { offsets in
                var updated = story
                var entries = story.lookups
                for index in offsets.sorted(by: >) where index < entries.count {
                    entries.remove(at: index)
                }
                updated.setLookups(entries)
                library.save(updated)
            }
            StoryQuestionsSection(count: story.questions.count, isListening: false,
                                  background: theme(story).linear) {
                quizRun = UUID()
                quizStory = story
            }
        }
        .navigationDestination(isPresented: Binding(get: { quizStory != nil }, set: { if !$0 { quizStory = nil } })) {
            if let quizStory {
                // Keyed per run: Skip keeps a pushed view's state between pushes.
                StoryQuizView(host: AndroidStoryQuizHost(story: quizStory))
                    .id(quizRun)
            }
        }
        .fullScreenCover(isPresented: $showReadAloud) {
            StoryReadAloudView(title: story.title, text: story.storyText, accent: theme(story).accent)
        }
        .themedListScreen()
        .navigationTitle(story.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Opens the full-screen read-aloud player (iOS's: follow-along highlight, auto-scroll, controls).
    func readAloudButton(_ story: StudyStoryRecord) -> some View {
        Button {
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

    /// iOS's `flushReading`: the stretch is logged once; one too short to keep goes back to the
    /// timer to join the next.
    func flushReading() {
        let seconds = readingTimer.take()
        guard let story = library.story(storyID) else { return }
        if library.recordReading(story: story, seconds: seconds, wasListening: false, lookups: 0, wordsSaved: 0) != nil {
            previousSeconds += seconds
        } else {
            readingTimer.giveBack(seconds)
        }
    }
}
