@testable import DieKarteiCore
import SwiftUI

/// Debug: iOS views linked into the Android app that no Android screen shows yet, to check how
/// they render here (Settings ▸ About ▸ Shared views, debug builds). The tables exercise the
/// Grid stand-in in SharedViews/IOSViewShims.swift.
struct SharedViewsCheckView: View {
    @State var level: CEFRLevel = .b1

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
        }
        .navigationTitle("Shared views")
    }
}
