import Foundation
import Testing
@testable import DieKarteiCore

/// The story writer's steps (StoryWriter.swift), which both apps run: what each step leaves on the
/// story, the phases, and how a failed load, a short story and a stop end.
@MainActor
@Suite struct StoryWriterTests {

    final class FakeTutor: StoryTutor {
        var loads = true
        var storyAnswers: [String]
        var stopAfterStory = false
        var calls: [String] = []
        weak var writer: StoryWriter?

        init(story: String) { storyAnswers = [story] }

        var readyModel: MLXModel? { nil }
        var loadFailure: String? { loads ? nil : "No tutor model on this phone yet." }
        func wasEvicted(_ model: MLXModel) -> Bool { false }
        func loadTutor(_ model: MLXModel) async {}
        func readyForStory(_ model: MLXModel) async -> Bool { loads }
        var streamingTokenCount: Int { 0 }
        func stopWriting() {}

        func writeStreamed(system: String, user: String, model: MLXModel, maxTokens: Int,
                           temperature: Float) async throws -> String {
            calls.append("story")
            if stopAfterStory { writer?.stop() }
            return storyAnswers.count > 1 ? storyAnswers.removeFirst() : storyAnswers[0]
        }

        func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String {
            if system == StoryStudyService.speakersSystem {
                calls.append("speakers")
                return #"{"speakers":[{"name":"Anna","role":"female"},{"name":"Tom","role":"male"}]}"#
            }
            if system == StoryStudyService.glossarySystem {
                calls.append("glossary")
                return "die Birne = pear\ndie Pflaume = plum"
            }
            if system == GistPrompts.keyPointsSystem {
                calls.append("keyPoints")
                return "- Anna buys apples.\n- The pears are gone.\n- She pays five euros."
            }
            calls.append("questions")
            return #"{"questions":[{"question":"Was kauft Anna?","answer":"Äpfel","evidence":"Dann nehme ich zwei Kilo Äpfel."},{"question":"Was ist weg?","answer":"Die Birnen","evidence":"Die Birnen sind schon alle weg."}]}"#
        }

        func streamReply(history: [(role: ChatRole, content: String)], system: String, model: MLXModel,
                         maxTokens: Int, temperature: Float, onPartial: @escaping (String) -> Void) async throws -> String { "" }
    }

    static let storyAnswer = """
    TITEL: Auf dem Markt
    GESCHICHTE:
    Anna: Guten Morgen! Was kosten die Äpfel heute? Sie sehen wirklich sehr frisch und lecker aus.

    Tom: Ein Kilo kostet zwei Euro. Die Birnen sind schon alle weg, aber die Pflaumen sind süß.

    Anna: Dann nehme ich zwei Kilo Äpfel und ein Pfund Pflaumen. Vielen Dank und schönes Wochenende!
    """

    func draft(_ genre: StoryGenre = .dialog) -> StoryRecordDraft {
        StoryRecordDraft(StudyStoryRecord(topic: "Markt", level: .a1, genre: genre))
    }

    @Test func aRunFillsInTheStory() async {
        let tutor = FakeTutor(story: Self.storyAnswer)
        var saves = 0
        let writer = StoryWriter(tutor: tutor, model: .gemma4_E2B_german) { saves += 1 }
        let story = draft()
        let done = await writer.writeText(for: story, questionCount: 2, kinds: [.freeResponse])
        #expect(done)
        #expect(story.generationComplete)
        #expect(story.title == "Auf dem Markt")
        #expect(story.modelRaw == MLXModel.gemma4_E2B_german.rawValue)
        #expect(story.speakers.map(\.name) == ["Anna", "Tom"])
        #expect(story.questions.count == 2)
        #expect(story.keyPoints.count == 3)
        #expect(story.glossary.first?.german == "die Birne")
        #expect(tutor.calls == ["story", "speakers", "questions", "keyPoints", "glossary"])
        #expect(writer.phase == .glossary)
        #expect(saves >= 5)
        writer.finish()
        #expect(writer.phase == .done)
        #expect(writer.progress == 1)
    }

    @Test func aStoryWithoutSpeakersSkipsTheRoster() async {
        let tutor = FakeTutor(story: Self.storyAnswer)
        let writer = StoryWriter(tutor: tutor, model: .gemma4_E2B_german) {}
        let story = draft(.alltag)
        #expect(await writer.writeText(for: story, questionCount: 4, kinds: [.freeResponse, .multipleChoice]))
        #expect(!tutor.calls.contains("speakers"))
        #expect(tutor.calls.filter { $0 == "questions" }.count == 2)
    }

    @Test func aFailedLoadSaysWhy() async {
        let tutor = FakeTutor(story: Self.storyAnswer)
        tutor.loads = false
        let writer = StoryWriter(tutor: tutor, model: .gemma4_E2B_german) {}
        let story = draft()
        #expect(await writer.writeText(for: story, questionCount: 2, kinds: [.freeResponse]) == false)
        #expect(writer.phase == .failed("No tutor model on this phone yet."))
        #expect(!story.generationComplete)
    }

    @Test func aShortStoryIsTriedTwiceThenFails() async {
        let tutor = FakeTutor(story: "TITEL: Kurz\nGESCHICHTE:\nAnna kauft Äpfel.")
        let writer = StoryWriter(tutor: tutor, model: .gemma4_E2B_german) {}
        #expect(await writer.writeText(for: draft(), questionCount: 2, kinds: [.freeResponse]) == false)
        #expect(tutor.calls == ["story", "story"])
        #expect(writer.phase == .failed("The story came back too short. Try again — or try a simpler topic."))
    }

    @Test func aStopEndsIdle() async {
        let tutor = FakeTutor(story: Self.storyAnswer)
        let writer = StoryWriter(tutor: tutor, model: .gemma4_E2B_german) {}
        tutor.writer = writer
        tutor.stopAfterStory = true
        let story = draft()
        #expect(await writer.writeText(for: story, questionCount: 2, kinds: [.freeResponse]) == false)
        #expect(writer.phase == .idle)
        #expect(!story.generationComplete)
    }
}
