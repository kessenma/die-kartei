//
//  ClassNotes+Edits.swift
//  german-ai-flashcards
//
//  The editors' Save on the SwiftData models: the core's `ClassCourseEdit` / `ClassEntryEdit`
//  (ClassNotesLists.swift) written onto a `ClassCourse` / `ClassEntry`, as Android writes them onto
//  its course records (ClassRecords+Facts.swift).
//

import Foundation

extension ClassCourse {
    func apply(_ edit: ClassCourseEdit) {
        name = edit.name
        kindRaw = edit.kindRaw
        teacher = edit.teacher
        teacherEmail = edit.teacherEmail
        courseURL = edit.courseURL
        goal = edit.goal
        levelRaw = edit.levelRaw
        startDate = edit.startDate
        endDate = edit.endDate
        isArchived = edit.isArchived
        meetingWeekdaysRaw = edit.meetingWeekdaysRaw
        meetingMinutes = edit.meetingMinutes
        nextSessionAt = edit.nextSessionAt
        updatedAt = .now
    }
}

extension ClassEntry {
    /// The entry's own fields; the course link and its `updatedAt` are the caller's.
    func apply(_ edit: ClassEntryEdit) {
        date = edit.date
        title = edit.title
        notes = edit.notes
        grammarFocusRaws = edit.grammarFocusRaws
        topics = edit.topics
        setWords(edit.words)
        homework = edit.homework
        homeworkDue = edit.homeworkDue
        if edit.clearsHomeworkDone { homeworkDone = false }
    }
}
