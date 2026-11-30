// Android's side of the shared `DiktatSetupView` (iOS's file, linked): Android has no Deutschkurs
// courses yet (task 8.4), so the course section stays hidden and Diktat reads the bundled lists.

@testable import DieKarteiCore
import SwiftUI

extension DiktatSetupView {
    func courseChoices(at level: CEFRLevel) -> [DiktatCourseChoice] { [] }

    func courseSentences(_ id: UUID, at level: CEFRLevel) -> [DiktatSentence] { [] }
}
