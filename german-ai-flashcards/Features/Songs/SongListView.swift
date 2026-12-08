//
//  SongListView.swift
//  german-ai-flashcards
//
//  Lieder · Songs (docs/SONGS.md): every song the learner reads along with, the one worked on
//  last first. Reached from the Hören room and Library ▸ Reading.
//

import SwiftUI
import SwiftData

struct SongListView: View {
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    #if DEBUG
    /// `-songs.debugOpen import`: open the add sheet with this link in it.
    var debugImportLink: String? = nil
    #endif
    /// Opened from Meins ▸ + ▸ Lied hinzufügen: the add sheet comes up at once.
    var startsAdding = false

    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]
    @Environment(\.modelContext) private var modelContext

    @State private var showImport = false
    @State private var openedSong: Song?
    /// „Save & translate“: the song opens with its lines being translated.
    @State private var translateOnOpen = false
    @State private var filterText = ""
    @AppStorage(SongShelf.orderKey) private var orderRaw = SongOrder.recent.rawValue
    @AppStorage(SongShelf.showAddedKey) private var showAdded = false

    private var order: SongOrder { SongOrder(rawValue: orderRaw) ?? .recent }

    /// The songs as listed: filtered by the search field, in the chosen order.
    private var shown: [Song] { SongShelf.sorted(SongShelf.filter(songs, filterText), by: order) }

    var body: some View {
        List {
            if songs.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("No songs yet", systemImage: "music.note")
                    } description: {
                        Text("Share a German song from Spotify, YouTube, Apple Music or SoundCloud, or search for one, and read its lyrics line by line.")
                    } actions: {
                        Button("Add a song") { showImport = true }
                    }
                }
                .themedListRow()
            } else if shown.isEmpty {
                Section {
                    ContentUnavailableView.search(text: filterText)
                }
                .themedListRow()
            } else {
                Section {
                    ForEach(shown) { song in
                        NavigationLink {
                            SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService)
                        } label: {
                            SongRow(song: song, deck: SongDeckStore.deck(for: song, context: modelContext),
                                    added: showAdded ? SongShelf.addedLabel(song.createdAt) : nil)
                        }
                    }
                    .onDelete(perform: delete)
                } footer: {
                    Text("Swipe to remove a song. Its flashcard deck stays in the Library.")
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .searchable(text: $filterText, prompt: "Title or artist")
        .biNavigationTitle("Lieder · Songs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Order", selection: $orderRaw) {
                        ForEach(SongOrder.allCases) { order in
                            Label(order.label, systemImage: order.systemImage).tag(order.rawValue)
                        }
                    }
                    Toggle(isOn: $showAdded) {
                        Label("Show when added", systemImage: "calendar")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
                .accessibilityLabel("Order and dates")
                .disabled(songs.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showImport = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add a song")
            }
        }
        .navigationDestination(item: $openedSong) { song in
            SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService,
                           startTranslating: translateOnOpen)
        }
        .startsOnce(startsAdding) { showImport = true }
        .sheet(isPresented: $showImport) {
            SongImportView(modelManager: modelManager, mlxService: mlxService, initialLink: importLink) { song, translate in
                translateOnOpen = translate
                openedSong = song
            }
        }
        #if DEBUG
        .onAppear {
            if debugImportLink != nil, !showImport { showImport = true }
        }
        #endif
    }

    private var importLink: String? {
        #if DEBUG
        return debugImportLink
        #else
        return nil
        #endif
    }

    private func delete(at offsets: IndexSet) {
        let listed = shown
        for index in offsets {
            modelContext.delete(listed[index])
        }
        try? modelContext.save()
    }
}

struct SongRow: View {
    let song: Song
    let deck: SavedDeck?
    /// „Added 3 Dec“, when the list shows dates.
    var added: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: song.sourceKind.systemImage)
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.body.weight(.medium)).lineLimit(1)
                if !song.artist.isEmpty {
                    Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let added {
                    Text(added).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 10) {
                    if !song.lookups.isEmpty {
                        Label("\(song.lookups.count)", systemImage: "character.book.closed")
                    }
                    if let deck, !deck.cards.isEmpty {
                        Label("\(deck.cards.count)", systemImage: "rectangle.stack")
                    }
                    if song.isTranslated {
                        Label("English", systemImage: "text.bubble")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

/// The row that leads to the songs, for the Hören room.
struct SongsEntryRow: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note.list")
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                BiText("Lieder · Songs").font(.body.weight(.medium)).foregroundStyle(.primary)
                Text("Read a German song's lyrics line by line, and see how much of it you already know.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}
