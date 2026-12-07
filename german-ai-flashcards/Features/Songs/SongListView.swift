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

    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]
    @Environment(\.modelContext) private var modelContext

    @State private var showImport = false
    @State private var openedSong: Song?
    /// „Save & translate“: the song opens with its lines being translated.
    @State private var translateOnOpen = false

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
            } else {
                Section {
                    ForEach(songs) { song in
                        NavigationLink {
                            SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService)
                        } label: {
                            SongRow(song: song, deck: SongDeckStore.deck(for: song, context: modelContext))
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
        .navigationTitle("Lieder · Songs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        for index in offsets {
            modelContext.delete(songs[index])
        }
        try? modelContext.save()
    }
}

struct SongRow: View {
    let song: Song
    let deck: SavedDeck?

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
                Text("Lieder · Songs").font(.body.weight(.medium)).foregroundStyle(.primary)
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
