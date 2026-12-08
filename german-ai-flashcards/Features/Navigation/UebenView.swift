//
//  UebenView.swift
//  german-ai-flashcards
//
//  Üben · Practice (rooms layout, docs/NAVIGATION.md): every exercise, grouped by skill, then the
//  goals (Deutschkurs, Beruf) and one row to Grammatik, which has its own tab. Chips jump to a
//  section; each section shows its main tiles and "Alle ›" opens the room. Search finds any
//  exercise by its German or English name or a word people use for it ("dictation", "homework"),
//  and the learner's own things by title.
//

import SwiftUI
import SwiftData

struct UebenView: View {
    /// `-nav.debugSearch <text>`: start with this in the search field.
    var initialQuery: String = ""
    /// `-nav.debugUebenSection <room>`: start scrolled to this section.
    var initialSection: NavRoom? = nil
    /// `-nav.debugRoom <room>`: start with that room pushed.
    var initialRoom: NavRoom? = nil

    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    @State private var query = ""
    @State private var searching = false
    @State private var ownItems: [MeinsFeedItem] = []
    @State private var didStart = false
    @State private var pushedRoom: NavRoom?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        Group {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                browse
            } else {
                results
            }
        }
        .modifier(BiLargeTitle(de: "Üben", en: "Practice"))
        .searchable(text: $query, isPresented: $searching,
                    prompt: Text(BilingualLabel.text(de: "Übungen und deine Sachen", en: "Exercises and your things", mode: mode)))
        .navigationDestination(item: $pushedRoom) { room in
            RoomDestination(room: room)
        }
        .onChange(of: query) {
            if ownItems.isEmpty, !query.isEmpty { ownItems = MeinsStore.feed(in: modelContext, perKind: 40) }
        }
        .onChange(of: searching) { _, isOn in
            if isOn { ownItems = MeinsStore.feed(in: modelContext, perKind: 40) }
        }
        .task {
            guard !didStart else { return }
            didStart = true
            if let initialRoom {
                try? await Task.sleep(for: .seconds(0.4))
                pushedRoom = initialRoom
            }
            if !initialQuery.isEmpty {
                ownItems = MeinsStore.feed(in: modelContext, perKind: 40)
                query = initialQuery
                searching = true
            }
        }
    }

    // MARK: - Browse

    private var browse: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    chips(proxy)

                    ForEach(NavRoom.skills) { room in
                        section(room)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        BiSectionHeader("Ziele", "Goals")
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(NavRoom.goals) { room in
                                if let feature = FeatureCatalog.feature(room.rawValue) {
                                    FeatureLink(feature: feature) { FeatureTile(feature: feature, tint: room.tint) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .id("ziele")

                    grammatikRow
                        .id("grammatik")
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .themedScreen()
            .task {
                if let initialSection {
                    try? await Task.sleep(for: .seconds(0.6))
                    proxy.scrollTo(initialSection.rawValue, anchor: .top)
                }
            }
        }
    }

    private func chips(_ proxy: ScrollViewProxy) -> some View {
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

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color(.secondarySystemGroupedBackground)))
        }
        .buttonStyle(.plain)
    }

    private func section(_ room: NavRoom) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                BiSectionHeader(room.german, room.english)
                Spacer()
                NavigationLink {
                    RoomDestination(room: room)
                } label: {
                    HStack(spacing: 2) {
                        Text(verbatim: BilingualLabel.single(de: "Alle", en: "All", mode: mode))
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    }
                    .font(.subheadline)
                }
                .accessibilityLabel(String.bi("Alle in \(room.german)", "All in \(room.english)"))
            }
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(FeatureCatalog.mainFeatures(in: room)) { feature in
                    FeatureLink(feature: feature) { FeatureTile(feature: feature, tint: room.tint) }
                        .buttonStyle(.plain)
                }
            }
        }
        .id(room.rawValue)
    }

    private var grammatikRow: some View {
        Button {
            services?.select(.grammatik)
        } label: {
            HStack {
                Label { BiText("Grammatik", "Grammar") } icon: { Image(systemName: "checklist") }
                    .font(.body.weight(.medium))
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: theme.innerRadius(14), style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Search

    private var results: some View {
        let features = FeatureSearch.search(query)
        let mine = ownItems.filter { FeatureSearch.matches(title: $0.title, query: query) }.prefix(20)
        return List {
            if !features.isEmpty {
                Section {
                    ForEach(features) { feature in
                        FeatureLink(feature: feature) { FeatureRow(feature: feature, tint: feature.room.tint) }
                    }
                } header: {
                    BiSectionHeader("Übungen", "Exercises")
                }
                .themedListRow()
            }
            if !mine.isEmpty {
                Section {
                    ForEach(Array(mine)) { item in
                        MeinsItemRow(item: item, isPinned: false, onTogglePin: nil)
                    }
                } header: {
                    BiSectionHeader("Deine Sachen", "Your things")
                }
                .themedListRow()
            }
            if features.isEmpty && mine.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .themedListScreen()
    }
}
