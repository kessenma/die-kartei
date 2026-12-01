//
//  ClassNotesTypes.swift
//  german-ai-flashcards
//
//  The Deutschkurs value types, out of the SwiftData model files so Android's course records use
//  them too: a course's kind, a handout's source, a word the class introduced, and the week
//  arithmetic a dated course labels its entries with. Foundation only (DieKarteiCore).
//  `ClassCourse.Kind` and `ClassMaterial.SourceKind` are typealiases for the first two.
//

import Foundation

/// What a course is (`ClassCourse.Kind`).
enum ClassCourseKind: String, CaseIterable, Identifiable {
    case course, tutor, selfStudy

    var id: String { rawValue }

    var label: String {
        switch self {
        case .course:    "Course"
        case .tutor:     "Private tutor"
        case .selfStudy: "On my own"
        }
    }

    var systemImage: String {
        switch self {
        case .course:    "person.3.fill"
        case .tutor:     "person.fill"
        case .selfStudy: "book.closed.fill"
        }
    }

    /// One line under the picker in the course editor.
    var blurb: String {
        switch self {
        case .course:    "A class with a term: a university semester or quarter, a Volkshochschule or Goethe-Institut course."
        case .tutor:     "One-to-one sessions, usually built around a goal rather than a syllabus."
        case .selfStudy: "A textbook or a plan you follow yourself."
        }
    }
}

/// Where a handout came from (`ClassMaterial.SourceKind`).
enum ClassMaterialSourceKind: String, CaseIterable {
    case pdf, photo, paste
    /// Brought over from the app: an AI-written story, or a web page studied as a paper.
    case story, link

    var label: String {
        switch self {
        case .pdf:   "PDF file"
        case .photo: "Photo"
        case .paste: "Pasted text"
        case .story: "Story"
        case .link:  "Web page"
        }
    }

    var systemImage: String {
        switch self {
        case .pdf:   "doc.richtext"
        case .photo: "camera"
        case .paste: "doc.on.clipboard"
        case .story: "book.pages"
        case .link:  "link"
        }
    }

    /// The kind a kept original implies: a PDF or a photo, else text.
    static func forFile(_ fileName: String?) -> ClassMaterialSourceKind {
        switch fileName.map({ ($0 as NSString).pathExtension.lowercased() }) {
        case "pdf": .pdf
        case "jpg", "jpeg", "png": .photo
        default: .paste
        }
    }
}

/// The week arithmetic of a dated course (`ClassCourse.weekNumber(of:start:calendar:)` and
/// friends forward here).
nonisolated enum ClassCourseDates {
    /// The week of a course starting on `start` that `date` falls in, counted from the start of the
    /// calendar week that holds `start`. Nil before the course began.
    static func weekNumber(of date: Date, start: Date, calendar: Calendar) -> Int? {
        let firstWeek = calendar.dateInterval(of: .weekOfYear, for: start)?.start
            ?? calendar.startOfDay(for: start)
        let days = calendar.dateComponents([.day], from: firstWeek, to: calendar.startOfDay(for: date)).day ?? 0
        guard days >= 0 else { return nil }
        return days / 7 + 1
    }

    /// The end date that makes a course starting on `start` run `weeks` weeks: the last day of its
    /// `weeks`-th calendar week. The exact inverse of `weeks(start:end:calendar:)`; counting from
    /// `start` itself instead would make a course that starts mid-week one week too long.
    static func endDate(start: Date, weeks: Int, calendar: Calendar) -> Date {
        let firstWeek = calendar.dateInterval(of: .weekOfYear, for: start)?.start
            ?? calendar.startOfDay(for: start)
        let lastDay = calendar.date(byAdding: .day, value: max(1, weeks) * 7 - 1, to: firstWeek) ?? start
        return max(calendar.startOfDay(for: lastDay), calendar.startOfDay(for: start))
    }

    /// How many weeks a course from `start` to `end` runs, by the same count as `totalWeeks`.
    static func weeks(start: Date, end: Date, calendar: Calendar) -> Int {
        max(1, weekNumber(of: max(end, start), start: start, calendar: calendar) ?? 1)
    }
}

// MARK: - Words

/// A word the class introduced, as the learner wrote it down. `english` may be empty when the
/// learner only caught the German; those wait for a translation before they become cards.
nonisolated struct ClassWord: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var german: String
    var english: String = ""
    /// Saved into the course's deck already (the row shows a check).
    var addedToDeck: Bool = false

    var trimmedGerman: String { german.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedEnglish: String { english.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Both halves present, so it can be a card.
    var isComplete: Bool { !trimmedGerman.isEmpty && !trimmedEnglish.isEmpty }
    /// How words are matched against each other and the deck: article stripped, lowercased.
    var key: String { ClassWord.key(trimmedGerman) }

    static func key(_ german: String) -> String { CardKind.matchKey(german) }

    /// Parse a pasted vocabulary list, one word per line: `der Tisch – table`, `gehen = to go`,
    /// `Buch: book`, `Haus<tab>house`, or a bare German word. Leading bullets and numbers are
    /// dropped; duplicates (by `key`) keep their first line.
    static func parseList(_ raw: String) -> [ClassWord] {
        let separators = ["\t", " – ", " — ", " = ", "=", " - ", ": "]
        var out: [ClassWord] = []
        var seen = Set<String>()
        for line in raw.components(separatedBy: .newlines) {
            let cleaned = line
                .replacingOccurrences(of: #"^\s*(?:[-•*·]|\d+[.)])\s*"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty else { continue }
            var german = cleaned
            var english = ""
            for separator in separators {
                if let range = cleaned.range(of: separator) {
                    german = String(cleaned[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                    english = String(cleaned[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                    break
                }
            }
            let word = ClassWord(german: german, english: english)
            guard word.trimmedGerman.count >= 2, !seen.contains(word.key) else { continue }
            seen.insert(word.key)
            out.append(word)
        }
        return out
    }

    /// Fold a pasted list into an editor's rows: new keys appended, an existing row gains a
    /// translation it was missing. Blank rows are dropped (the entry editor's paste).
    static func merge(_ parsed: [ClassWord], into words: [ClassWord]) -> [ClassWord] {
        var existing = words.filter { !$0.trimmedGerman.isEmpty }
        for word in parsed {
            if let index = existing.firstIndex(where: { $0.key == word.key }) {
                if existing[index].trimmedEnglish.isEmpty { existing[index].english = word.english }
            } else {
                existing.append(word)
            }
        }
        return existing
    }
}
