@testable import DieKarteiCore
import SwiftUI
import GermanVoice

/// The Library tab (iOS `UnifiedLibraryView`): what the learner has made, to browse, under iOS's
/// segments: Decks, Chats, Reading and Phrases. Reading holds Short Stories only so far (iOS's
/// papers, scans, job postings and handouts aren't on Android yet). The Goethe word lists live under Home ▸ Vocabulary, as
/// on iOS. The rows are iOS's own views (`LibraryDeckRow`, `ConversationRowContent`,
/// `ConversationFilterBar`, shared), fed from Android's stores.
struct LibraryView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case decks = "Decks"
        case chats = "Chats"
        case reading = "Reading"
        case phrases = "Phrases"
        var id: String { rawValue }
    }

    @State var segment: Segment = .decks

    var body: some View {
        Group {
            switch segment {
            case .decks:
                LibraryDecksList(segment: $segment)
            case .chats:
                LibraryChatsList(segment: $segment)
            case .reading:
                LibraryReadingList(segment: $segment)
            case .phrases:
                PhraseLibraryView(segment: $segment)
            }
        }
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The Library's segments. iOS puts them in the navigation bar in place of the title; a phone's
/// top bar here also holds the segment's own buttons (Phrases has two), and a segmented picker
/// only draws inside a list here, so each segment's list starts with it (as Home's picker does).
struct LibrarySegmentPicker: View {
    @Binding var segment: LibraryView.Segment

    var body: some View {
        Section {
            Picker("Section", selection: $segment) {
                ForEach(LibraryView.Segment.allCases) { Text($0.rawValue).tag($0) }
            }
            // A menu at font size 150 % and up, where the segments broke "Deck s", "Read ing".
            .segmentedOrMenuPicker()
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
}

// MARK: - Reading

/// Library ▸ Reading, as iOS's: what there is to read. Short Stories and Songs on Android so far.
struct LibraryReadingList: View {
    @Binding var segment: LibraryView.Segment

    var body: some View {
        List {
            LibrarySegmentPicker(segment: $segment)
            Section {
                NavigationLink {
                    StoryListView()
                } label: {
                    Label("Short Stories", decorativeSystemImage: "book.pages")
                }
                NavigationLink {
                    SongListView()
                } label: {
                    Label("Songs", decorativeSystemImage: "music.note.list")
                }
            } footer: {
                Text("AI-written stories at your level, and the songs you read along with. Open one to read it, study its words, and more.")
            }
            .themedListRow()
        }
        .themedListScreen()
    }
}

// MARK: - Decks

/// Library ▸ Decks: the learner's own decks in iOS's rows. Tap to study (in the card style from
/// Settings, as iOS), ⓘ or a long press for past sessions; swipe right to share (or for the
/// sessions), left to delete. Decks arrive as
/// `.kartei` files (Import deck, or another app's open-with) or from the phrase library.
struct LibraryDecksList: View {
    /// Set when shown as the Library's Decks segment; nil in the rooms layout (Üben ▸ Karten,
    /// Meins ▸ Decks), where the list stands alone.
    var segment: Binding<LibraryView.Segment>? = nil
    @State var library = DeckLibrary.shared
    @State var studying: DeckRecord?
    @State var statsFor: DeckRecord?

    var body: some View {
        List {
            if let segment {
                LibrarySegmentPicker(segment: segment)
            }
            if library.decks.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No Saved Decks",
                        systemImage: "tray",
                        description: Text("Import a deck shared from Die Kartei, or make one from your phrases, and it will be saved here.")
                    )
                }
                .themedListRow()
            } else {
                DeckIconLegend()
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                ForEach(library.decks, id: \.id) { deck in
                    deckRow(deck)
                }
            }
            Section {
                Button {
                    if !DeckFiles.shared.pick() { library.problem = "Files can't be opened here." }
                } label: {
                    Label("Import deck", decorativeSystemImage: "tray.and.arrow.down")
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .onAppear { library.reload() }
        // Full screen, as iOS's activity cover.
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .sheet(item: $statsFor) { deck in
            NavigationStack { DeckStatsSheet(deck: deck) }
        }
    }

    func deckRow(_ deck: DeckRecord) -> some View {
        let results = library.results(of: deck)
        let facts = deck.rowFacts(cardCount: library.cards(of: deck).count, latest: results.first)
        return HStack(spacing: 0) {
            Button { studying = deck } label: {
                LibraryDeckRow(facts: facts)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)

            DeckRowTrailing(hasResults: !results.isEmpty) { statsFor = deck }
        }
        .themedListRow()
        // Long press: the deck's stats (as iOS).
        .contextMenu {
            if !results.isEmpty {
                Button { statsFor = deck } label: {
                    Label("Stats", decorativeSystemImage: "info.circle")
                }
            }
        }
        // As iOS: Share on the leading edge, so the trailing swipe stays Delete; Stats after it.
        .swipeActions(edge: .leading) {
            Button { library.share(deck) } label: {
                Label("Share", decorativeSystemImage: "square.and.arrow.up")
            }
            .tint(.blue)
            if !results.isEmpty {
                Button { statsFor = deck } label: {
                    Label("Stats", decorativeSystemImage: "info.circle")
                }
                .tint(.indigo)
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { library.delete(deck) } label: {
                Label("Delete", decorativeSystemImage: "trash")
            }
        }
    }
}

/// A deck's past sessions (iOS `DeckStatsSheet`: the shared `DeckStatsList`, Share and Done).
struct DeckStatsSheet: View {
    let deck: DeckRecord
    @Environment(\.dismiss) var dismiss

    var body: some View {
        DeckStatsList(cardCount: DeckLibrary.shared.cards(of: deck).count,
                      results: DeckLibrary.shared.results(of: deck).map(\.facts))
            .navigationTitle(deck.topic)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { DeckLibrary.shared.share(deck) } label: {
                        Image(systemName: "square.and.arrow.up").spokenAs("Share")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
    }
}

// MARK: - Chats

/// The Speaking page (iOS's `ConversationListView` from Home ▸ Speaking or Up Next's chat row).
struct ConversationPracticeView: View {
    var body: some View {
        LibraryChatsList()
            .navigationTitle("Conversation Practice")
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// iOS's `ConversationListView`: Library ▸ Chats (in the Library's segments), or the Speaking
/// page, "Conversation Practice", which adds New Conversation, the phrase library and the intro on
/// top. Then the filter pills and the saved conversations; tap to reopen, swipe for Delete and the
/// Report.
struct LibraryChatsList: View {
    /// Set when shown as the Library's Chats segment; nil on the Speaking page.
    var segment: Binding<LibraryView.Segment>? = nil
    @State var history = ChatHistory.shared
    @State var filter = ConversationListFilter()
    @State var report: ChatConversationRecord?
    @State var opened: ChatConversationRecord?
    @State var creating = false

    var showsCreateActions: Bool { segment == nil }
    var visibleChats: [ChatConversationRecord] { history.chats.filter { filter.matches($0) } }

    var body: some View {
        List {
            if let segment {
                LibrarySegmentPicker(segment: segment)
            }
            if showsCreateActions {
                Section {
                    Button {
                        creating = true
                    } label: {
                        Label("New Conversation", decorativeSystemImage: "plus.bubble.fill")
                            .font(.body.weight(.medium))
                    }
                    NavigationLink {
                        PhraseLibraryView()
                    } label: {
                        Label("Phrase library", decorativeSystemImage: "ear.badge.waveform")
                    }
                } footer: {
                    Text("Have a German conversation with the on-device AI — out loud, or typed when you'd rather stay quiet. Pick a topic, deck, or scenario, choose a grammar focus, and go: it corrects you as you do.")
                        .font(.caption2)
                }
                .themedListRow()
            }
            // As iOS: one conversation can't be filtered into anything but itself.
            if history.chats.count > 1 {
                filterSection
            }
            if history.chats.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No conversations yet",
                        systemImage: "bubble.left.and.text.bubble.right",
                        description: Text(showsCreateActions
                                          ? "Tap “New Conversation” to start talking — or typing."
                                          : "Start one from Home ▸ Gespräch, out loud or typed.")
                    )
                }
                .themedListRow()
            } else if visibleChats.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No conversations match",
                        systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("Nothing in your library fits these filters yet.")
                    )
                    Button("Clear filters") { filter = ConversationListFilter() }
                        .frame(maxWidth: .infinity)
                }
                .themedListRow()
            } else {
                Section {
                    ForEach(visibleChats, id: \.id) { chat in
                        Button { opened = chat } label: {
                            ConversationRowContent(facts: history.rows[chat.id] ?? chat.rowFacts())
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { history.delete(chat.id) } label: {
                                Label("Delete", decorativeSystemImage: "trash")
                            }
                            if chat.summary != nil {
                                Button { report = chat } label: {
                                    Label("Report", decorativeSystemImage: "doc.text.magnifyingglass")
                                }
                                .tint(.indigo)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Saved conversations").themedSectionHeader()
                        Spacer()
                        if filter.isActive {
                            Text("\(visibleChats.count) of \(history.chats.count)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        // The rows' facts read each chat's messages for the hint and translation counts, as
        // iOS's rows do; `ChatHistory` keeps them current as chats save, so a visit just closed
        // doesn't wait for this list's next onAppear (the chat's last save can come after it).
        .onAppear { history.reloadRows() }
        .navigationDestination(isPresented: Binding(get: { opened != nil }, set: { if !$0 { opened = nil } })) {
            if let opened { GespraechView(resume: opened) }
        }
        .navigationDestination(isPresented: $creating) {
            GespraechView()
        }
        .toolbar {
            if showsCreateActions {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { creating = true } label: {
                        Image(systemName: "plus").spokenAs("New Conversation")
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            // iOS's report (shared `ConversationSummaryView`), with its deck builder.
            if let report, let summary = try? report.summary?.decoded(as: ConversationSummary.self),
               let facts = history.reportFacts(report.id) {
                ConversationSummaryView(conversation: facts, summary: summary,
                                        deckBuilder: ReviewDeckDestination(conversation: facts),
                                        onDone: { self.report = nil })
            }
        }
    }

    /// iOS's pill strips (the shared `ConversationFilterBar`): the types the library holds, then
    /// the employers among its interviews.
    var filterSection: some View {
        Section {
            ConversationFilterBar(filter: $filter,
                                  modes: ConversationListFilter.presentModes(history.chats),
                                  companies: ConversationListFilter.presentCompanies(history.chats))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        } header: {
            HStack {
                Text("Filter").themedSectionHeader()
                Spacer()
                if filter.isActive {
                    Button("Clear") { filter = ConversationListFilter() }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderless)
                }
            }
        }
    }
}
