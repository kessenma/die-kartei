//
//  ClassNotesLists.swift
//  german-ai-flashcards
//
//  The Deutschkurs rules both apps run over their courses and entries (iOS: the SwiftData models;
//  Android: the course records): the homework order, the hub's week, the course page's groups,
//  the id of today's entry, and what the two editors write on Save. Foundation only
//  (DieKarteiCore). See docs/CLASS_NOTES.md.
//

import Foundation

enum ClassNotesLists {

    /// Soonest due first; undated homework after every dated one, newest class first.
    static func homeworkOrder(_ lhs: some ClassEntryFacts, _ rhs: some ClassEntryFacts) -> Bool {
        let far = Date.distantFuture
        let left: Date = lhs.homeworkDue ?? far
        let right: Date = rhs.homeworkDue ?? far
        if left != right { return left < right }
        return lhs.date > rhs.date
    }

    /// Entries with homework still to do, soonest due first (undated last).
    static func openHomework<E: ClassEntryFacts>(_ entries: [E]) -> [E] {
        entries.filter(\.hasOpenHomework).sorted { homeworkOrder($0, $1) }
    }

    /// Newest class first; two on the same day, the one logged last first.
    static func sorted<E: ClassEntryFacts>(_ entries: [E]) -> [E] {
        entries.sorted { $0.date == $1.date ? $0.createdAt > $1.createdAt : $0.date > $1.date }
    }

    /// Today and the six days before it, the same rolling window as the week in review.
    static func thisWeek<E: ClassEntryFacts>(_ entries: [E], now: Date = .now, calendar: Calendar = .current) -> [E] {
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        return entries.filter { $0.date >= start }
    }

    /// A course's entries grouped for its page: "Woche N" for a dated course (one that started on
    /// `courseStart`), else the month. `entries` in list order (`sorted`).
    static func groups<E: ClassEntryFacts>(_ entries: [E], courseStart: Date?) -> [(label: String, entries: [E])] {
        guard !entries.isEmpty else { return [] }
        var labels: [String] = []
        var buckets: [String: [E]] = [:]
        for entry in entries {
            let label: String
            if let courseStart, let week = ClassCourseDates.weekNumber(of: entry.date, start: courseStart, calendar: .current) {
                label = "Woche \(week)"
            } else {
                label = entry.date.formatted(.dateTime.month(.wide).year())
            }
            if buckets[label] == nil { labels.append(label) }
            buckets[label, default: []].append(entry)
        }
        return labels.map { ($0, buckets[$0] ?? []) }
    }

    /// The id a course's entry for `day` gets when a handout files it: the same on every device
    /// for (course, day), so two devices filing today's first handout offline make one entry.
    static func dayEntryID(courseID: UUID, day: Date, calendar: Calendar = .current) -> UUID {
        SyncNameUUID.make("class-entry", courseID.uuidString, SyncDayKey.key(for: calendar.startOfDay(for: day), calendar: calendar))
    }

    /// The course the learner logs into when none is picked: the last one used, else the first.
    static func preferred<C: ClassCourseFacts>(_ courses: [C], lastID: String) -> C? {
        courses.first { $0.id.uuidString == lastID } ?? courses.first
    }

    /// The sort order a new course takes: after every other.
    static func nextSortOrder(_ existing: [Int]) -> Int { (existing.max() ?? -1) + 1 }

    /// A course name as typed, capped; "Deutschkurs" when left empty.
    static func courseName(_ typed: String) -> String {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Deutschkurs" : String(name.prefix(80))
    }
}

// MARK: - Editors

/// What the entry editor writes on Save (`ClassEntryEditorView.save`), cleaned: the day at local
/// midnight, the title capped, the grammar in the picker's order, blank words dropped, a due date
/// only with homework.
struct ClassEntryEdit: Equatable {
    var date: Date
    var title: String
    var notes: String
    var grammarFocusRaws: [String]
    var topics: [String]
    var words: [ClassWord]
    var homework: String
    var homeworkDue: Date?
    /// No homework left: the tick goes too.
    var clearsHomeworkDone: Bool

    init(date: Date, title: String, foci: Set<GrammarFocus>, topics: [String], words: [ClassWord], notes: String,
         homework: String, hasDue: Bool, due: Date, calendar: Calendar = .current) {
        self.date = calendar.startOfDay(for: date)
        self.title = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(90))
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.grammarFocusRaws = GrammarFocus.allCases.filter { foci.contains($0) }.map(\.rawValue)
        self.topics = topics
        self.words = words
            .map { ClassWord(id: $0.id, german: $0.trimmedGerman, english: $0.trimmedEnglish, addedToDeck: $0.addedToDeck) }
            .filter { !$0.german.isEmpty }
        self.homework = homework.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasHomework = !self.homework.isEmpty
        self.homeworkDue = hasDue && hasHomework ? calendar.startOfDay(for: due) : nil
        self.clearsHomeworkDone = !hasHomework
    }

    /// A topic typed into the editor, added unless it is there already (any case); capped.
    static func adding(topic draft: String, to topics: [String]) -> [String] {
        let topic = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !topic.isEmpty, !topics.contains(where: { $0.caseInsensitiveCompare(topic) == .orderedSame }) else { return topics }
        return topics + [String(topic.prefix(60))]
    }
}

/// What the course editor writes on Save (`ClassCourseEditorView.save`), cleaned.
struct ClassCourseEdit: Equatable {
    var name: String
    var kindRaw: String
    var teacher: String?
    var teacherEmail: String?
    var courseURL: String?
    var goal: String?
    var levelRaw: String?
    var startDate: Date?
    var endDate: Date?
    var isArchived: Bool
    var meetingWeekdaysRaw: String
    var meetingMinutes: Int
    var nextSessionAt: Date?

    init(name: String, kind: ClassCourseKind, teacher: String, teacherEmail: String, courseURL: String, goal: String,
         levelRaw: String, hasDates: Bool, startDate: Date, endDate: Date, isArchived: Bool, weekdays: Set<Int>,
         hasTime: Bool, time: Date, hasNextSession: Bool, nextSession: Date, calendar: Calendar = .current) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.kindRaw = kind.rawValue
        self.teacher = Self.optional(teacher)
        self.teacherEmail = Self.optional(teacherEmail)
        self.courseURL = Self.optional(courseURL, cap: 2_000)
        self.goal = Self.optional(goal)
        self.levelRaw = levelRaw.isEmpty ? nil : levelRaw
        self.startDate = hasDates ? calendar.startOfDay(for: startDate) : nil
        self.endDate = hasDates ? calendar.startOfDay(for: endDate) : nil
        self.isArchived = isArchived
        self.meetingWeekdaysRaw = ClassSchedule.raw(weekdays)
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        self.meetingMinutes = hasTime ? (parts.hour ?? 0) * 60 + (parts.minute ?? 0) : -1
        self.nextSessionAt = hasNextSession ? calendar.startOfDay(for: nextSession) : nil
    }

    static func optional(_ text: String, cap: Int = 120) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(cap))
    }
}
