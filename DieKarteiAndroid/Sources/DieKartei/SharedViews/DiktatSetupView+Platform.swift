// Android's side of the shared `DiktatSetupView` (iOS's file, linked): the learner's active
// Deutschkurs courses (`ClassNotesLibrary`) and their sentences, by the core's
// `DiktatCourseSentences` as iOS's `DiktatCourseSource` reads them.

@testable import DieKarteiCore
import SwiftUI

extension DiktatSetupView {
    /// The active courses by name, each with its sentence count at `level`.
    func courseChoices(at level: CEFRLevel) -> [DiktatCourseChoice] {
        let library = ClassNotesLibrary.shared
        return library.activeCourses.sorted { $0.courseName < $1.courseName }.map { c in
            DiktatCourseChoice(id: c.id, name: c.courseName,
                               sentenceCount: library.diktatSentences(courseID: c.id, level: level).count)
        }
    }

    /// A course's sentences at `level`.
    func courseSentences(_ id: UUID, at level: CEFRLevel) -> [DiktatSentence] {
        ClassNotesLibrary.shared.diktatSentences(courseID: id, level: level)
    }
}
