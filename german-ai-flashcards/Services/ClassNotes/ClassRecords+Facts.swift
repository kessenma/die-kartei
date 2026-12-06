//
//  ClassRecords+Facts.swift
//  german-ai-flashcards
//
//  The Deutschkurs side of the course records (Records/ClassRecords.swift, which the sync engine
//  builds on its own and so can't name the class types): the records read through
//  `ClassCourseFacts` / `ClassEntryFacts` / `ClassMaterialFacts`, and the editors' writes applied
//  as iOS applies them to `ClassCourse` / `ClassEntry` (a default `JSONEncoder`, carried as the
//  parsed JSON the codecs write; calendar dates as `SyncDayKey` keys). Android keeps its courses
//  this way. Foundation only.
//

import Foundation

nonisolated enum ClassRecordJSON {
    static func encoded<T: Encodable>(_ value: T) -> SyncJSON? {
        (try? JSONEncoder().encode(value)).flatMap { try? SyncJSON(data: $0) }
    }

    /// The bytes a model would hold for the field (the inverse of the codec's `jsonData`).
    static func data(_ json: SyncJSON?) -> Data? {
        guard let json else { return nil }
        if let s = json.stringValue, s.hasPrefix("base64:") { return Data(base64Encoded: String(s.dropFirst(7))) }
        return json.canonicalData
    }

    static func decoded<T: Decodable>(_ type: T.Type, _ json: SyncJSON?) -> T? {
        data(json).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    static func dayKey(_ date: Date?, calendar: Calendar = .current) -> String? {
        date.map { SyncDayKey.key(for: calendar.startOfDay(for: $0), calendar: calendar) }
    }

    static func day(_ key: String?) -> Date? { key.flatMap { SyncDayKey.dayStart(for: $0) } }
}

// MARK: - Course

extension ClassCourseRecord: ClassCourseFacts {
    var startDate: Date? { ClassRecordJSON.day(startDay) }
    var endDate: Date? { ClassRecordJSON.day(endDay) }
    var questionsData: Data? { ClassRecordJSON.data(questionsJSON) }
}

@MainActor
extension ClassCourseRecord {
    /// A new course from the editor, as `ClassCourseEditorView.save` makes one.
    init(edit: ClassCourseEdit, sortOrder: Int, now: Date = Date()) {
        self.init(courseName: edit.name, kindRaw: edit.kindRaw, now: now)
        self.sortOrder = sortOrder
        apply(edit, now: now)
    }

    /// The editor's Save onto the course.
    mutating func apply(_ edit: ClassCourseEdit, now: Date = Date()) {
        courseName = edit.name
        kindRaw = edit.kindRaw
        teacher = edit.teacher
        teacherEmail = edit.teacherEmail
        courseURL = edit.courseURL
        goal = edit.goal
        levelRaw = edit.levelRaw
        startDay = ClassRecordJSON.dayKey(edit.startDate)
        endDay = ClassRecordJSON.dayKey(edit.endDate)
        isArchived = edit.isArchived
        meetingWeekdaysRaw = edit.meetingWeekdaysRaw
        meetingMinutes = edit.meetingMinutes
        nextSessionAt = edit.nextSessionAt
        updatedAt = now
    }

    var deckIDValue: UUID? {
        get { deckIDRaw.flatMap { UUID(uuidString: $0) } }
        set { deckIDRaw = newValue?.uuidString }
    }
}

// MARK: - Entry

extension ClassEntryRecord: ClassEntryFacts {
    var date: Date { ClassRecordJSON.day(dayKey) ?? Calendar.current.startOfDay(for: createdAt) }
    var words: [ClassWord] { ClassRecordJSON.decoded([ClassWord].self, wordsJSON) ?? [] }
    var homeworkDue: Date? { ClassRecordJSON.day(homeworkDueDay) }
    var recallData: Data? { ClassRecordJSON.data(recallJSON) }
    var teacherCorrectionsData: Data? { ClassRecordJSON.data(teacherCorrectionsJSON) }
}

@MainActor
extension ClassEntryRecord {
    /// A new entry for `date`'s day under a course, as `ClassEntry(date:)` starts one.
    init(course: UUID, date: Date, id: UUID = UUID(), calendar: Calendar = .current, now: Date = Date()) {
        self.init(id: id, course: course, dayKey: ClassRecordJSON.dayKey(date, calendar: calendar) ?? "", now: now)
    }

    /// `ClassEntry.setWords`: nil when empty, and the entry counts as edited.
    mutating func setWords(_ words: [ClassWord], now: Date = Date()) {
        wordsJSON = words.isEmpty ? nil : ClassRecordJSON.encoded(words)
        updatedAt = now
    }

    /// The editor's Save onto the entry (`ClassEntryEditorView.save`).
    mutating func apply(_ edit: ClassEntryEdit, now: Date = Date()) {
        dayKey = ClassRecordJSON.dayKey(edit.date) ?? dayKey
        title = edit.title
        notes = edit.notes
        grammarFocusRaws = edit.grammarFocusRaws
        topics = edit.topics
        setWords(edit.words, now: now)
        homework = edit.homework
        homeworkDueDay = ClassRecordJSON.dayKey(edit.homeworkDue)
        if edit.clearsHomeworkDone { homeworkDone = false }
        updatedAt = now
    }
}

// MARK: - Handout

extension ClassMaterialRecord: ClassMaterialFacts {
    var lookups: [GlossaryEntry] { ClassRecordJSON.decoded([GlossaryEntry].self, lookupsJSON) ?? [] }
}

@MainActor
extension ClassMaterialRecord {
    /// `ClassMaterial.setLookups`.
    mutating func setLookups(_ entries: [GlossaryEntry]) {
        lookupsJSON = ClassRecordJSON.encoded(entries)
    }
}
