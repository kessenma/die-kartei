//
//  StoryRetellTests.swift
//  german-ai-flashcardsTests
//
//  Nacherzählen on iOS: the check on a retelling through the real runner and gates, folded into
//  the step, and what Fertig leaves behind (the day's writing, the coach's slips). The pure
//  rules are tested in DieKarteiCore (StoryRetellTests).
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct StoryRetellFlowTests {
    final class ScriptedTutor: WritingTutor {
        var modelID: String { "test/retell" }
        var users: [String] = []
        let reply: String
        init(reply: String) { self.reply = reply }
        func prepare() async -> String? { nil }
        func reply(system: String, user: String, maxTokens: Int) async throws -> String {
            if system == WritingTutorCheck.commentSystem { return "Clear and in the right order; watch your articles." }
            users.append(user)
            return reply
        }
    }

    let retelling = "Jonas hat um acht Uhr einen Termin. Er findet sein Schlüssel nicht. Er sucht in der Tasche. Dann zeigt seine Mutter unter den Tisch, und der Hund liegt dort."

    @Test func theCheckSeesOnlyTheSentencesAndItsGatesHold() async {
        let tutor = ScriptedTutor(reply: """
        1: richtig ; - ; - ; -
        2: falsch ; Er findet seinen Schlüssel nicht. ; Schlüssel is masculine, Akkusativ ; artikel
        3: falsch ; Er sucht in der Tasche und auf dem Sofa. ; added where he looked ; -
        4: unsicher ; - ; not sure about the comma ; -
        """)
        let entry = StoryRetell.checkEntry(title: "Der verlorene Schlüssel", level: .a2, text: retelling)
        var step = StoryRetell.Step()
        let runner = WritingCheckRunner()
        await runner.run(entry: entry, tutor: tutor, memoryHint: { "" }) { check, text in
            step.checked(check, text: text, points: 4)
        }
        #expect(runner.phase == .finished)
        // The tutor is never shown the story: only the learner's sentences.
        #expect(tutor.users.count == 1)
        #expect(!tutor.users[0].contains("Der verlorene"))
        let outcomes = step.check?.sentences.map(\.outcome)
        // Sentence 3's "correction" adds where he looked: content, not language, so it reads as prüfen.
        #expect(outcomes == [.ok, .fix, .unsure, .unsure])
        #expect(step.phase == .checked)
        #expect(step.ticks == [nil, nil, nil, nil])
        #expect(step.check?.score != nil)   // the Aufsatz rules ran
        #expect(StoryRetell.coachCorrections(step.check).map(\.corrected) == ["Er findet seinen Schlüssel nicht."])
    }

    @Test func theDebugTutorAnswersThroughTheRealParser() async {
        let tutor = StoryRetellCannedTutor(delay: .milliseconds(1))
        let entry = StoryRetell.checkEntry(title: "Ein Tag in Berlin", level: .a2, text: StoryRetellDebug.retelling)
        var check: WritingCheck?
        await WritingCheckRunner().run(entry: entry, tutor: tutor, memoryHint: { "" }) { c, _ in check = c }
        #expect(check?.sentences.map(\.outcome) == [.ok, .ok, .fix, .unsure])
        #expect(check?.sentences[2].corrected == "Sie gehen in den Zoo und essen eine Currywurst.")
        #expect(check?.comment?.isEmpty == false)
    }

    @Test func fertigCreditsWritingAndHandsFixesToTheCoach() {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self, LearnerProfile.self, ArchivedMemoryItem.self]))
        let check = WritingCheck(
            sentences: [
                WritingSentenceCheck(index: 0, original: "Er findet sein Schlüssel nicht.", outcome: .fix,
                                     corrected: "Er findet seinen Schlüssel nicht."),
                WritingSentenceCheck(index: 1, original: "Er sucht.", outcome: .ok),
            ],
            comment: nil, score: nil, modelID: "test", checkedAt: .now
        )
        let result = StoryRetellRecorder.finish(check: check, text: "Er findet sein Schlüssel nicht. Er sucht.",
                                                seconds: 120, feedsCoach: true, in: context)
        #expect(result.words == 7)
        #expect(result.slips == 1)
        let days = (try? context.fetch(FetchDescriptor<StudyDay>())) ?? []
        #expect(days.count == 1)
        #expect(days.first?.wordsWritten == 7)
        #expect(days.first?.writingSeconds == 120)
        let profile = LearnerMemoryService.profile(in: context)
        #expect(profile.slips.contains { $0.wrong == "sein" && $0.right == "seinen" })
        #expect(profile.sessionCount == 0)
    }

    @Test func withTheCoachOffOnlyTheDayIsCredited() {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self, LearnerProfile.self, ArchivedMemoryItem.self]))
        let check = WritingCheck(
            sentences: [WritingSentenceCheck(index: 0, original: "Er findet sein Schlüssel nicht.", outcome: .fix,
                                             corrected: "Er findet seinen Schlüssel nicht.")],
            comment: nil, score: nil, modelID: "test", checkedAt: .now
        )
        let result = StoryRetellRecorder.finish(check: check, text: "Er findet sein Schlüssel nicht.",
                                                seconds: 30, feedsCoach: false, in: context)
        #expect(result.slips == 0)
        #expect(LearnerMemoryService.profile(in: context).slips.isEmpty)
        #expect(((try? context.fetch(FetchDescriptor<StudyDay>())) ?? []).first?.wordsWritten == 5)
    }
}
