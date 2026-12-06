//
//  ClassCourse.swift
//  german-ai-flashcards
//
//  A German course the learner is taking outside the app: a semester course at a university, a
//  private tutor, a Volkshochschule evening class, or a self-study plan. The course is the unit that
//  owns everything the class produces (dated entries, handouts, homework) and one accumulating
//  flashcard deck, because that is how a learner thinks about it: "my uni course" and "my HR
//  German tutor" are two different things with two different vocabularies and rhythms. A dated
//  course (start and end) labels its entries by week; an undated one is just a string of sessions.
//
//  Every property is defaulted or set in `init` so the entity is an additive migration (the app's
//  container deletes the store when a migration fails).
//

import Foundation
import SwiftData

@Model
final class ClassCourse {
    var id: UUID
    var createdAt: Date
    /// Bumped whenever an entry or handout lands, so the hub lists the course being worked on first.
    var updatedAt: Date
    var name: String
    /// Raw `Kind`.
    var kindRaw: String = "course"
    /// The teacher or tutor, as the learner wants them named.
    var teacher: String? = nil
    /// The teacher's email, for the one-tap "write to" on the course page.
    var teacherEmail: String? = nil
    /// The course's page online (Moodle, Canvas, the tutor's booking site), as typed.
    var courseURL: String? = nil
    /// What the course is for, in the learner's words ("HR German for job applications").
    var goal: String? = nil
    /// Raw `CEFRLevel` the course is pitched at, when the learner knows it.
    var levelRaw: String? = nil
    /// A semester has dates; a tutor usually does not.
    var startDate: Date? = nil
    var endDate: Date? = nil
    /// Finished courses stay for their notes and deck, but leave the hub's front page.
    var isArchived: Bool = false
    /// The course's one flashcard deck (`SavedDeck.id`), created on the first word saved.
    var deckIDRaw: String? = nil
    var sortOrder: Int = 0
    /// When it meets (roadmap item 12): `Calendar` weekdays (1 = Sunday … 7 = Saturday), comma
    /// separated. Empty for a course with no fixed slot.
    var meetingWeekdaysRaw: String = ""
    /// Start time in minutes after midnight, or -1 when not set.
    var meetingMinutes: Int = -1
    /// A tutor's next lesson, when it isn't weekly. Wins over the weekdays when it is sooner.
    var nextSessionAt: Date? = nil
    /// Encoded `[String: ClassQuestion]` by id: questions parked for the teacher (item 14).
    var questionsData: Data? = nil

    @Relationship(deleteRule: .cascade, inverse: \ClassEntry.course)
    var entries: [ClassEntry] = []

    init(name: String, kind: Kind = .course, createdAt: Date = .now) {
        self.id = UUID()
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.name = name
        self.kindRaw = kind.rawValue
    }

    /// What a course is (`ClassCourseKind`, in the shared core).
    typealias Kind = ClassCourseKind

    // MARK: Derived (the rest is `ClassCourseFacts`, ClassNotesFacts.swift)

    var level: CEFRLevel? {
        get { levelRaw.flatMap { CEFRLevel(rawValue: $0) } }
        set { levelRaw = newValue?.rawValue }
    }

    var deckID: UUID? {
        get { deckIDRaw.flatMap { UUID(uuidString: $0) } }
        set { deckIDRaw = newValue?.uuidString }
    }

    /// `ClassCourseDates.weekNumber(of:start:calendar:)`.
    nonisolated static func weekNumber(of date: Date, start: Date, calendar: Calendar) -> Int? {
        ClassCourseDates.weekNumber(of: date, start: start, calendar: calendar)
    }

    /// `ClassCourseDates.endDate(start:weeks:calendar:)`.
    nonisolated static func endDate(start: Date, weeks: Int, calendar: Calendar) -> Date {
        ClassCourseDates.endDate(start: start, weeks: weeks, calendar: calendar)
    }

    /// `ClassCourseDates.weeks(start:end:calendar:)`.
    nonisolated static func weeks(start: Date, end: Date, calendar: Calendar) -> Int {
        ClassCourseDates.weeks(start: start, end: end, calendar: calendar)
    }

    var sortedEntries: [ClassEntry] {
        entries.sorted { $0.date == $1.date ? $0.createdAt > $1.createdAt : $0.date > $1.date }
    }

    /// Entries with homework still to do, soonest due first (undated last).
    var openHomework: [ClassEntry] {
        entries.filter(\.hasOpenHomework).sorted(by: ClassCourse.homeworkOrder)
    }

    /// Soonest due first; undated homework after every dated one, newest class first
    /// (`ClassNotesLists.homeworkOrder`).
    static func homeworkOrder(_ lhs: ClassEntry, _ rhs: ClassEntry) -> Bool {
        ClassNotesLists.homeworkOrder(lhs, rhs)
    }

    /// Every handout across the course's entries, newest first.
    var materials: [ClassMaterial] {
        entries.flatMap(\.materials).sorted { $0.createdAt > $1.createdAt }
    }
}

extension ClassCourse: ClassCourseFacts {
    var courseName: String { name }
}
