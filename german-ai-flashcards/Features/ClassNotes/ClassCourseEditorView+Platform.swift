//
//  ClassCourseEditorView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared course editor (ClassCourseEditorView.swift): the course is a SwiftData
//  `ClassCourse`, saved and deleted through the view's model context.
//

import SwiftData
import SwiftUI

/// The course the Deutschkurs editors work on (Android: its course record).
typealias ClassCourseRef = ClassCourse

extension ClassCourseEditorView {
    static let scheduleFooter = "With a schedule, Today helps you prepare the day before, review the same day, and brings up the questions you saved for the teacher."

    /// The editor's Save: the course updated, or a new one inserted after every other.
    func persist(_ edit: ClassCourseEdit) -> ClassCourse {
        let target: ClassCourse
        if let course {
            target = course
        } else {
            target = ClassCourse(name: edit.name, kind: ClassCourseKind(rawValue: edit.kindRaw) ?? .course)
            let courses = (try? modelContext.fetch(FetchDescriptor<ClassCourse>())) ?? []
            target.sortOrder = ClassNotesLists.nextSortOrder(courses.map(\.sortOrder))
            modelContext.insert(target)
        }
        target.apply(edit)
        try? modelContext.save()
        return target
    }

    /// Delete the course with every entry and handout; its deck stays.
    func delete(_ course: ClassCourse) {
        ClassEntryStore.delete(course, context: modelContext)
        try? modelContext.save()
    }
}
