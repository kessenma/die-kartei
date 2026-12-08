//
//  SchreibblattRecall.swift
//  german-ai-flashcards
//
//  Schreibblatt ▸ Abruf (docs/SCHREIBBLATT.md ▸ Abruf): a sheet made with "Deutsch verdecken" is
//  written from the English. Nothing reads the handwriting: the learner uncovers the German and
//  marks each row ✓ or ✗ himself.
//
//  Two layouts, both frozen on the sheet:
//   • the Lösung table (`recallSeed` ≠ 0, every Abruf sheet made now): no Vorlage; each pass is one
//     table "Englisch | Deutsch · aus dem Kopf | Lösung (covered) | ✓ ✗", every pass after the
//     first in its own shuffled order (`passOrders`, from the seed), uncovered a table or a row at
//     a time on the iPad and folded back on paper;
//   • the older sheets (`recallSeed` 0): the Vorlage with its German blank, and the answer in the
//     Spickzettel. They keep that layout, since their ink sits on its rules.
//
//  The marks stay on the sheet (local-only, like its ink). A ✗ feeds Braucht Übung in Wörter wählen
//  (`SchreibblattPractice.Reason.recallMisses`); the flashcard schedule moves only when the words
//  are practised as cards at the checkpoint, through the player's own rating row.
//
//  Foundation only (DieKarteiCore): iOS's `SchreibblattSheet` and Android's sheet both store the
//  JSON in `recallMarksData`.
//

import Foundation

/// The learner's own ✓/✗ per row of an Abruf sheet, and which tables and rows are uncovered.
nonisolated struct SchreibblattRecallMarks: Codable, Equatable, Sendable {
    /// "<table>:<row>" → right. `table` is the writing table's number (its pass, 1-based) on the
    /// iPad, and `paperTable` for a sheet written on paper and checked on the details screen; `row`
    /// is the word's index on the sheet (not its place in a shuffled pass).
    var marks: [String: Bool] = [:]
    /// Passes uncovered whole ("Tabelle N aufdecken"). Nil for none, so older JSON reads the same.
    var shownTables: [Int]?
    /// Rows peeked one at a time (the eye in a Lösung cell), as "<table>:<row>" keys.
    var shownRows: [String]?

    /// The table number a sheet written on paper is checked under: one check per word.
    static let paperTable = 0

    static func key(table: Int, row: Int) -> String { "\(table):\(row)" }

    func mark(table: Int, row: Int) -> Bool? { marks[Self.key(table: table, row: row)] }

    /// Sets a row's mark; nil takes it back.
    mutating func set(_ right: Bool?, table: Int, row: Int) {
        marks[Self.key(table: table, row: row)] = right
    }

    // MARK: Uncovered

    func isShown(table: Int) -> Bool { shownTables?.contains(table) ?? false }

    /// A row's Lösung is showing: its table is uncovered, or the row was peeked.
    func isShown(table: Int, row: Int) -> Bool {
        isShown(table: table) || (shownRows?.contains(Self.key(table: table, row: row)) ?? false)
    }

    mutating func setShown(_ shown: Bool, table: Int) {
        var tables = Set(shownTables ?? [])
        if shown { tables.insert(table) } else { tables.remove(table) }
        shownTables = tables.isEmpty ? nil : tables.sorted()
    }

    /// Peeks one row's Lösung. Before anything is written in it, that is a miss: the row is
    /// pre-marked ✗ (the learner can still change it).
    mutating func peek(table: Int, row: Int, written: Bool) {
        let key = Self.key(table: table, row: row)
        var rows = Set(shownRows ?? [])
        rows.insert(key)
        shownRows = rows.sorted()
        if !written, marks[key] == nil { marks[key] = false }
    }

    /// "Rest richtig": every row of `table` not marked yet is marked ✓. `rows` are word indices.
    mutating func markRestRight(table: Int, rows: [Int]) {
        for row in rows where mark(table: table, row: row) == nil {
            set(true, table: table, row: row)
        }
    }

    // MARK: Counting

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

    /// The tables with a mark in them.
    var markedTables: Set<Int> {
        Set(marks.keys.compactMap { $0.split(separator: ":").first.flatMap { Int($0) } })
    }

    var isEmpty: Bool { marks.isEmpty && (shownTables ?? []).isEmpty && (shownRows ?? []).isEmpty }

    static func decode(_ data: Data?) -> SchreibblattRecallMarks {
        guard let data, let decoded = try? JSONDecoder().decode(Self.self, from: data) else { return .init() }
        return decoded
    }

    /// Nil when there is nothing to keep.
    var encoded: Data? { isEmpty ? nil : try? JSONEncoder().encode(self) }
}

nonisolated enum SchreibblattRecall {

    // MARK: - The order of each pass

    /// A seed for a new Abruf sheet's pass orders: never 0, which marks a sheet made before them.
    static func newSeed() -> Int { Int.random(in: 1...Int(Int32.max)) }

    /// Each pass's rows as word indices. Pass 1 keeps the order the words were picked in; every
    /// later pass is shuffled from `seed`, and never in the same order as the pass before it
    /// (with two words or more), so a word's place doesn't give it away. Deterministic: the same
    /// seed always lays out the same sheet, which is what keeps the ink on its rows.
    static func passOrders(wordCount: Int, passes: Int, seed: Int) -> [[Int]] {
        guard wordCount > 0, passes > 0 else { return [] }
        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(seed)))
        var orders = [Array(0..<wordCount)]
        while orders.count < passes {
            var next = Array(0..<wordCount)
            if wordCount > 1 {
                for i in stride(from: wordCount - 1, to: 0, by: -1) {
                    let j = Int(rng.next() % UInt64(i + 1))
                    next.swapAt(i, j)
                }
                if next == orders[orders.count - 1] { next.append(next.removeFirst()) }
            }
            orders.append(next)
        }
        return orders
    }

    /// SplitMix64: the same numbers on every platform, unlike the system generator.
    struct SplitMix64 {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state = state &+ 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    // MARK: - Under a table (iPad)

    /// What the strip under a pass says, and its button.
    struct TableStatus: Equatable, Sendable {
        enum Action: Equatable, Sendable {
            /// "Tabelle N aufdecken"; `prominent` once something is written in it.
            case reveal(prominent: Bool)
            /// "Rest richtig": the rows not marked yet are marked ✓.
            case restRight
        }
        var text: String
        var action: Action?
    }

    /// `rows` in the table, `written` of them with ink, `shown` when the table is uncovered;
    /// `right` and `wrong` count its marks.
    static func status(rows: Int, written: Int, shown: Bool, right: Int, wrong: Int) -> TableStatus {
        guard shown else {
            return TableStatus(text: written == 0 ? "Write all \(rows), then show the answers."
                                                  : "\(written) of \(rows) written",
                               action: .reveal(prominent: written > 0))
        }
        let open = max(0, rows - right - wrong)
        let counts = "\(right) ✓ · \(wrong) ✗" + (open > 0 ? " · \(open) open" : "")
        return TableStatus(text: counts + ". A ✗ goes to Braucht Übung.", action: open > 0 ? .restRight : nil)
    }

    // MARK: - The checkpoint

    /// A finished Abruf sheet: every word's mark per pass, and what goes to Braucht Übung.
    struct Summary: Equatable, Sendable {
        struct Word: Equatable, Sendable, Identifiable {
            var word: SchreibblattWord
            /// One per column, in `columns`' order; nil where it wasn't marked.
            var marks: [Bool?]
            var id: UUID { word.id }
            var misses: Int { marks.filter { $0 == false }.count }
        }

        /// The passes (1-based) the grid shows, or `SchreibblattRecallMarks.paperTable` (0) for a
        /// sheet checked on paper.
        var columns: [Int]
        var words: [Word]

        /// The words with a ✗, most missed first (ties in the sheet's order).
        var missed: [Word] {
            words.enumerated().filter { $0.element.misses > 0 }
                .sorted { ($0.element.misses, -$0.offset) > ($1.element.misses, -$1.offset) }
                .map(\.element)
        }

        /// Cells with no mark.
        var unmarked: Int { words.reduce(0) { $0 + $1.marks.filter { $0 == nil }.count } }

        /// A column's heading: the pass's number, or "Papier".
        static func title(column: Int) -> String {
            column == SchreibblattRecallMarks.paperTable ? "Papier" : "\(column)"
        }

        /// "2 words go to Braucht Übung: die Stadt (missed 1×) and der Löffel (2×)."
        var brauchtUebung: String {
            let missed = self.missed
            guard !missed.isEmpty else { return "No misses, so nothing goes to Braucht Übung." }
            let shown = missed.prefix(5).enumerated().map { index, word in
                "\(word.word.german) (\(index == 0 ? "missed " : "")\(word.misses)×)"
            }
            var names = SchreibblattRecall.list(Array(shown))
            if missed.count > shown.count { names = shown.joined(separator: ", ") + " and \(missed.count - shown.count) more" }
            let count = missed.count == 1 ? "1 word goes" : "\(missed.count) words go"
            return "\(count) to Braucht Übung: \(names)."
        }

        /// Where Braucht Übung is, and what it doesn't do.
        var whereToFind: String {
            missed.count == 1
                ? "Find it at the top of Neues Blatt ▸ Wörter wählen ▸ Braucht Übung. Its flashcard schedule only moves when you practise it as a card."
                : "Find them at the top of Neues Blatt ▸ Wörter wählen ▸ Braucht Übung. Their flashcard schedule only moves when you practise them as cards."
        }
    }

    /// The grid for `words` (the sheet's written words) over `passes` passes. A sheet checked on
    /// paper shows its one column ("Papier"); one checked on the iPad, its passes; both when both.
    static func summary(words: [SchreibblattWord], marks: SchreibblattRecallMarks, passes: Int) -> Summary {
        let tables = marks.markedTables
        let paper = tables.contains(SchreibblattRecallMarks.paperTable)
        let onSheet = tables.contains { $0 != SchreibblattRecallMarks.paperTable } || !paper
        let columns = (paper ? [SchreibblattRecallMarks.paperTable] : []) + (onSheet ? Array(1...max(1, passes)) : [])
        return Summary(columns: columns, words: words.enumerated().map { index, word in
            Summary.Word(word: word, marks: columns.map { marks.mark(table: $0, row: index) })
        })
    }

    /// The checkpoint's heading for an Abruf sheet on its own.
    static func checkpointTitle(practised: Bool) -> String {
        practised ? "Karten geübt" : BilingualLabel.text("Abruf fertig · Recall done")
    }

    /// "5 words, 3 passes, marked by you. Each pass in a new order."
    static func checkpointSubtitle(words: Int, passes: Int, shuffled: Bool) -> String {
        let passLabel = passes == 1 ? "1 pass" : "\(passes) passes"
        return "\(SchreibblattParts.words(words)), \(passLabel), marked by you."
            + (shuffled && passes > 1 ? " Each pass in a new order." : "")
    }

    /// The title of a new Abruf sheet of just the words missed on `title`.
    static func retryTitle(_ title: String) -> String {
        let base = title.hasPrefix("Nochmal: ") ? String(title.dropFirst("Nochmal: ".count)) : title
        return "Nochmal: \(base)"
    }

    /// "a", "a and b", "a, b and c".
    static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
    }

    // MARK: - Braucht Übung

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
