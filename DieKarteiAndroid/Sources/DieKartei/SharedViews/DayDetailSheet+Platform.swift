@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

// Android's loader for the streak calendar's day sheet (iOS has its own file of this name). As
// iOS: one row per round saved that day, worded by the shared `DayRoundRows` (conversations,
// matching, der/die/das and preposition rounds, Hören, the Kasus path, story reading and quizzes)
// at the time it was saved, under the day's time by activity. Android saves no per-session row for
// flashcards (iOS's `QuizResult`) or the Spiele, so an activity family the day's totals count
// that no round stands for keeps its totals row (`DayDetailFacts.totals`) at the day's last
// activity; on a day with no rounds at all that is iOS's fallback.

extension DayDetailSheet {
    func loadDay() -> (exercises: [DayExercise], total: Int, slices: [TimeSlice]) {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: dayStart)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return ([], 0, []) }
        let onDay = { (date: Date) in date >= start && date < end }

        var rows: [DayRoundRow] = []
        for chat in ChatHistory.shared.chats where onDay(chat.createdAt) {
            rows.append(DayRoundRows.conversation(createdAt: chat.createdAt, title: chat.title))
        }
        for r in MatchingHistory.shared.rounds where onDay(r.date) {
            rows.append(DayRoundRows.matching(r, date: r.date))
        }
        for r in ArticleHistory.shared.rounds where onDay(r.date) {
            rows.append(DayRoundRows.article(r, topic: r.topic))
        }
        for r in PrepositionHistory.shared.rounds where onDay(r.date) {
            rows.append(DayRoundRows.preposition(r, topic: r.topic))
        }
        for r in HoerenHistory.shared.rounds where onDay(r.date) {
            if let row = DayRoundRows.hoeren(r) { rows.append(row) }
        }
        // Android has no tutor-written Kasus stories yet: a story round's title is the bank's.
        for r in KasusRounds.shared.rounds where onDay(r.date) {
            rows.append(DayRoundRows.kasus(r) { KasusStoryBank.bundled.story(id: r.storyID)?.title })
        }
        for r in StoryLibrary.shared.readings where onDay(r.date) {
            rows.append(DayRoundRows.reading(r))
        }
        for q in StoryLibrary.shared.attempts where onDay(q.date) {
            rows.append(DayRoundRows.storyQuiz(q))
        }
        var exercises = rows.map { DayExercise($0) }

        guard let day = StudyLog.shared.days.first(where: { calendar.startOfDay(for: $0.dayStart) == start }) else {
            return (exercises.sorted { $0.time < $1.time }, 0, [])
        }
        let shown = Set(rows.compactMap(\.family))
        exercises += DayDetailFacts.totals(day)
            .filter { !shown.contains($0.kind) }
            .map { DayExercise($0, time: day.lastActivityAt) }
        let slices = day.totalSeconds > 0 ? DayDetailFacts.timeSlices(day).map { TimeSlice($0) } : []
        return (exercises.sorted { $0.time < $1.time }, day.totalSeconds, slices)
    }
}
