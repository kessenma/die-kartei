//
//  StoryGistFlow+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared Worum geht's? flow (StoryGistFlow.swift): the attempt saved as a
//  SwiftData `HoerenRound`. Android's file of the same name saves a `HoerenRoundRecord`.
//

import SwiftData
import SwiftUI

extension StoryGistSession {
    /// Writes the attempt once. Credits one Hören item for the summary.
    func save(story: StudyStory, points: [String], context: ModelContext) {
        guard claimSave() else { return }
        let round = HoerenRound(kind: .gist)
        round.levelRaw = story.levelRaw
        round.sourceRaw = "story:" + story.id.uuidString
        round.playbackRaw = HoerenPlayback.study.rawValue
        round.askedCount = 1
        round.correctCount = halves
        round.replayCount = replays
        round.durationSeconds = seconds
        round.items = [item(story: story, points: points)]
        HoerenScoringService.save(round, in: context)
    }
}
