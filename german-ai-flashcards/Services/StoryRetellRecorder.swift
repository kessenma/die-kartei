//
//  StoryRetellRecorder.swift
//  german-ai-flashcards
//
//  What Nacherzählen's Fertig leaves behind on iOS (the rules are StoryRetell.swift's): the
//  words written credited to today as Schreiben counts them, with the time on the screen, and
//  the check's one-word fixes handed to the coach through `noteWrittenCorrections` when stories
//  feed the coach, as the story quiz's written answers and the Aufsatz hand-off do. Nothing is
//  stored with the story.
//

import Foundation
import SwiftData

@MainActor
enum StoryRetellRecorder {
    /// Returns the words credited and the fixes handed over.
    @discardableResult
    static func finish(check: WritingCheck?, text: String, seconds: Int, feedsCoach: Bool,
                       in context: ModelContext) -> (words: Int, slips: Int) {
        var words = 0
        if let credit = StoryRetell.credit(text: text, seconds: seconds) {
            StudyLogService.record(.writing(credit.words), seconds: credit.seconds, in: context)
            words = credit.words
        }
        let pairs = feedsCoach ? StoryRetell.coachCorrections(check) : []
        LearnerMemoryService.noteWrittenCorrections(pairs, in: context)
        return (words, pairs.count)
    }
}
