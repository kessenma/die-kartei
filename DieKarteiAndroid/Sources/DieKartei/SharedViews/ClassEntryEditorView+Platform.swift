// Android's side of the shared entry editor (iOS's ClassEntryEditorView.swift, linked): the
// courses and the entry are records in `ClassNotesLibrary`.

@testable import DieKarteiCore
import SwiftUI

/// The entry the Deutschkurs editor works on (iOS: `ClassEntry`).
typealias ClassEntryRef = ClassEntryRecord

extension ClassEntryEditorView {
    /// Every course, in the hub's order.
    var allCourses: [ClassCourseRecord] { ClassNotesLibrary.shared.courses }

    func courseName(of entry: ClassEntryRecord) -> String? {
        ClassNotesLibrary.shared.course(entry.course)?.courseName
    }

    /// The editor's Save, as iOS's: the entry written, or filed under the picked course (or the
    /// first, or one created inline when there is none); its course bumped.
    func persist(_ edit: ClassEntryEdit) -> ClassEntryRecord {
        let library = ClassNotesLibrary.shared
        if let entry, let courseID = entry.course {
            return library.save(edit, entry: entry.id, courseID: courseID)
        }
        let owner: ClassCourseRecord
        if let selectedCourseID, let picked = courses.first(where: { $0.id == selectedCourseID }) {
            owner = picked
        } else if let first = courses.first {
            owner = first
        } else {
            var created = ClassCourseRecord(courseName: ClassNotesLists.courseName(newCourseName), kindRaw: newCourseKind.rawValue)
            created.sortOrder = ClassNotesLists.nextSortOrder(allCourses.map(\.sortOrder))
            owner = library.save(created)
        }
        lastCourseID = owner.id.uuidString
        return library.save(edit, entry: nil, courseID: owner.id)
    }
}
