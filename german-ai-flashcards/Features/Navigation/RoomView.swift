//
//  RoomView.swift
//  german-ai-flashcards
//
//  A skill room in the rooms layout (docs/NAVIGATION.md ▸ Rooms). One layout for every room:
//  Starten (what you can do here, from FeatureCatalog), Weiter (pick up the newest thing),
//  Deine … (your own things in this room, "Alle ›" to the Meins list), Mehr (progress and the
//  rest). The screens behind every row already exist; this page only gives each one a door.
//

import SwiftUI
import SwiftData

struct RoomView: View {
    let room: NavRoom

    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(ActivityRouter.self) private var router

    @State private var yours: [MeinsFeedItem] = []
    @State private var resume: SavedDeck?
    /// The thing to continue and, for readers, the spot in it.
    @State private var weiter: (item: MeinsFeedItem, point: ResumePoint?)?
    #if DEBUG
    @State private var debugWeiterOpen = false
    #endif

    var body: some View {
        List {
            Section {
                BiTitle(room.german, room.english)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }

            Section {
                ForEach(FeatureCatalog.features(in: room)) { feature in
                    FeatureLink(feature: feature) {
                        FeatureRow(feature: feature, tint: room.tint)
                    }
                }
            } header: {
                BiSectionHeader("Starten", "Start")
            }
            .themedListRow()

            weiterSection

            if !yoursRest.isEmpty {
                Section {
                    ForEach(yoursRest) { item in
                        MeinsItemRow(item: item, isPinned: false, onTogglePin: nil)
                    }
                    if let kind = yoursKind {
                        NavigationLink {
                            KindDestination(kind: kind)
                        } label: {
                            BiText("Alle anzeigen", "Show all").foregroundStyle(.tint)
                        }
                    }
                } header: {
                    BiSectionHeader(room.yoursGerman, room.yoursEnglish)
                }
                .themedListRow()
            }

            mehrSection
        }
        .themedListScreen()
        .navigationTitle(room.german)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        #if DEBUG
        // `-nav.debugOpenWeiter 1`: the Weiter row opens by itself (the simulator can't tap).
        .navigationDestination(isPresented: $debugWeiterOpen) {
            if let weiter {
                MeinsItemDestination(ref: weiter.item.ref).environment(\.resumeTarget, weiter.point)
            }
        }
        .startsOnce(UserDefaults.standard.bool(forKey: "nav.debugOpenWeiter")) {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                debugWeiterOpen = weiter != nil
            }
        }
        #endif
    }

    // MARK: - Weiter

    /// Weiter (open question 8): the exact spot. Wortschatz resumes its paused deck at the card
    /// it stopped on; the reading rooms open the thing the learner left last at the place they
    /// left it (`ResumePoint`); Sprechen opens the newest chat itself at its newest message.
    /// Nothing left yet: the room's newest thing, as before.
    @ViewBuilder
    private var weiterSection: some View {
        if let resume {
            Section {
                Button {
                    if let session = DeckStore(modelContext: modelContext).resumeSession(for: resume) {
                        router.launch(.cardDeck(session))
                    }
                } label: {
                    weiterLabel(title: resume.topic, symbol: "play.circle.fill",
                                caption: pausedCardCaption(resume))
                }
                .buttonStyle(.plain)
            } header: {
                BiSectionHeader("Weiter", "Continue")
            }
            .themedListRow()
        } else if let weiter {
            Section {
                NavigationLink {
                    MeinsItemDestination(ref: weiter.item.ref)
                        .environment(\.resumeTarget, weiter.point)
                } label: {
                    weiterLabel(title: weiter.item.title, symbol: weiter.item.ref.kind.systemImage,
                                caption: weiter.point.map { BilingualLabel.text(de: "Weiter \($0.caption().de)", en: "Continue \($0.caption().en)") }
                                    ?? BilingualLabel.text(de: "Weiter bei der letzten Nachricht", en: "Continue at the last message"))
                }
            } header: {
                BiSectionHeader("Weiter", "Continue")
            }
            .themedListRow()
        } else if let newest = yours.first, room != .wortschatz {
            Section {
                MeinsItemRow(item: newest, isPinned: false, onTogglePin: nil)
            } header: {
                BiSectionHeader("Weiter", "Continue")
            }
            .themedListRow()
        }
    }

    private func weiterLabel(title: String, symbol: String, caption: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(1)
                Text(verbatim: caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(room.tint)
        }
    }

    /// "Paused at card 12 of 30" from the deck's saved session.
    private func pausedCardCaption(_ deck: SavedDeck) -> String {
        if let data = deck.pausedProgressData,
           let progress = try? JSONDecoder().decode(DeckSessionProgress.self, from: data) {
            let card = (progress.cardPosition ?? progress.cardIndex) + 1
            return BilingualLabel.text(de: "Pausiert bei Karte \(card)", en: "Paused at card \(card)")
        }
        return BilingualLabel.text(de: "Pausiert", en: "Paused, pick up where you stopped")
    }

    // MARK: - Mehr

    @ViewBuilder
    private var mehrSection: some View {
        if let s = services {
            switch room {
            case .lesen:
                Section {
                    NavigationLink {
                        StoryProgressView()
                    } label: {
                        Label { BiText("Lesefortschritt", "Reading progress") } icon: { Image(systemName: "chart.bar.xaxis") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .hoeren:
                Section {
                    NavigationLink {
                        HoerenStatsView()
                    } label: {
                        Label { BiText("Statistik", "What you hear well") } icon: { Image(systemName: "chart.bar") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .sprechen:
                Section {
                    NavigationLink {
                        CoachNotesView(modelManager: s.modelManager)
                    } label: {
                        Label { BiText("Notizen des Coachs", "Coach's notes") } icon: { Image(systemName: "note.text") }
                    }
                    NavigationLink {
                        ConversationQualityView()
                    } label: {
                        Label { BiText("Gespräche", "How your chats went") } icon: { Image(systemName: "chart.line.uptrend.xyaxis") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .schreiben:
                Section {
                    NavigationLink {
                        JournalTimelineView(modelManager: s.modelManager, mlxService: s.mlxService)
                    } label: {
                        Label { BiText("Alle Einträge", "Every entry") } icon: { Image(systemName: "calendar") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .wortschatz:
                Section {
                    NavigationLink {
                        MatchingDeckPickerView(modelManager: s.modelManager)
                    } label: {
                        Label { BiText("Karten-Paare", "Card matching") } icon: { Image(systemName: "square.grid.2x2.fill") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .spiele, .deutschkurs, .beruf:
                EmptyView()
            }
        }
    }

    // MARK: - Data

    /// "Deine …" without the item Weiter already shows.
    private var yoursRest: [MeinsFeedItem] {
        if let weiter { return yours.filter { $0.id != weiter.item.id } }
        return resume == nil && room != .wortschatz ? Array(yours.dropFirst()) : yours
    }

    /// The Meins kind behind "Deine …".
    private var yoursKind: MeinsKind? {
        switch room {
        case .wortschatz: .decks
        case .lesen: .geschichten
        case .hoeren: .lieder
        case .sprechen: .gespraeche
        case .schreiben: .tagebuch
        case .spiele, .deutschkurs, .beruf: nil
        }
    }

    private var yoursKinds: Set<MeinsKind> {
        switch room {
        case .wortschatz: [.decks]
        case .lesen: [.geschichten, .texte]
        case .hoeren: [.lieder]
        case .sprechen: [.gespraeche]
        case .schreiben: [.tagebuch, .schreibblaetter]
        case .spiele, .deutschkurs, .beruf: []
        }
    }

    private func load() {
        let kinds = yoursKinds
        yours = kinds.isEmpty ? [] : Array(MeinsStore.feed(in: modelContext, perKind: 4)
            .filter { kinds.contains($0.ref.kind) }.prefix(4))
        if room == .wortschatz {
            let decks = (try? modelContext.fetch(FetchDescriptor<SavedDeck>())) ?? []
            resume = decks.filter { $0.pausedAt != nil }
                .max { ($0.pausedAt ?? .distantPast) < ($1.pausedAt ?? .distantPast) }
        }
        #if DEBUG
        // `-nav.debugResume <points>`: a spot that far down the room's newest reader, as if the
        // learner had left it there (for the Weiter screenshot).
        let debugOffset = UserDefaults.standard.double(forKey: "nav.debugResume")
        if debugOffset > 0, let newest = yours.first(where: { $0.ref.kind != .gespraeche && $0.ref.kind != .tagebuch }),
           ResumePointStore.point(for: newest.ref.key) == nil {
            ResumePointStore.record(ResumePoint(key: newest.ref.key, offset: debugOffset, fraction: 0.5, updatedAt: .now))
        }
        #endif
        weiter = nil
        if room == .sprechen, let chat = yours.first(where: { $0.ref.kind == .gespraeche }) {
            // A chat goes on from its end: open it, not a spot in it.
            weiter = (chat, nil)
        } else if room != .wortschatz,
                  let point = ResumePoints.weiter(kinds: kinds, in: ResumePointStore.all, exists: {
                      MeinsStore.feedItem(for: $0, in: modelContext) != nil
                  }),
                  let ref = point.ref, let item = MeinsStore.feedItem(for: ref, in: modelContext) {
            weiter = (item, point)
        }
    }
}
