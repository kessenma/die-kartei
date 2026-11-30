@testable import DieKarteiCore
import SwiftUI

// Android's loader for the streak calendar's day sheet (iOS has its own file of this name, which
// lists every saved round of the day). Here: the day's time by activity and one row per activity
// family from the day's totals (`DayDetailFacts`, shared), read off the study log.

extension DayDetailSheet {
    func loadDay() -> (exercises: [DayExercise], total: Int, slices: [TimeSlice]) {
        let calendar = Calendar.current
        guard let day = StudyLog.shared.days.first(where: {
            calendar.startOfDay(for: $0.dayStart) == calendar.startOfDay(for: dayStart)
        }) else { return ([], 0, []) }
        let slices = day.totalSeconds > 0 ? DayDetailFacts.timeSlices(day).map { TimeSlice($0) } : []
        let rows = DayDetailFacts.totals(day).map { DayExercise($0, time: day.lastActivityAt) }
        return (rows, day.totalSeconds, slices)
    }
}
