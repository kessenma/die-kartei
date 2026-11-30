@testable import DieKarteiCore
import SwiftUI

/// The Hören room, as iOS's `HoerenHubView`: the exercises with iOS's rows (shared
/// `HoerenExerciseRow`), Zuletzt from the saved rounds, and Statistik. The setups, the drills, the
/// stats list and the Hör-Check are iOS's own files (linked into SharedViews); the rounds are
/// `HoerenHistory`'s records. Left out: Worum geht's? (it needs stories, task 8.1) and iOS's line
/// about rounds reaching other devices (Android doesn't sync yet).
struct HoerenView: View {
    @State var history = HoerenHistory.shared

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
            } header: {
                Text("Hören").themedSectionHeader()
            } footer: {
                Text("Listening is its own skill: the ear has to keep up without the text. These follow how the US Defense Language Institute tests it.")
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
