@testable import DieKarteiCore
import SwiftUI

/// The Hören room, as iOS's `HoerenHubView`: the exercises with iOS's rows (shared
/// `HoerenExerciseRow`), Zuletzt from the saved rounds, and Statistik. The setups, the drills, the
/// stats list and the Hör-Check are iOS's own files (linked into SharedViews); the rounds are
/// `HoerenHistory`'s records. Worum geht's? opens a story in Hören mode (`HoerenStoryPickerView`).
/// Lautpaare's row can be hidden (its swipe, its own screen) and shown again from the ⋯ menu, as
/// on iOS (`hoeren.lautpaareShown`). Left out: iOS's line about rounds reaching other devices
/// (Android doesn't sync yet).
struct HoerenView: View {
    @State var history = HoerenHistory.shared
    /// Lautpaare's row can be hidden (its own screen, or ⋯ here); default shown.
    @AppStorage(LautpaarePrefs.shownKey) var lautpaareShown = LautpaarePrefs.shownDefault

    var body: some View {
        let recent = HoerenRoundRow.keyed(history.facts.prefix(5), "recent")
        List {
            Section {
                NavigationLink {
                    ZahlenSetupView(modelManager: LearnerSettings.shared)
                } label: {
                    HoerenExerciseRow(kind: .zahlen)
                }
                NavigationLink {
                    DiktatSetupView(modelManager: LearnerSettings.shared)
                } label: {
                    HoerenExerciseRow(kind: .diktat)
                }
                NavigationLink {
                    HoerenStoryPickerView()
                } label: {
                    HoerenExerciseRow(kind: .gist)
                }
                if lautpaareShown {
                    // In a ForEach: SkipUI's List swipes only a ForEach's rows (a lone row has no key).
                    ForEach([HoerenRoundKind.lautpaare.rawValue], id: \.self) { _ in
                        NavigationLink {
                            LautpaareView()
                        } label: {
                            HoerenExerciseRow(kind: .lautpaare)
                        }
                        .swipeActions {
                            Button("Ausblenden · Hide") { lautpaareShown = false }
                        }
                    }
                }
            } header: {
                Text("Hören").themedSectionHeader()
            } footer: {
                Text("Listening is its own skill: the ear has to keep up without the text. The first three follow how the US Defense Language Institute tests it.")
            }
            .themedListRow()

            if !recent.isEmpty {
                Section {
                    ForEach(recent) { row in
                        HoerenRoundRow(round: row.round)
                    }
                } header: {
                    Text("Zuletzt · Recent").themedSectionHeader()
                }
                .themedListRow()
            }

            Section {
                NavigationLink {
                    HoerenStatsView()
                } label: {
                    Label {
                        Text("Statistik · What you hear well")
                    } icon: {
                        Image(systemName: "chart.bar").foregroundStyle(HoerenTile.tint).accessibilityHidden(true)
                    }
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(HoerenTile.title)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                // iOS has a Toggle here; SkipUI's menu draws a Toggle that doesn't switch, so the
                // item says what a tap does.
                Menu {
                    Button(lautpaareShown ? "Lautpaare ausblenden · Hide Lautpaare" : "Lautpaare zeigen · Show Lautpaare") {
                        lautpaareShown.toggle()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").spokenAs("Optionen · Options")
                }
            }
        }
    }
}

/// What the ear does well and where it slips (iOS's `HoerenStatsView`): the shared list over this
/// phone's rounds.
struct HoerenStatsView: View {
    @State var history = HoerenHistory.shared

    var body: some View {
        HoerenStatsList(rounds: history.facts)
    }
}

/// Worum geht's?, as iOS's `HoerenStoryPickerView`: pick a story to hear without its text. Opens
/// the story in Hören mode, where the predict, listen, summarise and compare steps live.
struct HoerenStoryPickerView: View {
    @State var library = StoryLibrary.shared

    var body: some View {
        List {
            if library.stories.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Text("No stories yet").font(.headline)
                        Text("Make a story in Stories first. A Dialog or a News report works best for listening.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .themedListRow()
            } else {
                Section {
                    ForEach(library.stories, id: \.id) { story in
                        NavigationLink {
                            StoryDetailView(storyID: story.id, initialMode: .listen)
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
        .onAppear { library.reload() }
    }
}
