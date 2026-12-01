// Android's side of the shared course editor (iOS's ClassCourseEditorView.swift, linked): the
// course is a `ClassCourseRecord`, saved and deleted through `ClassNotesLibrary`.

@testable import DieKarteiCore
import SwiftUI

/// The course the Deutschkurs editors work on (iOS: `ClassCourse`).
typealias ClassCourseRef = ClassCourseRecord

extension ClassCourseEditorView {
    /// Today's prepare and review rows aren't on Android yet; the report uses the schedule.
    static let scheduleFooter = "The report for the teacher counts from your last session by this schedule."

    func persist(_ edit: ClassCourseEdit) -> ClassCourseRecord {
        ClassNotesLibrary.shared.save(edit, course: course?.id)
    }

    func delete(_ course: ClassCourseRecord) {
        ClassNotesLibrary.shared.delete(course: course.id)
    }
}
