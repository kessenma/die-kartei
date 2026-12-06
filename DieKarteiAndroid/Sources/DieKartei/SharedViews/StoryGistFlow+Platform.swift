// Android's side of the shared Worum geht's? flow (iOS's StoryGistFlow.swift, linked): the attempt
// saved as a `HoerenRoundRecord` through `HoerenHistory`, as iOS's file of the same name saves a
// `HoerenRound` (the day's Hören item and seconds). Android-only.

@testable import DieKarteiCore
import SwiftUI

extension StoryGistSession {
    /// Writes the attempt once. Credits one Hören item for the summary.
    func save(story: any StudyStoryFacts, points: [String]) {
        guard claimSave() else { return }
        var round = HoerenRoundRecord(kind: .gist)
        round.levelRaw = story.levelRaw
        round.sourceRaw = "story:" + story.id.uuidString
        round.playbackRaw = HoerenPlayback.study.rawValue
        round.askedCount = 1
        round.correctCount = halves
        round.replayCount = replays
        round.durationSeconds = seconds
        round.setItems([item(story: story, points: points)])
        HoerenHistory.shared.save(round)
    }
}
