//
//  StoryQuizHost.swift
//  german-ai-flashcards
//
//  What the story quiz (StoryQuizView, shared with Android) needs from its app: the story, the
//  tutor that grades written answers, and where a finished quiz and the coach's notes go. iOS
//  answers with `StoryQuizBox` (SwiftData, `StoryStudyService`; StoryQuizView+Platform.swift),
//  Android with its story library and tutor. Foundation only (DieKarteiCore).
//

import Foundation

@MainActor
protocol StoryQuizHost: AnyObject {
    /// The story being quizzed, as it is now (its best score changes when a quiz finishes).
    var quizStory: any StudyStoryFacts { get }
    /// The tutor grading written answers; the quiz takes its colours.
    var gradingModel: MLXModel { get }
    /// The tutor's grade for a written answer, or nil when it couldn't grade.
    func gradeFreeResponse(question: StoryQuestion, learnerAnswer: String) async -> StoryStudyService.FreeResponseGrade?
    /// A missed blank's word, for the coach (when stories feed it).
    func noteMissedWord(_ word: String)
    /// A finished quiz: the story's best score and mode, the attempt, the day's questions, and the
    /// written answers' fixes for the coach.
    func finishQuiz(questionCount: Int, correctCount: Int, durationSeconds: Int, wasListening: Bool,
                    writtenCount: Int, writtenCorrections: [(original: String, corrected: String)])
}

enum StoryQuizScore {
    /// A quiz's score in percent, rounded: what becomes the story's best score.
    static func percent(correct: Int, of count: Int) -> Int {
        count == 0 ? 0 : Int((Double(correct) / Double(count) * 100).rounded())
    }
}
