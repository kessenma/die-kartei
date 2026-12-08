@testable import DieKarteiCore
import SwiftUI

/// Üben · Practice (rooms layout, docs/NAVIGATION.md; iOS UebenView.swift): every exercise Android
/// has, grouped by skill, then the goals (Deutschkurs, Beruf) and one row to Grammatik, which has
/// its own tab. Chips jump to a section; each section shows its main tiles and "Alle ›" opens the
/// room. The search field finds any exercise by its German or English name or a word people use
/// for it ("dictation", "homework"), and the learner's own things by title.
///
/// The search is a field at the top of the page rather than `.searchable`: a plain field draws the
/// same on every Android version and keeps the chips under it.
struct UebenView: View {
    /// Re-tapping Üben brings another tab forward (`NavServices.select` on iOS).
    var selectTab: (NavTab) -> Void = { _ in }

    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback
    @State var query = ""
    @FocusState var searchFocused: Bool

    @State var decks = DeckLibrary.shared
    @State var chats = ChatHistory.shared
    @State var phrases = PhraseBook.shared
    @State var stories = StoryLibrary.shared
    @State var songs = SongLibrary.shared
    @State var journal = JournalLibrary.shared
    @State var sheets = SchreibblattShelf.shared
    @State var classNotes = ClassNotesLibrary.shared
    @State var jobs = JobPrepLibrary.shared
    @State var studying: DeckRecord?

    var stores: MeinsSource.Stores {
        MeinsSource.Stores(decks: decks, chats: chats, phrases: phrases, stories: stories, songs: songs,
                           journal: journal, sheets: sheets, classNotes: classNotes, jobs: jobs)
    }

    var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    BiTitle("Üben", "Practice")
                        .id("top")
                    searchField
                    if isSearching {
                        results
                    } else {
                        chips(proxy)
                        ForEach(NavRoom.skills) { room in
                            section(room)
                                .id(room.rawValue)
                        }
                        ziele
                            .id("ziele")
                        grammatikRow
                            .id("grammatik")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .themedScreen()
        }
        .navigationTitle(BilingualLabel.single(de: "Üben", en: "Practice", mode: mode))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Android keyboards have no accessory bar: Done in the title bar while typing.
            if searchFocused {
                ToolbarItem(placement: .confirmationAction) {
                    Button(BilingualLabel.single(de: "Fertig", en: "Done", mode: mode)) { searchFocused = false }
                }
            }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
    }

    // MARK: - Search field

    var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .accessibilityHidden(true)
                .foregroundStyle(.secondary)
            TextField(BilingualLabel.text(de: "Übungen und deine Sachen", en: "Exercises and your things", mode: mode),
                      text: $query)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit(of: SubmitTriggers.text.union(.search)) { searchFocused = false }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .spokenAs(BilingualLabel.text(de: "Suche leeren", en: "Clear search", mode: mode))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .themedCard()
    }

    // MARK: - Browse

    func chips(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NavRoom.skills) { room in
                    chip(BilingualLabel.single(de: room.german, en: room.english, mode: mode)) {
                        withAnimation { proxy.scrollTo(room.rawValue, anchor: .top) }
                    }
                }
                chip(BilingualLabel.single(de: "Ziele", en: "Goals", mode: mode)) {
                    withAnimation { proxy.scrollTo("ziele", anchor: .top) }
                }
            }
            .padding(.vertical, 2)
        }
    }

    func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.secondary.opacity(0.15)))
        }
        .buttonStyle(.plain)
    }

    func section(_ room: NavRoom) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                BiSectionHeader(room.german, room.english)
                Spacer()
                NavigationLink {
                    RoomDestination(room: room)
                } label: {
                    HStack(spacing: 2) {
                        Text(verbatim: BilingualLabel.single(de: "Alle", en: "All", mode: mode))
                        Image(systemName: "chevron.right")
                            .accessibilityHidden(true)
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .accessibilityLabel(Text(verbatim: BilingualLabel.text(de: "Alle in \(room.german)", en: "All in \(room.english)", mode: mode)))
            }
            tileRows(AndroidCatalog.mainFeatures(in: room), tint: room.tint)
        }
    }

    var ziele: some View {
        VStack(alignment: .leading, spacing: 10) {
            BiSectionHeader("Ziele", "Goals")
            tileRows(NavRoom.goals.compactMap { AndroidCatalog.feature($0.rawValue) }, tint: nil)
        }
    }

    /// Two tiles a row, as HStacks: SkipUI's LazyVGrid takes the scrolling over inside a ScrollView.
    func tileRows(_ features: [PracticeFeature], tint: Color?) -> some View {
        let rows = stride(from: 0, to: features.count, by: 2).map { Array(features[$0..<min($0 + 2, features.count)]) }
        return VStack(spacing: 12) {
            ForEach(rows, id: \.first!.id) { row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row) { feature in
                        FeatureLink(feature: feature) {
                            FeatureTile(feature: feature, tint: tint ?? feature.room.tint)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                    if row.count == 1 {
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
            }
        }
    }

    var grammatikRow: some View {
        Button {
            selectTab(.grammatik)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "checklist")
                    .accessibilityHidden(true)
                    .foregroundStyle(.tint)
                BiText("Grammatik", "Grammar")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .accessibilityHidden(true)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .themedCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Results

    @ViewBuilder
    var results: some View {
        let features = FeatureSearch.search(query, in: AndroidCatalog.all)
        let mine = Array(MeinsSource.feed(stores, perKind: 40)
            .filter { FeatureSearch.matches(title: $0.title, query: query) }.prefix(20))
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                BiSectionHeader("Übungen", "Exercises")
                VStack(spacing: 0) {
                    ForEach(features) { feature in
                        FeatureLink(feature: feature) {
                            FeatureRow(feature: feature, tint: feature.room.tint)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .themedCard()
            }
        }
        if !mine.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                BiSectionHeader("Deine Sachen", "Your things")
                VStack(spacing: 0) {
                    ForEach(MeinsRowKey.keyed(mine, "search"), id: \.key) { row in
                        MeinsItemRow(item: row.item, onOpenDeck: openDeck)
                            .buttonStyle(.plain)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 14)
                    }
                }
                .themedCard()
            }
        }
        if features.isEmpty && mine.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .accessibilityHidden(true)
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text(verbatim: BilingualLabel.text(de: "Nichts gefunden", en: "No results", mode: mode))
                    .font(.headline)
                Text(verbatim: "„\(query)“")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        }
    }

    func openDeck(_ item: MeinsFeedItem) {
        guard let id = UUID(uuidString: item.ref.id) else { return }
        studying = decks.decks.first { $0.id == id }
    }
}
