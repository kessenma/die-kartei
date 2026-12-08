//
//  MeinsView.swift
//  german-ai-flashcards
//
//  Meins · Library (rooms layout, docs/NAVIGATION.md): everything the learner made or saved.
//  Pinned items (long-press to pin; kept on this device), the kinds with their counts (empty
//  kinds hide), the newest items across kinds, and one "+" for everything you can add. Each
//  kind's list is the existing screen with its own "+".
//

import SwiftUI
import SwiftData

struct MeinsView: View {
    #if DEBUG
    /// `-nav.debugPlusMenu 1`: the "+" menu opens by itself (as a sheet, so it can be shot).
    var debugPlusMenu = false
    #endif

    @Environment(\.modelContext) private var modelContext
    @Environment(\.navServices) private var services
    @AppStorage(MeinsPins.defaultsKey) private var pinsRaw = ""

    @State private var counts: [MeinsKind: Int] = [:]
    @State private var feed: [MeinsFeedItem] = []
    @State private var adding: MeinsAddAction?
    @State private var showImporter = false
    @State private var importRequest: DeckImportRequest?
    @State private var importError: String?
    @State private var showPlusSheet = false

    private var pins: [String] { MeinsPins.decode(pinsRaw) }
    private var pinned: [MeinsFeedItem] { MeinsPins.pinned(feed, keys: pins) }

    var body: some View {
        List {
            if !pinned.isEmpty {
                Section {
                    ForEach(pinned) { item in
                        MeinsItemRow(item: item, isPinned: true, onTogglePin: togglePin)
                    }
                } header: {
                    BiSectionHeader("Angeheftet", "Pinned")
                }
                .themedListRow()
            }

            Section {
                let visible = MeinsKind.visible(counts: counts)
                if visible.isEmpty {
                    ContentUnavailableView {
                        Label { BiText("Noch nichts", "Nothing yet") } icon: { Image(systemName: "tray") }
                    } description: {
                        Text("Decks, chats, stories, songs and everything else you make land here. Tap + to add something.")
                    }
                }
                ForEach(visible, id: \.kind) { entry in
                    NavigationLink {
                        KindDestination(kind: entry.kind)
                    } label: {
                        // An HStack, not LabeledContent: a two-language name that wraps would
                        // push the count under it.
                        HStack {
                            Label {
                                BiText(entry.kind.german, entry.kind.english)
                                    .lineLimit(2)
                            } icon: {
                                Image(systemName: entry.kind.systemImage)
                            }
                            Spacer(minLength: 8)
                            Text("\(entry.count)")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                    }
                }
            } header: {
                BiSectionHeader("Alle Arten", "Every kind")
            }
            .themedListRow()

            let recent = MeinsFeed.recent(feed, limit: 12).filter { !pins.contains($0.ref.key) }
            if !recent.isEmpty {
                Section {
                    ForEach(recent) { item in
                        MeinsItemRow(item: item, isPinned: false, onTogglePin: togglePin)
                    }
                } header: {
                    BiSectionHeader("Zuletzt", "Recent")
                } footer: {
                    Text("Touch and hold an item to pin it to the top. Pins stay on this device.")
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .modifier(BiLargeTitle(de: "Meins", en: "Library"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) { plusMenu }
        }
        .navigationDestination(item: $adding) { action in
            AddDestination(action: action)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.karteiDeck]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    importRequest = DeckImportRequest(envelope: try DeckImporter.read(from: url))
                } catch {
                    importError = error.localizedDescription
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .sheet(item: $importRequest, onDismiss: refresh) { request in
            DeckImportSheet(request: request)
        }
        .sheet(isPresented: $showPlusSheet) {
            MeinsPlusSheet { action in
                showPlusSheet = false
                choose(action)
            }
            .presentationDetents([.medium, .large])
        }
        .alert("Import failed", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
        .onAppear(perform: refresh)
        #if DEBUG
        .startsOnce(debugPlusMenu) { showPlusSheet = true }
        #endif
    }

    private var plusMenu: some View {
        Menu {
            ForEach(MeinsAddAction.allCases) { action in
                Button {
                    choose(action)
                } label: {
                    Label { BiText(action.german, action.english) } icon: { Image(systemName: action.systemImage) }
                }
                if action == .phrase { Divider() }
            }
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityLabel(String.bi("Hinzufügen", "Add"))
    }

    private func choose(_ action: MeinsAddAction) {
        if action == .importDeck {
            showImporter = true
        } else {
            // Let a menu or sheet finish closing before the push.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { adding = action }
        }
    }

    private func refresh() {
        counts = MeinsStore.counts(in: modelContext)
        feed = MeinsStore.feed(in: modelContext)
        #if DEBUG
        // `-nav.debugPin 1`: pin the two newest items, for the screenshot.
        if UserDefaults.standard.bool(forKey: "nav.debugPin"), pins.isEmpty {
            pinsRaw = MeinsPins.encode(feed.prefix(2).map(\.ref.key))
        }
        #endif
    }

    private func togglePin(_ item: MeinsFeedItem) {
        withAnimation { pinsRaw = MeinsPins.encode(MeinsPins.toggled(pins, item.ref.key)) }
    }
}

/// The "+" choices as a list, for `-nav.debugPlusMenu` (a Menu can't be opened by code).
private struct MeinsPlusSheet: View {
    let onChoose: (MeinsAddAction) -> Void

    var body: some View {
        NavigationStack {
            List(MeinsAddAction.allCases) { action in
                Button {
                    onChoose(action)
                } label: {
                    Label { BiText(action.german, action.english) } icon: { Image(systemName: action.systemImage) }
                }
            }
            .biNavigationTitle("Hinzufügen", "Add")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// One saved item: its kind's icon, title, kind and date. Decks open their player; the rest
/// their own screen. Long-press pins it.
struct MeinsItemRow: View {
    let item: MeinsFeedItem
    var isPinned: Bool
    var onTogglePin: ((MeinsFeedItem) -> Void)?

    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.navServices) private var services
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    var body: some View {
        Group {
            if item.ref.kind == .decks {
                Button(action: openDeck) { label }
                    .buttonStyle(.plain)
            } else {
                NavigationLink {
                    MeinsItemDestination(ref: item.ref)
                } label: {
                    label
                }
            }
        }
        .contextMenu {
            if let onTogglePin {
                Button {
                    onTogglePin(item)
                } label: {
                    if isPinned {
                        Label { BiText("Lösen", "Unpin") } icon: { Image(systemName: "pin.slash") }
                    } else {
                        Label { BiText("Anheften", "Pin") } icon: { Image(systemName: "pin") }
                    }
                }
            }
        }
    }

    private var label: some View {
        HStack(spacing: 12) {
            Image(systemName: item.ref.kind.systemImage)
                .foregroundStyle(.tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).lineLimit(1)
                HStack(spacing: 4) {
                    // One word: the kind is a tag here, and the date needs the room.
                    Text(verbatim: BilingualLabel.single(de: item.ref.kind.german, en: item.ref.kind.english, mode: mode))
                    Text(verbatim: "·")
                    Text(item.date, format: .relative(presentation: .named))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: 0)
            if isPinned {
                Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    private func openDeck() {
        guard let id = UUID(uuidString: item.ref.id),
              let deck = MeinsStore.object(SavedDeck.self, id: id, in: modelContext),
              let services else { return }
        let store = DeckStore(modelContext: modelContext)
        router.launch(.cardDeck(store.session(for: deck, style: services.modelManager.flashcardStyle)))
    }
}

/// A tab root's large title: "Meins" large with "Library" beside it in Beide, one word otherwise.
/// The navigation title itself is the one word (the back button and the iPad sidebar show it).
struct BiLargeTitle: ViewModifier {
    let de: String
    let en: String
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    func body(content: Content) -> some View {
        content
            .navigationTitle(BilingualLabel.single(de: de, en: en, mode: mode))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            .navigationSubtitle(mode == .both ? en : "")
            #endif
    }
}
