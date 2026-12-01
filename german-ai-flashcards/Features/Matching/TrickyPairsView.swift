//
//  TrickyPairsView.swift
//  german-ai-flashcards
//
//  The matching game's "same mistake" mirror, pushed from the deck picker's progress section.
//  Lists the pairs the learner keeps missing (`MatchingPairStat.isTricky`) with the wrong meaning
//  each one keeps being paired with. Pairs graduate off the list on their own after
//  `MatchingStatsService.graduationStreak` first-try rounds in a row; swipe removes one manually.
//  The list is shared with the Android app (`TrickyPairsList`, MatchingPickerSections.swift).
//

import SwiftUI
import SwiftData

struct TrickyPairsView: View {
    @Query private var stats: [MatchingPairStat]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let tricky = MatchingRoundRules.tricky(stats)
        TrickyPairsList(
            rows: tricky.map { MatchingTrickyRow($0) },
            onForget: { row in
                guard let stat = tricky.first(where: { $0.key == row.key }) else { return }
                MatchingStatsService.forgetPair(stat, in: modelContext)
            },
            onReset: { MatchingStatsService.reset(in: modelContext) }
        )
    }
}
