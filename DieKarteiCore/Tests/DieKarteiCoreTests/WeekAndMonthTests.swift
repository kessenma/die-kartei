import Foundation
import Testing
@testable import DieKarteiCore

/// This Week (`WeekInReviewService`), the weekly journey snapshot (`ProgressSnapshotLog`) and the
/// Monatsbericht (`MonthlyNoteBuilder`), over Android's records. iOS runs the same code over its
/// SwiftData models.
@MainActor
@Suite(.serialized) struct WeekAndMonthTests {
    static func daysAgo(_ back: Int, _ counts: [String: Int]) -> StudyDayRecord {
        GamificationRulesTests.daysAgo(back, counts)
    }

    static func chat(daysAgo back: Int, reviewed: [String]) -> ChatConversationRecord {
        var record = ChatConversationRecord(modelRaw: "x", createdAt: Date().addingTimeInterval(-Double(back) * 86_400 - 60))
        var summary = ConversationSummary(strengths: [], improvements: [], patternNote: "", wordsPracticed: [],
                                          correctionCount: 0, turnCount: 6, generatedAt: Date())
        summary.spacedReviews = reviewed
        record.summary = try? SyncJSON(encoding: summary)
        return record
    }

    @Test func weekComparesWithThePriorWeek() {
        let days = [Self.daysAgo(0, ["cardsReviewed": 30]), Self.daysAgo(2, ["grammarExercises": 4, "conversations": 1]),
                    Self.daysAgo(9, ["cardsReviewed": 10])]
        let chats = [Self.chat(daysAgo: 1, reviewed: ["Hund", "hund", "Katze"]), Self.chat(daysAgo: 10, reviewed: ["Maus"])]
        let week = WeekInReviewService.summary(days: days, conversations: chats)
        #expect(week.activeDays == 2)
        #expect(week.cardsReviewed == 30)
        #expect(week.grammarExercises == 4)
        #expect(week.conversations == 1)
        #expect(week.wordsRetained == 2)
        #expect(week.prevActiveDays == 1)
        #expect(week.prevCardsReviewed == 10)
        #expect(week.prevWordsRetained == 1)
        #expect(week.headline == "Cards reviewed up 3× this week")
        #expect(week.hasActivity && week.hadPriorActivity)
    }

    @Test func recapNamesTheShakiestStructures() {
        let skill = { (s: Double) in GrammarSkill(struggle: s, lastSeen: Date(), samples: []) }
        let focuses = WeekInReviewService.weakFocuses(["dativ": skill(0.6), "akkusativ": skill(0.3),
                                                       "perfekt": skill(0.1), "genitiv": skill(0.9), "artikel": skill(0.4)])
        #expect(focuses == [.genitiv, .dativ, .artikel])
        #expect(WeekInReviewService.recapSubtitle([]) == "A guided chat revisiting your recent words")
    }

    @Test func snapshotsRecordWeeklyAndTheNoteReadsAMonth() throws {
        let saved = ProgressSnapshotStore.baseDirectory
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("snap-\(UUID().uuidString)")
        ProgressSnapshotStore.baseDirectory = folder
        ProgressSnapshotStore.resetCache()
        defer {
            try? FileManager.default.removeItem(at: folder)
            ProgressSnapshotStore.baseDirectory = saved
            ProgressSnapshotStore.resetCache()
        }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(ProgressSnapshotLog.isDue(now: start))
        var first = PyramidSnapshot()
        first.learnedA1Words = 10
        first.a1WordGoal = 100
        var card = CardRecord(deck: nil, germanWord: "Hund", englishTranslation: "dog", sortOrder: 0)
        card.lapses = 1
        card.repetitions = 3
        let level = ExperienceService.level(for: [StudyDayRecord]())
        ProgressSnapshotLog.record(snapshot: first, wellHeldConversations: 0, streak: 1, level: level,
                                   grammar: ["dativ": GrammarSkill(struggle: 0.5, lastSeen: start, samples: [])],
                                   cards: [card], now: start)
        // The first run seeds the comeback word silently.
        #expect(ProgressSnapshotStore.document().milestones.isEmpty)
        #expect(ProgressSnapshotStore.document().seenComebackWords == ["hund"])
        #expect(!ProgressSnapshotLog.isDue(now: start.addingTimeInterval(6 * 86_400)))
        #expect(MonthlyNoteBuilder.note(snapshots: ProgressSnapshotStore.document().snapshots, now: start) == nil)

        let later = start.addingTimeInterval(28 * 86_400)
        #expect(ProgressSnapshotLog.isDue(now: later))
        var second = first
        second.learnedA1Words = 40
        ProgressSnapshotLog.record(snapshot: second, wellHeldConversations: 2, streak: 5, level: level,
                                   grammar: ["dativ": GrammarSkill(struggle: 0.1, lastSeen: later, samples: [])],
                                   cards: [card], now: later)
        // Read back from the file, as the next launch would.
        ProgressSnapshotStore.resetCache()
        let snapshots = ProgressSnapshotStore.document().snapshots
        #expect(snapshots.count == 2)
        let note = try #require(MonthlyNoteBuilder.note(snapshots: snapshots, now: later))
        #expect(note.better.contains("Wortschatz A1: +30% of the layer, earned"))
        #expect(note.better.contains("30 more Goethe words learned (A1 30, A2 0)"))
        #expect(note.better.contains("2 more conversations held well"))
        #expect(note.better.contains("No longer shaky: \(GrammarFocus.dativ.germanLabel)"))
        #expect(note.next.contains("Keep building Fundament, the lowest layer not yet full."))
    }
}

/// The day sheet's round rows (`DayRoundRows`), as both apps list them.
@MainActor
@Suite struct DayRoundRowsTests {
    @Test func roundsReadAsOnIOS() {
        let article = ArticleRoundRecord(date: Date(timeIntervalSince1970: 0), topic: "Küche",
                                         questionCount: 12, firstTryCount: 9, durationSeconds: 48)
        let row = DayRoundRows.article(article, topic: article.topic)
        #expect(row.title == "Der · Die · Das · Küche")
        #expect(row.subtitle == "12 nouns · 9/12 first try · 48s")
        #expect(row.tint == .accent(.indigo))
        #expect(row.family == .grammar)

        let chat = DayRoundRows.conversation(createdAt: Date(), title: "")
        #expect(chat.title == "Conversation")
        #expect(chat.family == .conversation)

        let quiz = StoryQuizAttemptRecord(storyID: UUID(), storyTitle: "Neuer Job", levelRaw: "A1", questionCount: 5,
                                          correctCount: 4, durationSeconds: 0, wasListening: false, writtenCount: 0)
        #expect(DayRoundRows.storyQuiz(quiz).title == "Fragen · Neuer Job")
        #expect(DayRoundRows.storyQuiz(quiz).subtitle == "5 questions · 80%")
    }
}
