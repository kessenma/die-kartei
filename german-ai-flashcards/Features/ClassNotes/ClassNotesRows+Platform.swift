//
//  ClassNotesRows+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared Deutschkurs rows (ClassNotesRows.swift): the rows built from the
//  SwiftData models, and the help sheet's handout line (PDF and photo intake, double-tap lookups).
//

import SwiftUI

extension ClassCourseRow {
    init(course: ClassCourse, deck: SavedDeck? = nil) {
        self.init(course: course, entryCount: course.entries.count, openHomeworkCount: course.openHomework.count,
                  deckCardCount: deck?.cards.count ?? 0)
    }
}

extension ClassEntryRow {
    init(entry: ClassEntry, showsCourse: Bool = false) {
        self.init(entry: entry, title: entry.displayTitle, courseName: showsCourse ? entry.course?.name : nil,
                  materialCount: entry.materials.count)
    }
}

extension ClassMaterialRow {
    init(material: ClassMaterial, showsEntry: Bool = false, pairedDeckName: String? = nil) {
        let entry = showsEntry ? material.entry : nil
        self.init(material: material, entryDateLine: entry?.dateLine, courseName: entry?.course?.name,
                  pairedDeckName: pairedDeckName)
    }
}

extension ClassNotesHelpSheet {
    static let handoutsHelp = "A PDF, a photo of a page, or pasted text, filed under the day's entry. Read it word by word; double-tap what you don't know and save it."
}
