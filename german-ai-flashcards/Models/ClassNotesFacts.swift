//
//  ClassNotesFacts.swift
//  german-ai-flashcards
//
//  A Deutschkurs course and a logged class as the shared code reads them: the fields the
//  SwiftData models (`ClassCourse`, `ClassEntry`, `ClassMaterial`) store, decoded, and what they
//  mean (the subtitle, the week labels, the homework state, the chips a row shows). The models
//  adopt these, and so do Android's course records, so the rows, the editors and the hub's lists
//  run on either. Foundation only (DieKarteiCore).
//

import Foundation

// MARK: - Course

protocol ClassCourseFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var updatedAt: Date { get }
    /// The course's name (`ClassCourse.name`; a record's `name` is its sync name).
    var courseName: String { get }
    /// A `ClassCourseKind` raw value.
    var kindRaw: String { get }
    var teacher: String? { get }
    var teacherEmail: String? { get }
    var courseURL: String? { get }
    var goal: String? { get }
    /// A `CEFRLevel` raw value.
    var levelRaw: String? { get }
    var startDate: Date? { get }
    var endDate: Date? { get }
    var isArchived: Bool { get }
    var deckIDRaw: String? { get }
    var sortOrder: Int { get }
    /// `Calendar` weekdays, comma separated (`ClassSchedule`).
    var meetingWeekdaysRaw: String { get }
    /// Minutes after midnight, or -1.
    var meetingMinutes: Int { get }
    var nextSessionAt: Date? { get }
    /// Encoded `[String: ClassQuestion]` by id.
    var questionsData: Data? { get }
}

extension ClassCourseFacts {
    var kind: ClassCourseKind { ClassCourseKind(rawValue: kindRaw) ?? .course }

    var level: CEFRLevel? { levelRaw.flatMap { CEFRLevel(rawValue: $0) } }

    var deckID: UUID? { deckIDRaw.flatMap { UUID(uuidString: $0) } }

    /// "Private tutor · HR German for job applications", whichever parts are filled in.
    var subtitleLine: String {
        var parts = [kind.label]
        if let teacher = ClassNotesText.trimmed(teacher) { parts.append(teacher) }
        else if let goal = ClassNotesText.trimmed(goal) { parts.append(goal) }
        return parts.joined(separator: " · ")
    }

    var isDated: Bool { startDate != nil }

    /// The course page as a link, "https://" assumed when the learner typed none.
    var pageURL: URL? {
        guard let raw = ClassNotesText.trimmed(courseURL) else { return nil }
        let withScheme = raw.contains("://") ? raw : "https://" + raw
        return URL(string: withScheme)
    }

    /// "mailto:" for the teacher, when an email is on file.
    var teacherMailURL: URL? {
        guard let email = ClassNotesText.trimmed(teacherEmail), email.contains("@") else { return nil }
        return URL(string: "mailto:" + email)
    }

    /// The 1-based week of the course a date falls in, counted from the start of the week that
    /// holds `startDate`. Nil for an undated course, or for a date before it began.
    func weekNumber(for date: Date) -> Int? {
        guard let startDate else { return nil }
        return ClassCourseDates.weekNumber(of: date, start: startDate, calendar: .current)
    }

    /// How many weeks the course runs, when both dates are set.
    var totalWeeks: Int? {
        guard let endDate, let start = startDate, endDate >= start else { return nil }
        return weekNumber(for: endDate)
    }

    /// "Woche 7 von 20" for a dated course that is running, "Woche 7" without an end date,
    /// nil otherwise.
    var currentWeekLabel: String? {
        guard let week = weekNumber(for: .now) else { return nil }
        if let totalWeeks {
            guard week <= totalWeeks else { return "Finished" }
            return "Woche \(week) von \(totalWeeks)"
        }
        return "Woche \(week)"
    }

    var meetingWeekdays: Set<Int> { ClassSchedule.weekdays(meetingWeekdaysRaw) }

    var hasSchedule: Bool { !meetingWeekdaysRaw.isEmpty || nextSessionAt != nil }

    func nextSessionDay(from: Date = .now) -> Date? {
        ClassSchedule.nextSessionDay(weekdaysRaw: meetingWeekdaysRaw, oneOff: nextSessionAt, from: from)
    }

    /// Meets today.
    func meetsToday(_ now: Date = .now) -> Bool {
        nextSessionDay(from: now) == Calendar.current.startOfDay(for: now)
    }

    /// Meets tomorrow.
    func meetsTomorrow(_ now: Date = .now) -> Bool {
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) else { return false }
        return nextSessionDay(from: tomorrow) == tomorrow
    }

    var questions: [ClassQuestion] {
        let dict = (questionsData.flatMap { try? JSONDecoder().decode([String: ClassQuestion].self, from: $0) }) ?? [:]
        return dict.values.filter { !$0.deleted }.sorted { $0.createdAt < $1.createdAt }
    }

    var openQuestions: [ClassQuestion] { questions.filter(\.isOpen) }
}

// MARK: - Entry

protocol ClassEntryFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var updatedAt: Date { get }
    /// Local midnight of the day of the class.
    var date: Date { get }
    var title: String { get }
    var notes: String { get }
    /// `GrammarFocus` raw values.
    var grammarFocusRaws: [String] { get }
    var topics: [String] { get }
    /// The new words, decoded.
    var words: [ClassWord] { get }
    var homework: String { get }
    var homeworkDue: Date? { get }
    var homeworkDone: Bool { get }
    var recallData: Data? { get }
    var teacherCorrectionsData: Data? { get }
}

extension ClassEntryFacts {
    var grammarFoci: [GrammarFocus] { grammarFocusRaws.compactMap { GrammarFocus(rawValue: $0) } }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The title, else "Woche N" in a dated course (one that started on `courseStart`), else
    /// the date.
    func displayTitle(courseStart: Date?) -> String {
        if !trimmedTitle.isEmpty { return trimmedTitle }
        if let courseStart, let week = ClassCourseDates.weekNumber(of: date, start: courseStart, calendar: .current) {
            return "Woche \(week)"
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    /// "Mo., 21. Sept." in the device's locale.
    var dateLine: String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    var hasHomework: Bool { !homework.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var hasOpenHomework: Bool { hasHomework && !homeworkDone }
    var homeworkIsOverdue: Bool {
        guard hasOpenHomework, let homeworkDue else { return false }
        return homeworkDue < Calendar.current.startOfDay(for: .now)
    }

    /// Short chips for a list row: the first grammar point (+ how many more), words, handouts.
    func summaryParts(materialCount: Int) -> [String] {
        var parts: [String] = []
        let foci = grammarFoci
        if let first = foci.first {
            parts.append(foci.count > 1 ? "\(first.germanLabel) +\(foci.count - 1)" : first.germanLabel)
        }
        if !topics.isEmpty { parts.append(topics.count == 1 ? topics[0] : "\(topics.count) topics") }
        let wordCount = words.count
        if wordCount > 0 { parts.append("\(wordCount) word\(wordCount == 1 ? "" : "s")") }
        if materialCount > 0 { parts.append("\(materialCount) handout\(materialCount == 1 ? "" : "s")") }
        if hasOpenHomework { parts.append("Hausaufgabe") }
        return parts
    }

    /// Nothing worth saving yet: the editor's Save stays off.
    var isEmpty: Bool {
        trimmedTitle.isEmpty
            && notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !hasHomework
            && grammarFocusRaws.isEmpty && topics.isEmpty && words.isEmpty
    }

    var recall: [String] {
        recallData.flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
    }

    var teacherCorrections: [TeacherCorrection] {
        teacherCorrectionsData.flatMap { try? JSONDecoder().decode([TeacherCorrection].self, from: $0) } ?? []
    }
}

// MARK: - Handout

protocol ClassMaterialFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var title: String { get }
    /// A `ClassMaterialSourceKind` raw value.
    var sourceKindRaw: String { get }
    var text: String { get }
    /// The words looked up in it, newest first.
    var lookups: [GlossaryEntry] { get }
}

extension ClassMaterialFacts {
    var sourceKind: ClassMaterialSourceKind { ClassMaterialSourceKind(rawValue: sourceKindRaw) ?? .paste }

    /// Approximate word count, for the list rows.
    var wordCount: Int {
        text.split { $0 == " " || $0 == "\n" }.count
    }
}

// MARK: - Text

nonisolated enum ClassNotesText {
    /// The text trimmed, or nil when nothing is left.
    static func trimmed(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// Strip the `[Seite N]` page markers `PDFTextExtractor` inserts, and collapse runs of blank
    /// lines, so extracted or pasted text reads as paragraphs (`JobPosting.cleanedText`).
    static func cleaned(_ raw: String) -> String {
        raw.replacingOccurrences(of: #"\n?\[Seite \d+\]\n?"#, with: "\n\n", options: .regularExpression)
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The title a handout is listed under: as typed (capped), or "Handout" when left empty.
    static func handoutTitle(_ typed: String) -> String {
        let title = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "Handout" : String(title.prefix(90))
    }

    /// A pasted handout's title: its first line when that is short (it usually names the
    /// handout); anything longer is left for the learner.
    static func pastedTitle(_ text: String) -> String {
        let line = text.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        return line.count <= 60 ? line : ""
    }
}
