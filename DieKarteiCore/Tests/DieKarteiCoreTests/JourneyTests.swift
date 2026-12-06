import Foundation
import Testing
@testable import DieKarteiCore

/// Dein Weg's rules (`JourneyService`, `JourneyProbe`) over Android's records. iOS runs the same
/// code over its SwiftData models (JourneyService+Platform.swift maps them).
@MainActor
@Suite struct JourneyTests {
    static func day(_ key: String, cards: Int = 5) -> StudyDayRecord {
        var d = StudyDayRecord(day: key, lastActivityAt: SyncDayKey.dayStart(for: key)!)
        d["cardsReviewed"] = cards
        return d
    }

    static func archived(_ slip: LexicalSlip, reason: ArchiveReason = .mastered, daysAgo: Double,
                         now: Date) throws -> ArchivedMemoryRecord {
        let data = try JSONEncoder().encode(slip)
        return ArchivedMemoryRecord(kindRaw: MemoryKind.slip.rawValue, reasonRaw: reason.rawValue,
                                    archivedAt: now.addingTimeInterval(-daysAgo * 86_400),
                                    title: "\(slip.wrong) → \(slip.right)", subtitle: slip.note,
                                    payload: try SyncJSON(data: data))
    }

    static let slip = LexicalSlip(wrong: "den", right: "dem", note: "Dativ", lastSeen: Date(timeIntervalSince1970: 0),
                                  timesSeen: 2, sentence: "Ich helfe dem Mann", blankIndex: 2)

    static func events(days: [StudyDayRecord] = [], archived: [ArchivedMemoryRecord] = [],
                       stories: [StoryQuizAttemptRecord] = [],
                       recorded: [RecordedMilestone] = []) -> [JourneyEvent] {
        JourneyService.events(studyDays: days, attempts: [], archived: archived, badges: [],
                              storyAttempts: stories, conversations: [], recorded: recorded)
    }

    @Test func aSevenDayRunIsAMilestoneOnce() {
        let days = (1...9).map { Self.day(String(format: "2026-11-%02d", $0)) }
        let events = Self.events(days: days)
        #expect(events.filter { $0.id == "streak-7" }.count == 1)
        #expect(events.contains { $0.id == "start" })
        #expect(events.first { $0.id == "streak-7" }?.date == SyncDayKey.dayStart(for: "2026-11-07"))
        // Newest first.
        #expect(events.map(\.date) == events.map(\.date).sorted(by: >))
    }

    @Test func onlyMasteredItemsAreRows() throws {
        let now = Date()
        let kept = try Self.archived(Self.slip, daysAgo: 3, now: now)
        let aged = try Self.archived(Self.slip, reason: .agedOut, daysAgo: 3, now: now)
        let events = Self.events(archived: [kept, aged])
        #expect(events.map(\.id) == ["mastered-\(kept.id)"])
        #expect(events.first?.title == "«den → dem» gemeistert")
    }

    @Test func oneStoryRowPerLevel() {
        func quiz(_ level: String, _ correct: Int, _ title: String) -> StoryQuizAttemptRecord {
            StoryQuizAttemptRecord(storyID: UUID(), storyTitle: title, levelRaw: level, questionCount: 5,
                                   correctCount: correct, durationSeconds: 60, wasListening: false, writtenCount: 0)
        }
        let events = Self.events(stories: [quiz("A1", 5, "Eins"), quiz("A1", 4, "Zwei"), quiz("A2", 2, "Drei")])
        #expect(events.map(\.id) == ["story-A1"])
    }

    @Test func monthsGroupNewestFirst() {
        let days = ["2026-10-30", "2026-11-02"].map { Self.day($0) }
        let recorded = [RecordedMilestone(kind: .stillSolid, date: SyncDayKey.dayStart(for: "2026-11-20")!,
                                          title: "x", subtitle: "y")]
        let months = JourneyService.months(Self.events(days: days, recorded: recorded))
        #expect(months.count == 2)
        #expect(months.first?.events.first?.title == "x")
        #expect(months.last?.events.map(\.id) == ["start"])
    }

    @Test func probeNeedsAnOldMasteredSlipAndAWeekBetween() throws {
        let now = Date()
        let old = try Self.archived(Self.slip, daysAgo: 70, now: now)
        let fresh = try Self.archived(Self.slip, daysAgo: 5, now: now)
        var doc = JourneyDocument()

        #expect(JourneyProbe.pick(enabled: false, document: doc, archived: [old], now: now)?.itemID == nil)
        #expect(JourneyProbe.pick(enabled: true, document: doc, archived: [fresh], now: now)?.itemID == nil)
        let probe = try #require(JourneyProbe.pick(enabled: true, document: doc, archived: [old], now: now))
        #expect(probe.itemID == old.id)
        #expect(Set(probe.choices) == ["den", "dem"])
        #expect(probe.months == 2)
        #expect(probe.question == "Ich helfe ____ Mann")
        #expect(probe.isRight("dem") && !probe.isRight("den"))
        #expect(probe.milestone(right: true).kind == .stillSolid)
        #expect(probe.milestone(right: false).kind == .backInTraining)

        doc.probe = ProbeState(lastAskedAt: now.addingTimeInterval(-3 * 86_400))
        #expect(JourneyProbe.pick(enabled: true, document: doc, archived: [old], now: now)?.itemID == nil)
    }

    @Test func comebackWordsAreProvenAfterALapse() {
        var back = PyramidRulesTests.card("Haus", repetitions: PyramidService.provenRepetitions, lapses: 1)
        back.sortOrder = 0
        let never = PyramidRulesTests.card("Baum", repetitions: 5, lapses: 0)
        let shaky = PyramidRulesTests.card("Hund", repetitions: 1, lapses: 2)
        #expect(JourneyService.comebackWords(cards: [back, never, shaky]) == ["Haus"])
    }
}
