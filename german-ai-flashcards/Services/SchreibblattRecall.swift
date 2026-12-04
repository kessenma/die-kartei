//
//  SchreibblattRecall.swift
//  german-ai-flashcards
//
//  Schreibblatt ▸ Abruf (docs/SCHREIBBLATT.md ▸ Abruf): a sheet made with "Deutsch verdecken"
//  prints the Vorlage's German blank, so every word is written from the English. Nothing reads the
//  handwriting: the learner uncovers the German (Aufdecken) and marks each row ✓ or ✗ himself.
//
//  The marks stay on the sheet (local-only, like its ink). A ✗ feeds Braucht Übung in Wörter wählen
//  (`SchreibblattPractice.Reason.recallMisses`); the flashcard schedule moves only when the words
//  are practised as cards at the checkpoint, through the player's own rating row.
//
//  Foundation only (DieKarteiCore): iOS's `SchreibblattSheet` and Android's sheet both store the
//  JSON in `recallMarksData`.
//

import Foundation

/// The learner's own ✓/✗ per row of an Abruf sheet.
nonisolated struct SchreibblattRecallMarks: Codable, Equatable, Sendable {
    /// "<table>:<row>" → right. `table` is the writing table's number (1-based) on the iPad, and
    /// `paperTable` for a sheet written on paper and checked on the details screen; `row` is the
    /// word's index on the sheet.
    var marks: [String: Bool] = [:]

    /// The table number a sheet written on paper is checked under: one check per word.
    static let paperTable = 0

    static func key(table: Int, row: Int) -> String { "\(table):\(row)" }

    func mark(table: Int, row: Int) -> Bool? { marks[Self.key(table: table, row: row)] }

    /// Sets a row's mark; nil takes it back.
    mutating func set(_ right: Bool?, table: Int, row: Int) {
        marks[Self.key(table: table, row: row)] = right
    }

    /// How often each row (word index) was marked ✗, over every table.
    var missesByRow: [Int: Int] {
        var out: [Int: Int] = [:]
        for (key, right) in marks where !right {
            guard let row = key.split(separator: ":").last.flatMap({ Int($0) }) else { continue }
            out[row, default: 0] += 1
        }
        return out
    }

    /// Rows marked in one table, either way.
    func checkedCount(table: Int) -> Int {
        marks.keys.filter { $0.hasPrefix("\(table):") }.count
    }

    var isEmpty: Bool { marks.isEmpty }

    static func decode(_ data: Data?) -> SchreibblattRecallMarks {
        guard let data, let decoded = try? JSONDecoder().decode(Self.self, from: data) else { return .init() }
        return decoded
    }

    /// Nil when there is nothing to keep.
    var encoded: Data? { marks.isEmpty ? nil : try? JSONEncoder().encode(self) }
}

nonisolated enum SchreibblattRecall {

    /// One sheet's misses as the ranking's stats, keyed like the games' (`SchreibblattPractice.joinKey`).
    /// `at` is when the sheet was last saved (the most recent sign of trouble).
    static func missStats(words: [SchreibblattWord], marks: SchreibblattRecallMarks,
                          at date: Date) -> [SchreibblattPractice.StatFacts] {
        marks.missesByRow.compactMap { row, misses in
            guard words.indices.contains(row), misses > 0 else { return nil }
            return SchreibblattPractice.StatFacts(key: SchreibblattPractice.joinKey(words[row].german),
                                                  timesMissed: misses, lastMissedAt: date, isTricky: false)
        }
    }

    /// Every sheet's misses, one stat per word: the counts are summed across sheets (a word missed on
    /// two sheets was missed twice), the latest date kept.
    static func missStats(sheets: [(words: [SchreibblattWord], marks: SchreibblattRecallMarks, at: Date)])
        -> [SchreibblattPractice.StatFacts] {
        var byKey: [String: SchreibblattPractice.StatFacts] = [:]
        for sheet in sheets {
            for stat in missStats(words: sheet.words, marks: sheet.marks, at: sheet.at) {
                if var known = byKey[stat.key] {
                    known.timesMissed += stat.timesMissed
                    if let d = stat.lastMissedAt, (known.lastMissedAt ?? .distantPast) < d { known.lastMissedAt = d }
                    byKey[stat.key] = known
                } else {
                    byKey[stat.key] = stat
                }
            }
        }
        return byKey.values.sorted { $0.key < $1.key }
    }
}
