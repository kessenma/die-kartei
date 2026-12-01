import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The learner's Deutschkurs on this phone, as iOS keeps its `ClassCourse` / `ClassEntry` /
/// `ClassMaterial` rows: course, entry and handout records in the record store (they sync as iOS's
/// rows; a course's entries and an entry's handouts hang off it, so a delete takes them along).
/// The screens read them through the shared facts (`ClassCourseFacts` …) and lists
/// (`ClassNotesLists`); the writes follow iOS's editors (`ClassCourseEdit`, `ClassEntryEdit`),
/// `ClassEntryStore` (today's entry, deletes) and `ClassDeckStore` (the course deck).
@MainActor
@Observable
final class ClassNotesLibrary {
    static let shared = ClassNotesLibrary()

    /// Every course, in the hub's order (`sortOrder`).
    private(set) var courses: [ClassCourseRecord] = []
    /// Every entry, newest class first.
    private(set) var entries: [ClassEntryRecord] = []
    /// Every handout, newest first.
    private(set) var materials: [ClassMaterialRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        courses = (records?.records(ClassCourseRecord.self) ?? []).sorted { $0.sortOrder < $1.sortOrder }
        entries = ClassNotesLists.sorted(records?.records(ClassEntryRecord.self) ?? [])
        materials = (records?.records(ClassMaterialRecord.self) ?? []).sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: Reading

    var activeCourses: [ClassCourseRecord] { courses.filter { !$0.isArchived } }
    var archivedCourses: [ClassCourseRecord] { courses.filter(\.isArchived) }

    func course(_ id: UUID?) -> ClassCourseRecord? { id.flatMap { id in courses.first { $0.id == id } } }
    func entry(_ id: UUID?) -> ClassEntryRecord? { id.flatMap { id in entries.first { $0.id == id } } }
    func material(_ id: UUID?) -> ClassMaterialRecord? { id.flatMap { id in materials.first { $0.id == id } } }

    /// A course's entries, newest class first.
    func entries(of courseID: UUID) -> [ClassEntryRecord] { entries.filter { $0.course == courseID } }

    /// An entry's handouts, newest first.
    func materials(of entryID: UUID) -> [ClassMaterialRecord] { materials.filter { $0.entry == entryID } }

    /// Every handout of a course, newest first.
    func materials(ofCourse courseID: UUID) -> [ClassMaterialRecord] {
        let ids = Set(entries(of: courseID).map(\.id))
        return materials.filter { $0.entry.map(ids.contains) ?? false }
    }

    func openHomework(of courseID: UUID) -> [ClassEntryRecord] { ClassNotesLists.openHomework(entries(of: courseID)) }

    /// `ClassEntry.displayTitle`: the title, else "Woche N" in a dated course, else the date.
    func title(of entry: ClassEntryRecord) -> String {
        entry.displayTitle(courseStart: course(entry.course)?.startDate)
    }

    /// The entry row for a list, its course named when `showsCourse`.
    func row(_ entry: ClassEntryRecord, showsCourse: Bool = false) -> ClassEntryRow {
        ClassEntryRow(entry: entry, title: title(of: entry),
                      courseName: showsCourse ? course(entry.course)?.courseName : nil,
                      materialCount: materials(of: entry.id).count)
    }

    func row(_ course: ClassCourseRecord) -> ClassCourseRow {
        ClassCourseRow(course: course, entryCount: entries(of: course.id).count,
                       openHomeworkCount: openHomework(of: course.id).count,
                       deckCardCount: deck(of: course).map { DeckLibrary.shared.cards(of: $0).count } ?? 0)
    }

    // MARK: Courses

    /// The editor's Save (`ClassCourseEditorView.save`): the course updated, or a new one after
    /// every other.
    @discardableResult
    func save(_ edit: ClassCourseEdit, course id: UUID?) -> ClassCourseRecord {
        var target: ClassCourseRecord
        if let existing = course(id) {
            target = existing
            target.apply(edit)
        } else {
            target = ClassCourseRecord(edit: edit, sortOrder: ClassNotesLists.nextSortOrder(courses.map(\.sortOrder)))
        }
        put(target)
        return target
    }

    /// A course as it is (one the entry editor made inline).
    @discardableResult
    func save(_ course: ClassCourseRecord) -> ClassCourseRecord {
        put(course)
        return course
    }

    /// "Skip for now" (iOS `makeDefaultCourse`): a plain "Deutschkurs".
    func makeDefaultCourse() -> ClassCourseRecord {
        var course = ClassCourseRecord(courseName: "Deutschkurs")
        course.sortOrder = ClassNotesLists.nextSortOrder(courses.map(\.sortOrder))
        put(course)
        return course
    }

    /// Delete a course with every entry and handout (the store cascades); its deck stays.
    func delete(course id: UUID) {
        guard let course = course(id) else { return }
        remove(course)
    }

    /// Bumps a course to the top of its hub's order of work (`ClassCourse.updatedAt`).
    func touch(course id: UUID?, now: Date = Date()) {
        guard var course = course(id) else { return }
        course.updatedAt = now
        put(course)
    }

    // MARK: Entries

    /// The entry editor's Save (`ClassEntryEditorView.save`): the entry written, or a new one
    /// filed under `courseID`; its course bumped.
    @discardableResult
    func save(_ edit: ClassEntryEdit, entry id: UUID?, courseID: UUID) -> ClassEntryRecord {
        var target = entry(id) ?? ClassEntryRecord(course: courseID, date: edit.date)
        target.apply(edit)
        put(target)
        touch(course: target.course)
        return target
    }

    /// The course's entry for today, made if there is none (iOS `ClassEntryStore.todayEntry`):
    /// a new one takes the day's shared id, so two devices filing today's first handout make one.
    func todayEntry(in courseID: UUID, now: Date = Date()) -> ClassEntryRecord {
        let today = Calendar.current.startOfDay(for: now)
        if let existing = entries(of: courseID).filter({ $0.date == today }).sorted(by: { $0.createdAt < $1.createdAt }).first {
            return existing
        }
        let derived = ClassNotesLists.dayEntryID(courseID: courseID, day: today)
        let id = records?.record(ClassEntryRecord.self, id: derived) == nil ? derived : UUID()
        let entry = ClassEntryRecord(course: courseID, date: today, id: id)
        put(entry)
        touch(course: courseID)
        return entry
    }

    /// Ticks homework done or open again.
    func setHomeworkDone(_ done: Bool, entry id: UUID) {
        guard var entry = entry(id) else { return }
        entry.homeworkDone = done
        entry.updatedAt = Date()
        put(entry)
    }

    /// Delete an entry with its handouts (the store cascades).
    func delete(entry id: UUID) {
        guard let entry = entry(id) else { return }
        remove(entry)
    }

    // MARK: Handouts

    /// A pasted handout filed under `entryID`, else the course's entry for today (iOS
    /// `ClassMaterialImportView`, Paste text). Returns the entry's id.
    @discardableResult
    func addPastedHandout(title: String, text: String, courseID: UUID, entryID: UUID? = nil) -> UUID {
        var target = entry(entryID) ?? todayEntry(in: courseID)
        put(ClassMaterialRecord(entry: target.id, title: ClassNotesText.handoutTitle(title), text: text))
        target.updatedAt = Date()
        put(target)
        touch(course: courseID)
        return target.id
    }

    func delete(material id: UUID) {
        guard let material = material(id) else { return }
        remove(material)
    }

    // MARK: The course deck (iOS `ClassDeckStore`)

    func deck(of course: ClassCourseRecord) -> DeckRecord? {
        guard let id = course.deckID else { return nil }
        return records?.record(DeckRecord.self, id: id)
    }

    /// `CardKind.matchKey`s of the course deck's cards (marked in a handout).
    func savedWords(courseID: UUID) -> Set<String> {
        guard let course = course(courseID), let deck = deck(of: course) else { return [] }
        return Set((records?.records(CardRecord.self, parent: deck.id) ?? []).map { CardKind.matchKey($0.germanWord) })
    }

    /// iOS's `ClassMaterial.recordLookup`: a word the tutor translated, kept with the handout once
    /// (a repeat moves back to the top), with the tutor it came from.
    func recordLookup(german: String, english: String, materialID: UUID, model: MLXModel) {
        guard var material = material(materialID),
              let entries = GlossaryEntry.lookups(material.lookups, adding: german, english: english) else { return }
        material.setLookups(entries)
        if material.modelRaw == nil { material.modelRaw = model.rawValue }
        put(material)
    }

    /// Save a word into the course's deck (made on the first word), and unless the learner turned
    /// the hand-off off, into the coach's vocabulary. False when it was already there.
    @discardableResult
    func saveWord(german: String, english: String?, courseID: UUID) -> Bool {
        guard let records, var course = course(courseID) else { return false }
        let deckID = SyncSingletonDecks.linkedDeckID(existing: course.deckID, kind: "class", parentID: course.id)
        var deck = records.record(DeckRecord.self, id: deckID) ?? {
            var made = DeckRecord(id: deckID, topic: "Class: \(course.courseName)", generatorRaw: Self.deckGenerator)
            made.courseIDRaw = course.id.uuidString
            return made
        }()
        let cards = records.records(CardRecord.self, parent: deckID)
        let key = ClassWord.key(german)
        guard !key.isEmpty, !cards.contains(where: { CardKind.matchKey($0.germanWord) == key }) else { return false }
        let split = CardKind.split(german)
        var card = CardRecord(deck: deckID, germanWord: split.word, englishTranslation: english ?? "", sortOrder: cards.count)
        card.wordType = split.wordType
        card.article = split.article
        deck.wordCount = cards.count + 1
        course.deckIDValue = deckID
        course.updatedAt = Date()
        do {
            try records.transaction {
                try records.put(deck)
                try records.put(card)
                try records.put(course)
            }
        } catch {
            logger.error("ClassNotesLibrary: word not saved: \(error)")
            return false
        }
        if LearnerSettings.shared.storyFeedsCoach {
            CoachMemory.shared.noteVocabEncounters([(german: split.word, english: english ?? "")], source: "class")
        }
        reload()
        DeckLibrary.shared.reload()
        return true
    }

    /// Every complete word of an entry not in the deck yet, marked on the entry (iOS
    /// `ClassDeckStore.saveWords(of:)`). Returns how many were added.
    @discardableResult
    func saveWords(of entryID: UUID) -> Int {
        guard let entry = entry(entryID), let courseID = entry.course else { return 0 }
        var words = entry.words
        var added = 0
        for index in words.indices where words[index].isComplete {
            if saveWord(german: words[index].trimmedGerman, english: words[index].trimmedEnglish, courseID: courseID) {
                added += 1
            }
            words[index].addedToDeck = true
        }
        if var fresh = self.entry(entryID) {
            fresh.setWords(words)
            put(fresh)
        }
        return added
    }

    /// Every looked-up word of a handout not in the deck yet (iOS `saveAllLookups`).
    @discardableResult
    func saveAllLookups(of materialID: UUID) -> Int {
        guard let material = material(materialID), let courseID = entry(material.entry)?.course else { return 0 }
        var added = 0
        for lookup in material.lookups.reversed() where !lookup.english.isEmpty {
            if saveWord(german: lookup.german, english: lookup.english, courseID: courseID) { added += 1 }
        }
        return added
    }

    /// iOS's `ClassDeckStore.generatorRaw`.
    static let deckGenerator = "class"

    // MARK: Diktat's course source

    /// A course's sentences at `level` (iOS `DiktatCourseSource`).
    func diktatSentences(courseID: UUID, level: CEFRLevel) -> [DiktatSentence] {
        let recent = DiktatCourseSentences.recentEntries(entries(of: courseID))
        let cards = course(courseID).flatMap(deck(of:)).map { DeckLibrary.shared.cards(of: $0) } ?? []
        return DiktatCourseSentences.sentences(
            handoutTexts: recent.flatMap { materials(of: $0.id).map(\.text) },
            deckCards: cards.map { (word: $0.germanWord, english: $0.englishTranslation, example: $0.exampleSentence) },
            level: level
        )
    }

    // MARK: Teacher report

    /// Bericht für die Lehrerin (iOS `TeacherReportBuilder.build`), from this phone's records.
    func report(courseID: UUID, now: Date = Date()) -> String {
        guard let course = course(courseID) else { return "" }
        let courseEntries = entries(of: courseID)
        let since = TeacherReport.since(weekdaysRaw: course.meetingWeekdaysRaw, entryDates: courseEntries.map(\.date), now: now)
        let days = StudyLog.shared.days.filter { day in
            (SyncDayKey.dayStart(for: day.day) ?? .distantPast) >= since && day.hasActivity
        }
        let cards = deck(of: course).map { DeckLibrary.shared.cards(of: $0) } ?? []
        return TeacherReport.text(TeacherReportFacts(
            courseName: course.courseName,
            teacher: course.teacher,
            since: since,
            practisedSeconds: days.reduce(0) { $0 + $1.totalSeconds },
            practisedDays: days.count,
            learnedWords: cards.filter { ($0.firstReviewedAt ?? .distantPast) >= since }.count,
            failingWords: TeacherReport.failingWords(cards.map {
                (article: $0.article, word: $0.germanWord, lapses: $0.lapses, lastCorrect: $0.lastReviewWasCorrect)
            }),
            weakGrammar: TeacherReport.weakGrammar(CoachMemory.shared.memory.grammar),
            corrections: TeacherReport.corrections(courseEntries, since: since),
            homework: TeacherReport.homework(courseEntries, since: since),
            openQuestions: course.openQuestions.map(\.text)
        ))
    }

    // MARK: Store

    private func put<R: KarteiRecord>(_ record: R) {
        do {
            try records?.put(record)
        } catch {
            logger.error("ClassNotesLibrary: could not save: \(error)")
        }
        reload()
    }

    private func remove<R: KarteiRecord>(_ record: R) {
        do {
            try records?.delete(record)
        } catch {
            logger.error("ClassNotesLibrary: could not delete: \(error)")
        }
        reload()
    }
}
