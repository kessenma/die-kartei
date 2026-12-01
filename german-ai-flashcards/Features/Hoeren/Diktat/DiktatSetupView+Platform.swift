//
//  DiktatSetupView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `DiktatSetupView`: the learner's active Deutschkurs courses (SwiftData)
//  and their sentences (`DiktatCourseSource`). Android's file of the same name has no courses yet.
//

import SwiftData
import SwiftUI

extension DiktatSetupView {
    /// The active courses by name, each with its sentence count at `level`.
    func courseChoices(at level: CEFRLevel) -> [DiktatCourseChoice] {
        let courses = (try? modelContext.fetch(FetchDescriptor<ClassCourse>(sortBy: [SortDescriptor(\.name)]))) ?? []
        return courses.filter { !$0.isArchived }.map { c in
            DiktatCourseChoice(id: c.id, name: c.name,
                               sentenceCount: DiktatCourseSource.sentences(for: c, level: level, context: modelContext).count)
        }
    }

    /// A course's sentences at `level`.
    func courseSentences(_ id: UUID, at level: CEFRLevel) -> [DiktatSentence] {
        var d = FetchDescriptor<ClassCourse>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        guard let course = (try? modelContext.fetch(d))?.first else { return [] }
        return DiktatCourseSource.sentences(for: course, level: level, context: modelContext)
    }
}
