import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The learner's writing on this phone, as iOS keeps its `JournalEntry` rows: `JournalEntryRecord`s
/// in the record store (they sync as iOS's rows). The rows, the check and the editor's header read
/// them through `JournalEntryFacts`, the same shared code iOS runs; the writes follow iOS's
/// `JournalEntryStore` (a new page or essay, a delete, the day's word credit) and
/// `WritingCheckRunner` (a check and an applied fix). No ink here: Android types only.
@MainActor
@Observable
final class JournalLibrary {
    static let shared = JournalLibrary()

    /// Every entry, last saved first (iOS's hub order).
    private(set) var entries: [JournalEntryRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        entries = (records?.records(JournalEntryRecord.self) ?? []).sorted { $0.updatedAt > $1.updatedAt }
    }

    func entry(_ id: UUID) -> JournalEntryRecord? { entries.first { $0.id == id } }

    /// Today's Tagebuch page, the newest if there are several.
    var todayTagebuch: JournalEntryRecord? { JournalEntries.todayTagebuch(in: entries) }

    /// A new entry at the learner's declared level, saved (`JournalEntryStore.make`).
    @discardableResult
    func make(kind: JournalKind, level: CEFRLevel) -> JournalEntryRecord {
        let entry = JournalEntryRecord(kind: kind, level: level)
        save(entry)
        return entry
    }

    /// A new essay with its prompt frozen on it (`JournalEntryStore.makeEssay`).
    @discardableResult
    func makeEssay(de: String, en: String?, promptID: String?, source: JournalPromptSource,
                   focus: GrammarFocus?, target: ClosedRange<Int>?, level: CEFRLevel) -> JournalEntryRecord {
        let entry = JournalEntryRecord.essay(de: de, en: en, promptID: promptID, source: source, focus: focus,
                                             target: target, level: level)
        save(entry)
        return entry
    }

    /// Changes one entry as it is now in the store, then saves it.
    func update(_ id: UUID, _ change: (inout JournalEntryRecord) -> Void) {
        guard var entry = entry(id) else { return }
        change(&entry)
        save(entry)
    }

    func save(_ entry: JournalEntryRecord) {
        do {
            try records?.put(entry)
        } catch {
            logger.error("JournalLibrary: could not save the entry: \(error)")
        }
        reload()
    }

    func delete(_ id: UUID) {
        guard let entry = entry(id) else { return }
        do {
            try records?.delete(entry)
        } catch {
            logger.error("JournalLibrary: could not delete the entry: \(error)")
        }
        reload()
    }

    /// iOS's `JournalEntryStore.creditWords`: the words the entry gained since it was last
    /// credited go to today's study day (`JournalEntries.wordsToCredit`).
    func creditWords(for id: UUID) {
        guard let entry = entry(id), let delta = JournalEntries.wordsToCredit(entry) else { return }
        StudyLog.shared.record(.writing(delta))
        update(id) { $0.creditedWords = entry.wordCount }
    }

    /// A finished check onto the entry (iOS's `WritingCheckRunner.run(entry:tutor:in:)`).
    func record(_ check: WritingCheck, checkedText: String, for id: UUID) {
        update(id) { $0.record(check, checkedText: checkedText) }
    }

    /// One sentence's fix taken into the text (iOS's `WritingCheckRunner.apply`).
    func applyFix(_ sentence: WritingSentenceCheck, to id: UUID) {
        update(id) { entry in
            guard let applied = WritingCheckRunner.applying(sentence, to: entry.text, check: entry.check) else { return }
            entry.text = applied.text
            entry.setCheck(applied.check)
            entry.checkedTextHash = WritingCheck.hash(of: entry.text)
            entry.touch()
        }
    }
}
