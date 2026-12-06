//
//  ClassEntryEditorView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared entry editor (ClassEntryEditorView.swift): the courses and the entry are
//  SwiftData models, read and saved through the view's model context.
//

import SwiftData
import SwiftUI

/// The entry the Deutschkurs editor works on (Android: its entry record).
typealias ClassEntryRef = ClassEntry

extension ClassEntryEditorView {
    /// Every course, in the hub's order.
    var allCourses: [ClassCourse] {
        (try? modelContext.fetch(FetchDescriptor<ClassCourse>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    func courseName(of entry: ClassEntry) -> String? { entry.course?.name }

    /// The editor's Save: the entry written (or inserted under the picked course, or under one
    /// created inline when there was none), its course bumped to the top of the hub.
    func persist(_ edit: ClassEntryEdit) -> ClassEntry {
        let target: ClassEntry
        if let entry {
            target = entry
        } else {
            target = ClassEntry(date: edit.date)
            modelContext.insert(target)
        }
        target.apply(edit)

        if entry == nil {
            let owner = resolveCourse()
            target.course = owner
            owner.updatedAt = .now
            lastCourseID = owner.id.uuidString
        } else if let owner = target.course {
            owner.updatedAt = .now
        }
        target.updatedAt = .now
        try? modelContext.save()
        return target
    }

    /// The picked course, or the one created inline when there was none.
    private func resolveCourse() -> ClassCourse {
        if let selectedCourseID, let picked = courses.first(where: { $0.id == selectedCourseID }) {
            return picked
        }
        if let first = courses.first { return first }
        let created = ClassCourse(name: ClassNotesLists.courseName(newCourseName), kind: newCourseKind)
        created.sortOrder = ClassNotesLists.nextSortOrder(allCourses.map(\.sortOrder))
        modelContext.insert(created)
        return created
    }
}
