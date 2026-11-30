import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The stories on this phone, as iOS keeps its `StudyStory` rows: `StudyStoryRecord`s in the record
/// store (they sync as iOS's rows), with the reading stretches and quiz attempts iOS logs beside
/// them (`StoryReadingSessionRecord`, `StoryQuizAttemptRecord`). The rows, the filters and the
/// reader's sections read them through `StudyStoryFacts`, the same shared code iOS runs; the
/// writes follow iOS's `StoryProgressService`.
@MainActor
@Observable
final class StoryLibrary {
    static let shared = StoryLibrary()

    /// Every finished story, newest first. A story still being written stays off the list, as on iOS.
    private(set) var stories: [StudyStoryRecord] = []
    private(set) var readings: [StoryReadingSessionRecord] = []
    private(set) var attempts: [StoryQuizAttemptRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        #if DEBUG
        seedSampleIfAsked()
        #endif
        reload()
    }

    func reload() {
        stories = (records?.records(StudyStoryRecord.self) ?? [])
            .filter(\.generationComplete)
            .sorted { $0.createdAt > $1.createdAt }
        readings = records?.records(StoryReadingSessionRecord.self) ?? []
        attempts = records?.records(StoryQuizAttemptRecord.self) ?? []
    }

    func story(_ id: UUID) -> StudyStoryRecord? { stories.first { $0.id == id } }

    /// `storyID → seconds read`, for the list rows.
    var secondsByStory: [UUID: Int] { StoryReadingTotals.secondsByStory(readings) }

    func save(_ story: StudyStoryRecord) {
        do {
            try records?.put(story)
        } catch {
            logger.error("StoryLibrary: could not save the story: \(error)")
        }
        reload()
    }

    /// A story the tutor is writing (`StoryWriter`'s save). Kept only once it's complete, as iOS
    /// keeps only finished stories (it deletes a stopped or failed one; here it's never written).
    /// Once the story is in the library, a later save (the English, the key points) adds just
    /// that, over whatever the reader changed in between.
    func saveWritten(_ record: StudyStoryRecord) {
        guard record.generationComplete else { return }
        guard var stored = story(record.id) else {
            save(record)
            return
        }
        if stored.englishText?.isEmpty != false, record.englishText?.isEmpty == false {
            stored.englishText = record.englishText
        }
        if stored.keyPoints.isEmpty, !record.keyPoints.isEmpty {
            stored.setKeyPoints(record.keyPoints)
        }
        save(stored)
    }

    /// iOS's list delete: the story goes; its reading and quiz rows stay (they outlive it there too).
    func delete(_ story: StudyStoryRecord) {
        do {
            try records?.delete(story)
        } catch {
            logger.error("StoryLibrary: could not delete the story: \(error)")
        }
        reload()
    }

    /// iOS's `StoryProgressService.recordReading`: a stretch shorter than the minimum isn't kept
    /// (nil, so the reader hands the time back to its timer); a kept one counts toward the day
    /// when the learner's setting says so.
    @discardableResult
    func recordReading(story: StudyStoryRecord, seconds: Int, wasListening: Bool, lookups: Int,
                       wordsSaved: Int) -> StoryReadingSessionRecord? {
        guard seconds >= StoryProgressService.minRecordedSeconds else { return nil }
        var session = StoryReadingSessionRecord(
            storyID: story.id, storyTitle: story.title, levelRaw: story.levelRaw, seconds: seconds,
            wasListening: wasListening, lookups: lookups, wordsSaved: wordsSaved
        )
        session.wordsRead = StoryProgressService.estimatedWordsRead(storyWords: story.wordCount, seconds: seconds)
        do {
            try records?.put(session)
        } catch {
            logger.error("StoryLibrary: could not save the reading: \(error)")
        }
        if LearnerSettings.shared.storyTimeCountsTowardStreak {
            StudyLog.shared.record(.storyReading(seconds))
        }
        reload()
        return session
    }

    /// iOS's quiz finish (`StoryQuizBox.finishQuiz` → `StoryProgressService.recordQuiz`): the
    /// story's best score and mode, the attempt, the day's questions and their time.
    func recordQuiz(story: StudyStoryRecord, questionCount: Int, correctCount: Int, durationSeconds: Int,
                    wasListening: Bool, writtenCount: Int) {
        var updated = self.story(story.id) ?? story
        updated.bestScore = max(updated.bestScore ?? 0, StoryQuizScore.percent(correct: correctCount, of: questionCount))
        updated.lastStudiedAsListening = wasListening
        do {
            try records?.put(updated)
            if questionCount > 0 {
                try records?.put(StoryQuizAttemptRecord(
                    storyID: story.id, storyTitle: updated.title, levelRaw: updated.levelRaw,
                    questionCount: questionCount, correctCount: correctCount, durationSeconds: durationSeconds,
                    wasListening: wasListening, writtenCount: writtenCount
                ))
            }
        } catch {
            logger.error("StoryLibrary: could not save the quiz: \(error)")
        }
        if questionCount > 0 {
            StudyLog.shared.record(.storyQuestions(questionCount), seconds: durationSeconds)
        }
        reload()
    }

    /// Seconds already logged against one story, the reader's running total.
    func secondsRead(storyID: UUID) -> Int {
        readings.filter { $0.storyID == storyID }.reduce(0) { $0 + $1.seconds }
    }

    #if DEBUG
    /// Debug builds: `debug.seedStory` in the app's defaults puts a sample story in the library once
    /// (stories come from the tutor, which needs a downloaded model; this lets a fresh emulator show
    /// the list and reader). Removed after use.
    private func seedSampleIfAsked() {
        guard let records, UserDefaults.standard.bool(forKey: "debug.seedStory") else { return }
        UserDefaults.standard.removeObject(forKey: "debug.seedStory")
        try? records.put(StorySample.make())
    }
    #endif
}

#if DEBUG
/// The debug sample story (`debug.seedStory`): an A2 dialogue with a glossary, key points and one
/// question of each kind.
enum StorySample {
    static func make(now: Date = Date()) -> StudyStoryRecord {
        var story = StudyStoryRecord(topic: "Auf dem Wochenmarkt", level: .a2, genre: .dialog, createdAt: now)
        story.title = "Samstag auf dem Markt"
        story.storyText = """
        Anna: Guten Morgen! Was kosten die Äpfel heute?

        Tom: Guten Morgen! Ein Kilo kostet zwei Euro. Sie sind ganz frisch, aus dem Garten meiner Oma.

        Anna: Dann nehme ich zwei Kilo. Haben Sie auch Birnen?

        Tom: Leider nicht. Die Birnen sind schon alle weg. Aber probieren Sie doch die Pflaumen!

        Anna: Gern. Mmh, die sind wirklich süß. Ich nehme ein Pfund. Wie viel macht das zusammen?

        Tom: Das macht fünf Euro fünfzig. Schönes Wochenende!
        """
        story.englishText = """
        Anna: Good morning! How much are the apples today?

        Tom: Good morning! A kilo costs two euros. They're very fresh, from my grandma's garden.

        Anna: Then I'll take two kilos. Do you have pears too?

        Tom: Sadly not. The pears are all gone already. But do try the plums!

        Anna: Gladly. Mmm, they're really sweet. I'll take a pound. How much is that altogether?

        Tom: That's five euros fifty. Have a nice weekend!
        """
        story.setGlossary([
            GlossaryEntry(german: "die Birne", english: "pear"),
            GlossaryEntry(german: "die Pflaume", english: "plum"),
            GlossaryEntry(german: "probieren", english: "to try, to taste"),
            GlossaryEntry(german: "das Pfund", english: "pound (500 g)"),
        ])
        story.setQuestions([
            StoryQuestion(kind: .multipleChoice, question: "Was kostet ein Kilo Äpfel?",
                          options: ["zwei Euro", "fünf Euro", "ein Euro"], correctIndex: 0,
                          answer: "zwei Euro", evidence: "Ein Kilo kostet zwei Euro."),
            StoryQuestion(kind: .fillInBlank, question: "Die Birnen sind schon alle ______.", options: [],
                          correctIndex: nil, answer: "weg", evidence: "Die Birnen sind schon alle weg."),
            StoryQuestion(kind: .fillInBlankChoices, question: "Aber probieren Sie doch die ______!",
                          options: ["Pflaumen", "Birnen", "Äpfel"], correctIndex: 0, answer: "Pflaumen",
                          evidence: "Aber probieren Sie doch die Pflaumen!"),
            StoryQuestion(kind: .freeResponse, question: "Woher kommen die Äpfel?", options: [], correctIndex: nil,
                          answer: "Aus dem Garten von Toms Oma.",
                          evidence: "Sie sind ganz frisch, aus dem Garten meiner Oma."),
        ])
        story.setSpeakers([StorySpeaker(name: "Anna", role: .female), StorySpeaker(name: "Tom", role: .male)])
        story.setKeyPoints(["Anna buys fruit at a market stall.", "The pears are sold out.",
                            "She buys apples and plums for 5.50 euros."])
        story.generationComplete = true
        return story
    }
}
#endif
