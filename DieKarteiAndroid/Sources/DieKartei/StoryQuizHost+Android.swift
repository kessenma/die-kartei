@testable import DieKarteiCore
import Foundation

/// The story quiz's `StoryQuizHost` on Android (iOS: `StoryQuizBox`): the story from
/// `StoryLibrary`, written answers graded by the phone's tutor with iOS's prompt and parser
/// (`StoryStudyService.gradeUser` / `parseGrade`), the finish and the coach's notes as iOS.
@MainActor
final class AndroidStoryQuizHost: StoryQuizHost {
    let storyID: UUID
    let snapshot: StudyStoryRecord
    let library: StoryLibrary
    let tutors: TutorStore

    init(story: StudyStoryRecord, library: StoryLibrary = .shared, tutors: TutorStore = .shared) {
        self.storyID = story.id
        self.snapshot = story
        self.library = library
        self.tutors = tutors
    }

    var quizStory: any StudyStoryFacts { library.story(storyID) ?? snapshot }

    /// The phone's tutor; the one that wrote the story when the phone has no tutor yet.
    var gradingModel: MLXModel {
        tutors.available ?? snapshot.modelRaw.flatMap { MLXModel(rawValue: $0) } ?? .gemma4_E4B_german
    }

    func gradeFreeResponse(question: StoryQuestion, learnerAnswer: String) async -> StoryStudyService.FreeResponseGrade? {
        guard await tutors.ensureLoaded() else { return nil }
        do {
            let raw = try await tutors.complete(
                system: StoryStudyService.gradeSystem,
                user: StoryStudyService.gradeUser(question: question, learnerAnswer: learnerAnswer,
                                                  storyText: quizStory.storyText),
                maxTokens: StoryStudyService.gradeMaxTokens
            )
            let grade = StoryStudyService.parseGrade(raw)
            if grade == nil { logger.info("StoryQuiz: no grade in the tutor's answer: \(raw)") }
            return grade
        } catch {
            logger.error("StoryQuiz: grading failed: \(String(describing: error))")
            return nil
        }
    }

    func noteMissedWord(_ word: String) {
        guard LearnerSettings.shared.storyFeedsCoach else { return }
        CoachMemory.shared.noteVocabEncounters([(german: word, english: "")])
    }

    func finishQuiz(questionCount: Int, correctCount: Int, durationSeconds: Int, wasListening: Bool,
                    writtenCount: Int, writtenCorrections: [(original: String, corrected: String)]) {
        library.recordQuiz(story: snapshot, questionCount: questionCount, correctCount: correctCount,
                           durationSeconds: durationSeconds, wasListening: wasListening, writtenCount: writtenCount)
        if LearnerSettings.shared.storyFeedsCoach {
            CoachMemory.shared.noteWrittenCorrections(writtenCorrections)
        }
    }
}
