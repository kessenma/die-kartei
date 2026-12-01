import Foundation

// The Deutschkurs rows as plain values: ClassCourse, ClassEntry and ClassMaterial. Field names,
// encodings and merge rules follow `ClassCourseCodec` / `ClassEntryCodec` / `ClassMaterialCodec`
// (Codecs/ClassCodecs.swift); defaults for a missing field follow the models' inits. Calendar dates
// (a course's start and end, an entry's day, homework due) travel as `yyyy-MM-dd` keys, as the
// codecs send them. The JSON blobs (questions, words, corrections, lookups, the worksheet) are kept
// as the parsed JSON the codecs write: this file also builds in KarteiSyncCore, which can't see
// the class types. ClassRecords+Facts.swift reads and writes them as those types.

/// A German course the learner takes outside the app (`ClassCourse`). Its entries are records of
/// their own that hang off it.
nonisolated struct ClassCourseRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.classCourse }

    var id: UUID
    var createdAt: Date
    /// `.max`: bumped when an entry or handout lands; orders the hub.
    var updatedAt: Date
    /// The course's name (payload "name"; `name` is the record's sync name).
    var courseName: String
    var kindRaw = "course"
    var teacher: String? = nil
    var teacherEmail: String? = nil
    var courseURL: String? = nil
    var goal: String? = nil
    var levelRaw: String? = nil
    /// `yyyy-MM-dd` (`SyncDayKey`).
    var startDay: String? = nil
    var endDay: String? = nil
    var isArchived = false
    var deckIDRaw: String? = nil
    var sortOrder = 0
    var meetingWeekdaysRaw = ""
    var meetingMinutes = -1
    var nextSessionAt: Date? = nil
    /// `.keyed` by id: the encoded `[String: ClassQuestion]`.
    var questionsJSON: SyncJSON? = nil
    var extra: SyncPayload = [:]

    /// A new course, as `ClassCourse(name:kind:)` starts one.
    init(id: UUID = UUID(), courseName: String, kindRaw: String = "course", now: Date = Date()) {
        self.id = id
        self.courseName = courseName
        self.kindRaw = kindRaw
        self.createdAt = now
        self.updatedAt = now
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        courseName = p.string("name") ?? ""
        if let v = p.string("kindRaw") { kindRaw = v }
        teacher = p.string("teacher")
        teacherEmail = p.string("teacherEmail")
        courseURL = p.string("courseURL")
        goal = p.string("goal")
        levelRaw = p.string("levelRaw")
        startDay = p.string("startDay")
        endDay = p.string("endDay")
        if let v = p.bool("isArchived") { isArchived = v }
        deckIDRaw = p.string("deckIDRaw")
        if let v = p.int("sortOrder") { sortOrder = v }
        if let v = p.string("meetingWeekdaysRaw") { meetingWeekdaysRaw = v }
        if let v = p.int("meetingMinutes") { meetingMinutes = v }
        nextSessionAt = p.date("nextSessionAt")
        questionsJSON = p.json("questions")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("name", courseName)
        f.set("kindRaw", kindRaw)
        f.set("teacher", teacher)
        f.set("teacherEmail", teacherEmail)
        f.set("courseURL", courseURL)
        f.set("goal", goal)
        f.set("levelRaw", levelRaw)
        f.set("startDay", startDay)
        f.set("endDay", endDay)
        f.set("isArchived", isArchived)
        f.set("deckIDRaw", deckIDRaw)
        f.set("sortOrder", sortOrder)
        f.set("meetingWeekdaysRaw", meetingWeekdaysRaw)
        f.set("meetingMinutes", meetingMinutes)
        f.set("nextSessionAt", nextSessionAt)
        f.set("questions", json: questionsJSON)
        return f.payload
    }

    /// The hub lists courses by `sortOrder`.
    var index: RecordIndex { RecordIndex(sort: Double(sortOrder)) }
}

/// One logged class (`ClassEntry`). Hangs off its course; its handouts hang off it.
nonisolated struct ClassEntryRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.classEntry }

    var id: UUID
    /// The course's id. iOS only syncs entries that have one.
    var course: UUID?
    var createdAt: Date
    /// `.max`.
    var updatedAt: Date
    /// `yyyy-MM-dd` (`SyncDayKey`): the day of the class.
    var dayKey: String
    var title = ""
    var notes = ""
    var grammarFocusRaws: [String] = []
    var topics: [String] = []
    /// `.set` on `id`: the encoded `[ClassWord]`.
    var wordsJSON: SyncJSON? = nil
    var homework = ""
    var homeworkDueDay: String? = nil
    var homeworkDone = false
    /// The encoded `[String]` recalled after class.
    var recallJSON: SyncJSON? = nil
    /// `.set` on `id`: the encoded `[TeacherCorrection]`.
    var teacherCorrectionsJSON: SyncJSON? = nil
    var extra: SyncPayload = [:]

    /// A new entry for the day `dayKey` names, as `ClassEntry(date:)` starts one.
    init(id: UUID = UUID(), course: UUID, dayKey: String, now: Date = Date()) {
        self.id = id
        self.course = course
        self.dayKey = dayKey
        self.createdAt = now
        self.updatedAt = now
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        course = p.uuid("course")
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        dayKey = p.string("day") ?? SyncDayKey.key(for: createdAt)
        if let v = p.string("title") { title = v }
        if let v = p.string("notes") { notes = v }
        if let v = p.strings("grammarFocusRaws") { grammarFocusRaws = v }
        if let v = p.strings("topics") { topics = v }
        wordsJSON = p.json("words")
        if let v = p.string("homework") { homework = v }
        homeworkDueDay = p.string("homeworkDueDay")
        if let v = p.bool("homeworkDone") { homeworkDone = v }
        recallJSON = p.json("recall")
        teacherCorrectionsJSON = p.json("teacherCorrections")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("course", course)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("day", dayKey)
        f.set("title", title)
        f.set("notes", notes)
        f.set("grammarFocusRaws", grammarFocusRaws)
        f.set("topics", topics)
        f.set("words", json: wordsJSON)
        f.set("homework", homework)
        f.set("homeworkDueDay", homeworkDueDay)
        f.set("homeworkDone", homeworkDone)
        f.set("recall", json: recallJSON)
        f.set("teacherCorrections", json: teacherCorrectionsJSON)
        return f.payload
    }

    /// Found by its course and day; listed by day.
    var index: RecordIndex { RecordIndex(parent: course, day: dayKey, sort: createdAt.timeIntervalSinceReferenceDate) }
}

/// A handout from class (`ClassMaterial`). Hangs off its entry.
nonisolated struct ClassMaterialRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.classMaterial }

    var id: UUID
    /// The entry's id. iOS only syncs handouts whose entry has a course.
    var entry: UUID?
    var createdAt: Date
    var title = ""
    var sourceKindRaw = "paste"
    var text = ""
    /// A file name; the PDF or photo syncs separately under it.
    var snapshotFile: String? = nil
    /// `.set` on `german` (lowercased): the encoded `[GlossaryEntry]`.
    var lookupsJSON: SyncJSON? = nil
    var modelRaw: String? = nil
    var glossaryDeckIDRaw: String? = nil
    /// The encoded `HandoutTranslation`; travels as one group with `translationModelRaw`.
    var translationJSON: SyncJSON? = nil
    var translationModelRaw: String? = nil
    var originIDRaw: String? = nil
    var worksheetJSON: SyncJSON? = nil
    /// `.keyed` by answer key.
    var worksheetAnswersJSON: SyncJSON? = nil
    var redoDatesJSON: SyncJSON? = nil
    var extra: SyncPayload = [:]

    /// A new handout, as `ClassMaterial(title:text:sourceKind:)` makes one.
    init(id: UUID = UUID(), entry: UUID, title: String, text: String, sourceKindRaw: String = "paste", now: Date = Date()) {
        self.id = id
        self.entry = entry
        self.title = title
        self.text = text
        self.sourceKindRaw = sourceKindRaw
        self.createdAt = now
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        entry = p.uuid("entry")
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        if let v = p.string("title") { title = v }
        if let v = p.string("sourceKindRaw") { sourceKindRaw = v }
        if let v = p.string("text") { text = v }
        snapshotFile = p.string("snapshotFile")
        lookupsJSON = p.json("lookups")
        modelRaw = p.string("modelRaw")
        glossaryDeckIDRaw = p.string("glossaryDeckIDRaw")
        translationJSON = p.json("translation")
        translationModelRaw = p.string("translationModelRaw")
        originIDRaw = p.string("originIDRaw")
        worksheetJSON = p.json("worksheet")
        worksheetAnswersJSON = p.json("worksheetAnswers")
        redoDatesJSON = p.json("redoDates")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("entry", entry)
        f.set("createdAt", createdAt)
        f.set("title", title)
        f.set("sourceKindRaw", sourceKindRaw)
        f.set("text", text)
        f.set("snapshotFile", snapshotFile)
        f.set("lookups", json: lookupsJSON)
        f.set("modelRaw", modelRaw)
        f.set("glossaryDeckIDRaw", glossaryDeckIDRaw)
        f.set("translation", json: translationJSON)
        f.set("translationModelRaw", translationModelRaw)
        f.set("originIDRaw", originIDRaw)
        f.set("worksheet", json: worksheetJSON)
        f.set("worksheetAnswers", json: worksheetAnswersJSON)
        f.set("redoDates", json: redoDatesJSON)
        return f.payload
    }

    /// Listed under its entry, newest first.
    var index: RecordIndex { RecordIndex(parent: entry, sort: createdAt.timeIntervalSinceReferenceDate) }
}
