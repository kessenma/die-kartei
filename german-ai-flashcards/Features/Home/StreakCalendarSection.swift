//
//  StreakCalendarSection.swift
//  german-ai-flashcards
//
//  iOS's streak calendar section for the Home hub: reads the `StudyDay` log and hands it to the
//  shared section (StreakCalendarView.swift). The Android app has its own section of this name,
//  over its study log.
//

import SwiftUI
import SwiftData

struct StreakCalendarSection: View {
    @Query(sort: \StudyDay.dayStart) private var studyDays: [StudyDay]
    /// PROTOTYPE (Phase 8a): this week's strip only, tap → the month (`HomeLayout`).
    var compact: Bool = false

    init(compact: Bool = false) {
        self.compact = compact
    }

    var body: some View {
        StreakCalendarSectionBody(log: StreakLog(studyDays), compact: compact)
    }
}
