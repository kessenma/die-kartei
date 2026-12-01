//
//  ClassEntry.swift
//  german-ai-flashcards
//
//  One class session as the learner logged it: the date, what grammar and topics were covered,
//  the new words, free notes, the homework, and any handouts brought over. The page of a
//  notebook, dated, filed under its course. The tutors will read `tutorContext` later; this pass
//  only records it.
//
//  Every property is defaulted or set in `init` so the entity is an additive migration (the app's
//  container deletes the store when a migration fails).
//

import Foundation
import SwiftData

@Model
final class ClassEntry {
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    /// The day of the class, normalized to the start of the day so "today's entry" is an equality
    /// and week grouping is stable.
    var date: Date
    /// "Kapitel 4 · Wechselpräpositionen". Optional; `displayTitle` falls back to the week or date.
    var title: String = ""
    var notes: String = ""
    /// Raw `GrammarFocus` values the class covered.
    var grammarFocusRaws: [String] = []
    /// Free-text themes ("Wohnen", "Im Restaurant").
    var topics: [String] = []
    /// Encoded `[ClassWord]`.
    var wordsData: Data? = nil
    var homework: String = ""
    var homeworkDue: Date? = nil
    var homeworkDone: Bool = false
    /// Encoded `[String]`: the three things the learner recalled after class, before any quiz
    /// (roadmap item 13). Nil until they do.
    var recallData: Data? = nil
    /// Encoded `[TeacherCorrection]`: what I said, what she said instead (item 17).
    var teacherCorrectionsData: Data? = nil

    var course: ClassCourse? = nil

    @Relationship(deleteRule: .cascade, inverse: \ClassMaterial.entry)
    var materials: [ClassMaterial] = []

    init(date: Date, title: String = "", createdAt: Date = .now) {
        self.id = UUID()
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.date = Calendar.current.startOfDay(for: date)
        self.title = title
    }

    // MARK: Derived (the rest is `ClassEntryFacts`, ClassNotesFacts.swift)

    var grammarFoci: [GrammarFocus] {
        get { grammarFocusRaws.compactMap { GrammarFocus(rawValue: $0) } }
        set { grammarFocusRaws = newValue.map(\.rawValue) }
    }

    var words: [ClassWord] {
        guard let wordsData else { return [] }
        return (try? JSONDecoder().decode([ClassWord].self, from: wordsData)) ?? []
    }

    func setWords(_ words: [ClassWord]) {
        wordsData = words.isEmpty ? nil : try? JSONEncoder().encode(words)
        updatedAt = .now
    }

    /// The title, else "Woche N" in a dated course, else the date.
    var displayTitle: String { displayTitle(courseStart: course?.startDate) }

    /// Short chips for a list row: the first grammar point (+ how many more), words, handouts.
    var summaryParts: [String] { summaryParts(materialCount: materials.count) }

    var summaryLine: String { summaryParts.joined(separator: " · ") }

    /// The entry rendered for a tutor prompt: what the class covered, in the labels the tutors
    /// already use, capped so a fortnight of entries fits a context window. Not injected anywhere
    /// yet; the follow-on that feeds class notes to the conversation will read this.
    var tutorContext: String {
        var lines: [String] = []
        var header = "Unterricht am \(date.formatted(date: .long, time: .omitted))"
        if let course { header += " (\(course.name))" }
        if !trimmedTitle.isEmpty { header += ": \(trimmedTitle)" }
        lines.append(header)
        let foci = grammarFoci
        if !foci.isEmpty {
            lines.append("Grammatik: " + foci.map(\.germanLabel).joined(separator: ", "))
        }
        if !topics.isEmpty {
            lines.append("Themen: " + topics.joined(separator: ", "))
        }
        let words = words
        if !words.isEmpty {
            lines.append("Neue Wörter: " + words.prefix(30).map {
                $0.english.isEmpty ? $0.german : "\($0.german) (\($0.english))"
            }.joined(separator: ", "))
        }
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNotes.isEmpty {
            lines.append("Notizen: " + String(trimmedNotes.prefix(600)))
        }
        if hasOpenHomework {
            lines.append("Hausaufgabe: " + String(homework.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)))
        }
        return String(lines.joined(separator: "\n").prefix(2000))
    }
}

extension ClassEntry: ClassEntryFacts {}

// `ClassWord` is in ClassNotesTypes.swift (shared with Android).
