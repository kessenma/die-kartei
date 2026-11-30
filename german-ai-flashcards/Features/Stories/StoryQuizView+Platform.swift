import SwiftUI
import SwiftData

// iOS's half of the story quiz (StoryQuizView.swift, shared with Android): the quiz's host over
// SwiftData and `StoryStudyService`, doing what the view used to do itself.

extension StoryQuizView {
    init(story: StudyStory, service: StoryStudyService, modelManager: MLXModelManager,
         context: ModelContext, isListening: Bool = false) {
        self.init(host: StoryQuizBox(story: story, service: service, modelManager: modelManager, context: context),
                  isListening: isListening)
    }
}

/// The quiz's `StoryQuizHost` on iOS.
@MainActor
final class StoryQuizBox: StoryQuizHost {
    let story: StudyStory
    let service: StoryStudyService
    let modelManager: MLXModelManager
    let context: ModelContext

    init(story: StudyStory, service: StoryStudyService, modelManager: MLXModelManager, context: ModelContext) {
        self.story = story
        self.service = service
        self.modelManager = modelManager
        self.context = context
    }

    var quizStory: any StudyStoryFacts { story }
    var gradingModel: MLXModel { service.model }

    func gradeFreeResponse(question: StoryQuestion, learnerAnswer: String) async -> StoryStudyService.FreeResponseGrade? {
        await service.gradeFreeResponse(question: question, learnerAnswer: learnerAnswer, story: story)
    }

    func noteMissedWord(_ word: String) {
        // A missed blank word is vocabulary being built — fold it into the coach's profile.
        guard modelManager.storyFeedsCoach else { return }
        LearnerMemoryService.noteVocabEncounters([(german: word, english: "")], in: context)
    }

    func finishQuiz(questionCount: Int, correctCount: Int, durationSeconds: Int, wasListening: Bool,
                    writtenCount: Int, writtenCorrections: [(original: String, corrected: String)]) {
        let pct = StoryQuizScore.percent(correct: correctCount, of: questionCount)
        story.bestScore = max(story.bestScore ?? 0, pct)
        story.lastStudiedAsListening = wasListening
        StoryProgressService.recordQuiz(
            story: story,
            questionCount: questionCount,
            correctCount: correctCount,
            durationSeconds: durationSeconds,
            wasListening: wasListening,
            writtenCount: writtenCount,
            in: context
        )
        if modelManager.storyFeedsCoach {
            LearnerMemoryService.noteWrittenCorrections(writtenCorrections, in: context)
        }
        try? context.save()
    }
}

#Preview("Story quiz · 4 themes") {
    let container = try! ModelContainer(
        for: StudyStory.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )
    let story = StudyStory(topic: "Ein Tag im Park", level: .a2, genre: .alltag)
    story.title = "Ein Tag im Park"
    story.storyText = "Anna geht in den Park. Dort sieht sie einen kleinen Hund."
    story.setQuestions([
        StoryQuestion(
            kind: .multipleChoice,
            question: "Wohin geht Anna?",
            options: ["In den Park", "Nach Hause", "Zur Schule"],
            correctIndex: 0,
            answer: "In den Park",
            evidence: "Anna geht in den Park."
        ),
        StoryQuestion(
            kind: .fillInBlankChoices,
            question: "Dort sieht sie einen kleinen ______.",
            options: ["Hund", "Katze", "Vogel"],
            correctIndex: 0,
            answer: "Hund",
            evidence: "Dort sieht sie einen kleinen Hund."
        )
    ])
    let service = StoryStudyService(
        mlxService: MLXGenerationService(),
        modelContext: ModelContext(container)
    )
    return ForEach(AppTheme.allCases) { theme in
        NavigationStack {
            StoryQuizView(story: story, service: service, modelManager: MLXModelManager(),
                          context: ModelContext(container))
        }
        .environment(\.appTheme, theme)
    }
}
