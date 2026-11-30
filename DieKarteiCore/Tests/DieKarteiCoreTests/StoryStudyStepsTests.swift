import Foundation
import Testing
@testable import DieKarteiCore

/// The story steps' answer parsers (StoryStudyService+Steps.swift) and the JSON salvage
/// (ModelJSON.swift), which both apps run over the tutor's answers.
@MainActor
@Suite struct StoryStudyStepsTests {
    let story = "Anna arbeitet als Ärztin im Krankenhaus. Nach der langen Nachtschicht ist Anna sehr müde."

    @Test func choiceQuestionsKeepOnlyGoodItems() {
        let raw = """
        <think>plan</think>```json
        {"questions":[
          {"question":"Wo arbeitet Anna?","options":["im Krankenhaus","in der Schule","im Krankenhaus"],"correctIndex":0,"evidence":"Anna arbeitet als Ärztin im Krankenhaus."},
          {"question":"Wer fliegt zum Mond?","options":["Anna","Tom"],"correctIndex":1,"evidence":"Tom fliegt morgen zum Mond hinauf."},
          {"question":"Wann ist Anna müde?","options":["nach der Schicht","morgens"],"correctIndex":5}
        ]}
        ```
        """
        let questions = StoryStudyService.normalizeQuestions(raw, kind: .multipleChoice, count: 3, story: story)
        #expect(questions.count == 1)
        #expect(questions.first?.options == ["im Krankenhaus", "in der Schule"])
        #expect(questions.first?.answer == "im Krankenhaus")
    }

    @Test func blanksAreMadeOrDropped() {
        #expect(StoryStudyService.ensureSingleBlank(in: "Anna arbeitet im ___.", answer: "Krankenhaus") == "Anna arbeitet im ______.")
        #expect(StoryStudyService.ensureSingleBlank(in: "Anna arbeitet im Krankenhaus.", answer: "krankenhaus") == "Anna arbeitet im ______.")
        #expect(StoryStudyService.ensureSingleBlank(in: "___ arbeitet im ___.", answer: "Anna") == nil)
        let raw = #"{"questions":[{"sentence":"Anna arbeitet im Krankenhaus.","answer":"Krankenhaus"}]}"#
        let blanks = StoryStudyService.normalizeQuestions(raw, kind: .fillInBlank, count: 2, story: story)
        #expect(blanks.map(\.question) == ["Anna arbeitet im ______."])
    }

    @Test func aTruncatedAnswerKeepsItsWholeItems() {
        let raw = #"{"questions":[{"question":"Warum ist Anna müde?","answer":"Nachtschicht."},{"question":"Wo arb"#
        let free = StoryStudyService.normalizeQuestions(raw, kind: .freeResponse, count: 3, story: story)
        #expect(free.count == 1)
        #expect(ModelJSON.extract(from: "noise ｛\"a\"：1｝ tail") == #"{"a":1}"#)
    }

    @Test func glossarySpeakersGradeAndTranslation() {
        let glossary = StoryStudyService.parseGlossary("1. die Ärztin = doctor\n- müde — tired\nnonsense line")
        #expect(glossary == [GlossaryEntry(german: "die Ärztin", english: "doctor"), GlossaryEntry(german: "müde", english: "tired")])

        let speakers = StoryStudyService.parseSpeakers(#"{"speakers":[{"name":"„Anna:","role":"Female"},{"name":"anna","role":"girl"},{"name":"Tom","role":"robot"}]}"#)
        #expect(speakers == [StorySpeaker(name: "Anna", role: .female), StorySpeaker(name: "Tom", role: .female)])

        let grade = StoryStudyService.parseGrade(#"{"score": 1, "feedback": " Close. ", "korrektur": " "}"#)
        #expect(grade == StoryStudyService.FreeResponseGrade(score: 1, feedback: "Close.", correction: nil))
        #expect(StoryStudyService.parseGrade(#"{"score": 3}"#) == nil)
        // A Gemma tutor's answer on the Android emulator, as logged.
        let gemma = StoryStudyService.parseGrade(#"{"score": 2, "feedback": "Correct!", "korrektur": "Sie kommen aus dem Garten von Toms Oma."}"#)
        #expect(gemma?.score == 2 && gemma?.correction == "Sie kommen aus dem Garten von Toms Oma.")

        #expect(StoryStudyService.parseTranslation("<think>x</think> Too short.") == nil)
        #expect(StoryStudyService.parseTranslation("Anna works as a doctor in the hospital.") != nil)
        #expect(StoryStudyService.splitCount(5, across: 3) == [2, 2, 1])
    }

    @Test func lookupsMoveARepeatToTheTop() {
        let first = GlossaryEntry.lookups([], adding: " Kilo ", english: "kilo") ?? []
        let second = GlossaryEntry.lookups(first, adding: "Morgen", english: "morning") ?? []
        let again = GlossaryEntry.lookups(second, adding: "kilo", english: "kilo") ?? []
        #expect(again.map(\.german) == ["kilo", "Morgen"])
        #expect(GlossaryEntry.lookups(again, adding: "x", english: "") == nil)
    }
}
