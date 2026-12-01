//
//  ClassLoop+Models.swift
//  german-ai-flashcards
//
//  The SwiftData side of the loop around a session (ClassLoop.swift): the writes on a course and
//  an entry. What the stored fields mean (the schedule, the open questions, recall and the
//  teacher's corrections) is `ClassCourseFacts` / `ClassEntryFacts`, shared with Android.
//

import Foundation

extension ClassCourse {
    var meetingWeekdays: Set<Int> {
        get { ClassSchedule.weekdays(meetingWeekdaysRaw) }
        set { meetingWeekdaysRaw = ClassSchedule.raw(newValue) }
    }

    /// Adds or replaces one question; a delete is kept as a tombstone so it syncs.
    func upsert(_ question: ClassQuestion) {
        var dict = (questionsData.flatMap { try? JSONDecoder().decode([String: ClassQuestion].self, from: $0) }) ?? [:]
        var q = question
        q.at = .now
        dict[q.id] = q
        questionsData = try? JSONEncoder().encode(dict)
        updatedAt = .now
    }

    /// The entry for a given day, if one exists.
    func entry(on day: Date) -> ClassEntry? {
        let start = Calendar.current.startOfDay(for: day)
        return entries.first { Calendar.current.startOfDay(for: $0.date) == start }
    }
}

extension ClassEntry {
    var recall: [String] {
        get { recallData.flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? [] }
        set { recallData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    var teacherCorrections: [TeacherCorrection] {
        get { teacherCorrectionsData.flatMap { try? JSONDecoder().decode([TeacherCorrection].self, from: $0) } ?? [] }
        set { teacherCorrectionsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }
}
