@testable import DieKarteiCore
import SwiftUI

/// Debug: iOS views linked into the Android app that no Android screen shows yet, to check how
/// they render here (Settings ▸ About ▸ Shared views, debug builds). The tables exercise the
/// Grid stand-in in SharedViews/IOSViewShims.swift.
struct SharedViewsCheckView: View {
    @State var level: CEFRLevel = .b1
    @State var practised = 0

    var body: some View {
        List {
            Section("ReflexivPronounTable") {
                ReflexivPronounTable()
                    .padding(.vertical, 6)
                ReflexivPronounTable(compact: true)
                    .padding(.vertical, 6)
            }
            Section("CaseEndingsTable, pinned strip") {
                CaseEndingsTable(compact: true, articlesOnly: true)
                    .padding(.vertical, 6)
            }
            Section("CEFRLevelChip") {
                HStack {
                    ForEach(CEFRLevel.allCases) { level in
                        CEFRLevelChip(level: level)
                    }
                }
            }
            Section("LevelChoiceList") {
                LevelChoiceList(selection: $level)
            }
            // The hub's Verwechslungs-Paar card (5.1: KasusConfusion and the drill session are in
            // the core now). Its button only says what it would start here.
            Section("KasusConfusionCard") {
                let pair = KasusConfusionPair(a: "dem", b: "den", count: 9)
                if let session = KasusConfusion.drill(for: pair) {
                    KasusConfusionCard(pair: pair, session: session) { practised += 1 }
                    if practised > 0 {
                        Text("Would start: \(session.kind.meta.germanTitle), \(session.topic.key)")
                            .font(.caption)
                    }
                } else {
                    Text("No drill for dem ↔ den")
                }
            }
        }
        .navigationTitle("Shared views")
    }
}
