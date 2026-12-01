import Foundation
import Testing
@testable import DieKarteiCore

/// The Deutschkurs rules both apps run (ClassNotesLists, TeacherReport, DiktatCourseSentences),
/// over Android's records.
@MainActor
@Suite struct ClassNotesTests {
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    static func entry(_ date: Date, homework: String = "", due: Date? = nil, done: Bool = false, title: String = "",
                      created: Double = 0) -> ClassEntryRecord {
        var e = ClassEntryRecord(course: UUID(), date: date, now: Date(timeIntervalSinceReferenceDate: created))
        e.title = title
        e.homework = homework
        e.homeworkDueDay = ClassRecordJSON.dayKey(due)
        e.homeworkDone = done
        return e
    }

    @Test func homeworkIsSoonestDueFirstUndatedLast() {
        let a = Self.entry(Self.day(2026, 11, 2), homework: "A", due: Self.day(2026, 11, 9))
        let b = Self.entry(Self.day(2026, 11, 3), homework: "B", due: Self.day(2026, 11, 5))
        let c = Self.entry(Self.day(2026, 11, 4), homework: "C")
        let d = Self.entry(Self.day(2026, 11, 1), homework: "D")
        let done = Self.entry(Self.day(2026, 11, 1), homework: "E", done: true)
        let none = Self.entry(Self.day(2026, 11, 1))
        #expect(ClassNotesLists.openHomework([a, b, c, d, done, none]).map(\.homework) == ["B", "A", "C", "D"])
    }

    @Test func thisWeekIsTodayAndTheSixDaysBefore() {
        let now = Self.day(2026, 11, 10).addingTimeInterval(15 * 3600)
        let entries = [Self.entry(Self.day(2026, 11, 10)), Self.entry(Self.day(2026, 11, 4)), Self.entry(Self.day(2026, 11, 3))]
        #expect(ClassNotesLists.thisWeek(entries, now: now).count == 2)
    }

    @Test func groupsAreWeeksForADatedCourseAndMonthsOtherwise() {
        var cal = Calendar.current
        cal.firstWeekday = Calendar.current.firstWeekday
        let start = Self.day(2026, 10, 12)
        let entries = ClassNotesLists.sorted([Self.entry(Self.day(2026, 10, 13)), Self.entry(Self.day(2026, 10, 27), created: 1),
                                              Self.entry(Self.day(2026, 10, 27), created: 2)])
        let weeks = ClassNotesLists.groups(entries, courseStart: start)
        #expect(weeks.count == 2)
        #expect(weeks.first?.entries.count == 2)
        #expect(weeks.first?.entries.first?.createdAt == Date(timeIntervalSinceReferenceDate: 2))
        #expect(weeks.allSatisfy { $0.label.hasPrefix("Woche ") })
        let months = ClassNotesLists.groups(entries, courseStart: nil)
        #expect(months.count == 1)
        #expect(Self.entry(Self.day(2026, 10, 27)).displayTitle(courseStart: start) == weeks.first?.label)
    }

    @Test func todaysEntryIdIsTheSameOnEveryDevice() {
        let course = UUID(uuidString: "7A7A7A7A-7A7A-4A7A-8A7A-7A7A7A7A7A7A")!
        let morning = Self.day(2026, 11, 2).addingTimeInterval(8 * 3600)
        let evening = Self.day(2026, 11, 2).addingTimeInterval(20 * 3600)
        #expect(ClassNotesLists.dayEntryID(courseID: course, day: morning) == ClassNotesLists.dayEntryID(courseID: course, day: evening))
        #expect(ClassNotesLists.dayEntryID(courseID: course, day: morning)
                == SyncNameUUID.make("class-entry", course.uuidString, "2026-11-02"))
    }

    @Test func pastedListsParseAndMerge() {
        let parsed = ClassWord.parseList("1. der Tisch – table\n• gehen = to go\nBuch: book\nHaus\tHouse\nx\nder Tisch - desk")
        #expect(parsed.map(\.german) == ["der Tisch", "gehen", "Buch", "Haus"])
        #expect(parsed.map(\.english) == ["table", "to go", "book", "House"])
        let merged = ClassWord.merge(parsed, into: [ClassWord(german: "Haus"), ClassWord(german: " ")])
        #expect(merged.map(\.german) == ["Haus", "der Tisch", "gehen", "Buch"])
        #expect(merged.first?.english == "House")
        #expect(ClassEntryEdit.adding(topic: " wohnen ", to: ["Wohnen"]) == ["Wohnen"])
        #expect(ClassEntryEdit.adding(topic: "Im Restaurant", to: ["Wohnen"]) == ["Wohnen", "Im Restaurant"])
    }

    @Test func editsCleanWhatTheEditorsSave() {
        let edit = ClassEntryEdit(date: Self.day(2026, 11, 2).addingTimeInterval(3600), title: "  ", foci: [], topics: [],
                                  words: [], notes: "", homework: "  ", hasDue: true, due: Self.day(2026, 11, 4))
        #expect(edit.homeworkDue == nil && edit.clearsHomeworkDone && edit.date == Self.day(2026, 11, 2))
        let course = ClassCourseEdit(name: "Kurs", kind: .tutor, teacher: " ", teacherEmail: "", courseURL: "", goal: "Job",
                                     levelRaw: "", hasDates: false, startDate: .now, endDate: .now, isArchived: true,
                                     weekdays: [], hasTime: false, time: .now, hasNextSession: false, nextSession: .now)
        #expect(course.teacher == nil && course.goal == "Job" && course.levelRaw == nil && course.startDate == nil)
        #expect(course.meetingMinutes == -1 && course.meetingWeekdaysRaw == "" && course.isArchived)
        #expect(ClassNotesLists.courseName("  ") == "Deutschkurs")
        #expect(ClassNotesLists.nextSortOrder([]) == 0 && ClassNotesLists.nextSortOrder([0, 3]) == 4)
    }

    @Test func theReportReadsAsIOSWritesIt() {
        var corrected = Self.entry(Self.day(2026, 11, 2), homework: "Arbeitsbuch S. 42", done: true)
        corrected.teacherCorrectionsJSON = ClassRecordJSON.encoded([TeacherCorrection(said: "a", better: "Ich gehe nach Hause.")])
        let open = Self.entry(Self.day(2026, 10, 20), homework: "Vokabeln lernen")
        let since = Self.day(2026, 11, 1)
        let text = TeacherReport.text(TeacherReportFacts(
            courseName: "Deutsch A2", teacher: "Frau Müller", since: since, practisedSeconds: 3 * 3600 + 25 * 60,
            practisedDays: 4, learnedWords: 12,
            failingWords: TeacherReport.failingWords([(article: "der", word: "Bahnhof", lapses: 3, lastCorrect: false),
                                                     (article: nil, word: "gehen", lapses: 0, lastCorrect: true)]),
            weakGrammar: [(focus: .dativ, samples: ["mit der Bus"])],
            corrections: TeacherReport.corrections([corrected, open], since: since),
            homework: TeacherReport.homework([corrected, open], since: since),
            openQuestions: ["Warum Dativ?"]
        ))
        #expect(text.hasPrefix("Bericht für Frau Müller · Deutsch A2\nSeit dem 1. November 2026\n\nGeübt: 3 Std. 25 Min. an 4 Tagen"))
        #expect(text.contains("Neue Wörter aus dem Kurs geübt: 12\nWörter, die immer wieder falsch sind: der Bahnhof\n"))
        #expect(text.contains("• \(GrammarFocus.dativ.germanLabel)\n   mit der Bus"))
        #expect(text.contains("Ihre Korrekturen, die ich übe: „Ich gehe nach Hause.“"))
        #expect(text.contains("Hausaufgaben:\n• Vokabeln lernen · offen\n• Arbeitsbuch S. 42 · erledigt"))
        #expect(text.hasSuffix("Meine Fragen:\n1. Warum Dativ?"))
        let now = Self.day(2026, 11, 10).addingTimeInterval(9 * 3600)
        #expect(TeacherReport.since(weekdaysRaw: "", entryDates: [Self.day(2026, 11, 3), Self.day(2026, 11, 10)], now: now)
                == Self.day(2026, 11, 3))
        #expect(TeacherReport.since(weekdaysRaw: "", entryDates: [], now: now) == Self.day(2026, 11, 3))
    }

    @Test func diktatTakesRecentHandoutsAndDeckExamples() {
        let now = Self.day(2026, 11, 20)
        let recent = DiktatCourseSentences.recentEntries([Self.entry(Self.day(2026, 9, 1)), Self.entry(Self.day(2026, 11, 15))], now: now)
        #expect(recent.map(\.date) == [Self.day(2026, 11, 15)])
        let old = DiktatCourseSentences.recentEntries([Self.entry(Self.day(2026, 9, 1)), Self.entry(Self.day(2026, 9, 3))], now: now)
        #expect(old.map(\.date) == [Self.day(2026, 9, 3), Self.day(2026, 9, 1)])
        let sentences = DiktatCourseSentences.sentences(
            handoutTexts: ["Die Wohnung hat zwei Zimmer und einen Balkon. Die Miete ist nicht hoch."],
            deckCards: [(word: "der Schrank", english: "wardrobe", example: "Der Schrank steht im Schlafzimmer.")],
            level: .a2)
        #expect(sentences.contains { $0.headword == "der Schrank" })
        #expect(sentences.allSatisfy { $0.source == .course })
    }
}
