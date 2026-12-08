//
//  HoerenHubView.swift
//  german-ai-flashcards
//
//  The Hören room (docs/HOEREN.md): listening as a skill of its own. DLI's tests are mostly
//  listening tasks, so the room borrows three of their objectives: numbers heard once, a
//  dictation, and the gist of a story in your own words. The first two need no tutor model.
//
//  The rows, a round's row and the stats list are shared with Android (HoerenStatsList.swift).
//

import SwiftData
import SwiftUI

struct HoerenHubView: View {
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService

    @Query(sort: \HoerenRound.date, order: .reverse) private var rounds: [HoerenRound]

    private var recent: [HoerenRound] { Array(rounds.prefix(5)) }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ZahlenSetupView(modelManager: modelManager)
                } label: {
                    HoerenExerciseRow(kind: .zahlen)
                }
                NavigationLink {
                    DiktatSetupView(modelManager: modelManager)
                } label: {
                    HoerenExerciseRow(kind: .diktat)
                }
                NavigationLink {
                    HoerenStoryPickerView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    HoerenExerciseRow(kind: .gist)
                }
                // The four-weekly check had only Up Next as its door.
                NavigationLink {
                    HoerenCheckView(modelManager: modelManager)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            BiText("Hör-Check · Listening check")
                            Text("Numbers and a dictation, to see how your ear is doing")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "checkmark.seal").foregroundStyle(HoerenTile.tint)
                    }
                }
            } header: {
                Text("Hören").themedSectionHeader()
            } footer: {
                Text("Listening is its own skill: the ear has to keep up without the text. These follow how the US Defense Language Institute tests it.")
            }
            .themedListRow()

            Section {
                NavigationLink {
                    SongListView(modelManager: modelManager, mlxService: mlxService)
                } label: {
                    SongsEntryRow()
                }
            } header: {
                BiText("Lieder · Songs").themedSectionHeader()
            } footer: {
                Text("The songs you listen to anyway: their lyrics, the words you don't know yet, and each line's English.")
            }
            .themedListRow()

            if !recent.isEmpty {
                Section {
                    ForEach(recent) { round in
                        HoerenRoundRow(round: round)
                    }
                } header: {
                    BiText("Zuletzt · Recent").themedSectionHeader()
                }
                .themedListRow()
            }

            Section {
                NavigationLink {
                    HoerenStatsView()
                } label: {
                    Label {
                        BiText("Statistik · What you hear well")
                    } icon: {
                        Image(systemName: "chart.bar").foregroundStyle(HoerenTile.tint)
                    }
                }
            } footer: {
                Text("Rounds reach your other devices through iCloud Sync when it is on.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(HoerenTile.title)
    }
}

/// Worum geht's?: pick a story to hear without its text. Opens the story in Hören mode, where the
/// predict, listen, summarise and compare steps live.
struct HoerenStoryPickerView: View {
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService

    @Query(sort: \StudyStory.createdAt, order: .reverse) private var stories: [StudyStory]

    var body: some View {
        List {
            if stories.isEmpty {
                ContentUnavailableView {
                    Label("No stories yet", systemImage: "book.pages")
                } description: {
                    Text("Make a story first. A Dialog or a News report works best for listening.")
                } actions: {
                    NavigationLink("Make a story") {
                        StoryListView(modelManager: modelManager, mlxService: mlxService)
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                Section {
                    ForEach(stories) { story in
                        NavigationLink {
                            StoryDetailView(story: story, modelManager: modelManager, mlxService: mlxService,
                                            initialMode: .listen)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(story.title).font(.body.weight(.medium))
                                Text([story.levelRaw, story.genre.label, story.hasKeyPoints ? "key points" : nil]
                                        .compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } footer: {
                    Text("You'll guess some words first, hear the story with the text hidden, write the gist in English, then compare it with the story's key points.")
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(HoerenRoundKind.gist.germanLabel)
    }
}

/// What the ear does well and where it slips, from every stored round. The list is the shared
/// `HoerenStatsList` (HoerenStatsList.swift, also Android's).
struct HoerenStatsView: View {
    @Query(sort: \HoerenRound.date, order: .reverse) private var rounds: [HoerenRound]

    var body: some View {
        HoerenStatsList(rounds: rounds)
    }
}
