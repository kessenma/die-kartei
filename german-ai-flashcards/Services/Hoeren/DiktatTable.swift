//
//  DiktatTable.swift
//  german-ai-flashcards
//
//  Diktat as a table (docs/HOEREN.md ▸ Diktat als Tabelle): Diktat ▸ Wörter on an iPad, every word
//  a row. The left column holds a speaker per row, the right is ruled writing space (one Pencil
//  canvas for the whole table, or a text field per row with the keyboard). Two ways on:
//
//  - Ich tippe · I tap: the learner taps the next row's speaker when ready.
//  - Weiter von selbst · Auto (default): the word plays, the learner writes, and when the pen has
//    rested for a moment (1.5 s; 0.8 to 3 s) the next row's word plays. Any stroke starts the wait
//    over; ▸ at the row's end (or a squeeze set to Weiter) goes on at once.
//
//  After the last word, Alle aufdecken shows every word with its English; the learner marks each
//  row ✓ or ✗ (Rest richtig marks the open ones ✓). Typed rows come pre-marked by `DiktatScorer`,
//  and the mark can still be changed. Rows never lock before the reveal.
//
//  Pure and Foundation only (DieKarteiCore): the wait (`DiktatTableFlow`), which row a stroke
//  belongs to (`DiktatTableGeometry`), and the marks turned into round items (`DiktatTableRound`).
//  The screen is iOS's `DiktatTableView`. Like every Diktat, nothing here touches a card's
//  schedule or `applyDrillResult`.
//

import Foundation

extension DiktatPrefs {
    /// Diktat ▸ Wörter as a table on an iPad. Default on.
    static let tableKey = "hoeren.diktatTable"
    /// `DiktatTableMode`. Default auto.
    static let tableModeKey = "hoeren.diktatTableMode"
    /// Seconds the pen rests before Auto plays the next word. Default 1.5.
    static let tablePauseKey = "hoeren.diktatTablePause"
}

/// How the table goes on to the next word.
nonisolated enum DiktatTableMode: String, CaseIterable, Identifiable, Sendable {
    /// The learner taps the next speaker.
    case tap
    /// The next word plays once the pen has rested for the pause.
    case auto

    var id: String { rawValue }

    var label: String {
        switch self {
        case .tap: BilingualLabel.text("Ich tippe · I tap")
        case .auto: BilingualLabel.text("Weiter von selbst · Auto")
        }
    }
}

/// The pause before Auto plays the next word.
nonisolated enum DiktatTablePause {
    static let standard = 1.5
    static let range: ClosedRange<Double> = 0.8...3
    /// The choices the table offers.
    static let steps: [Double] = [0.8, 1, 1.5, 2, 2.5, 3]

    static func clamped(_ seconds: Double) -> Double {
        guard seconds.isFinite else { return standard }
        return min(max(seconds, range.lowerBound), range.upperBound)
    }

    /// "1,5 s", "1 s": German decimals.
    static func label(_ seconds: Double) -> String {
        let s = clamped(seconds)
        let tenths = Int((s * 10).rounded())
        return tenths % 10 == 0 ? "\(tenths / 10) s" : "\(tenths / 10),\(tenths % 10) s"
    }
}

/// What the screen should do after an event: nothing, or play a row's word.
nonisolated enum DiktatTableCommand: Equatable, Sendable {
    case none
    case play(Int)
}

/// The table's state: which rows have been heard, the wait before Auto goes on, the reveal and the
/// learner's marks. The screen feeds it events (a speaker tapped, the voice done, the pen down and
/// up, a clock tick) and plays what it returns.
nonisolated struct DiktatTableFlow: Equatable, Sendable {
    let count: Int
    private(set) var mode: DiktatTableMode
    private(set) var pause: Double

    /// Rows heard so far: rows `0..<played`. The next to play is `played`.
    private(set) var played = 0
    /// Plays per row: the first is the hearing, the rest are replays (counted).
    private(set) var plays: [Int]
    /// Rows played slowly at least once.
    private(set) var slowRows: Set<Int> = []
    /// The row the voice is reading now.
    private(set) var speaking: Int?
    /// When Auto plays the next word, if the pen stays off the glass until then.
    private(set) var deadline: Date?
    /// The pen is on the glass: the wait holds.
    private(set) var penIsDown = false
    /// The learner wrote something since the newest word played; Auto waits for that.
    private(set) var wroteSincePlay = false
    /// Alle aufdecken was pressed: the dictation is over.
    private(set) var isRevealed = false
    /// Rows showing their word (all after the reveal; one by one in study mode).
    private(set) var revealedRows: Set<Int> = []
    /// ✓ true, ✗ false, nil open.
    private(set) var marks: [Bool?]

    init(count: Int, mode: DiktatTableMode = .auto, pause: Double = DiktatTablePause.standard) {
        self.count = max(0, count)
        self.mode = mode
        self.pause = DiktatTablePause.clamped(pause)
        plays = Array(repeating: 0, count: max(0, count))
        marks = Array(repeating: nil, count: max(0, count))
    }

    var allPlayed: Bool { played >= count }
    /// The newest row heard (where the learner is writing).
    var current: Int? { played > 0 ? played - 1 : nil }
    /// The row whose speaker plays next.
    var next: Int? { allPlayed || isRevealed ? nil : played }

    // MARK: Playing

    /// The round opens: Auto reads the first word, Ich tippe waits for a tap.
    mutating func start(slow: Bool = false) -> DiktatTableCommand {
        guard mode == .auto, played == 0, count > 0 else { return .none }
        return advance(slow: slow)
    }

    /// A row's speaker: the next row plays it (and goes on), a heard row is heard again (a replay,
    /// counted), a row further down waits its turn.
    mutating func tapSpeaker(_ row: Int, slow: Bool = false) -> DiktatTableCommand {
        guard row >= 0, row < count else { return .none }
        if row < played {
            plays[row] += 1
            if slow { slowRows.insert(row) }
            speaking = row
            deadline = nil
            return .play(row)
        }
        guard row == played, !isRevealed else { return .none }
        return advance(slow: slow)
    }

    /// ▸ at the row's end, or a squeeze: the next word now.
    mutating func goOn(slow: Bool = false) -> DiktatTableCommand {
        guard !allPlayed, !isRevealed else { return .none }
        return advance(slow: slow)
    }

    /// The voice stopped (at its end or stopped). With writing already done, Auto's wait starts.
    mutating func speechEnded(now: Date) {
        speaking = nil
        arm(now: now)
    }

    /// The pen touched the glass (or a key was pressed): the wait holds.
    mutating func penDown() {
        penIsDown = true
        deadline = nil
    }

    /// The pen lifted (a stroke landed, a word was typed): the wait starts over.
    mutating func penUp(now: Date) {
        penIsDown = false
        wroteSincePlay = true
        arm(now: now)
    }

    /// The clock: Auto plays the next word once the wait is over.
    mutating func tick(now: Date, slow: Bool = false) -> DiktatTableCommand {
        guard mode == .auto, let deadline, now >= deadline, speaking == nil, !penIsDown,
              !allPlayed, !isRevealed else { return .none }
        return advance(slow: slow)
    }

    /// How far the wait has run, 0 to 1 (the gold ring); nil when nothing is waiting.
    func progress(now: Date) -> Double? {
        guard let deadline, pause > 0 else { return nil }
        let left = deadline.timeIntervalSince(now)
        return min(1, max(0, 1 - left / pause))
    }

    mutating func setMode(_ mode: DiktatTableMode, now: Date) {
        self.mode = mode
        deadline = nil
        if mode == .auto { arm(now: now) }
    }

    mutating func setPause(_ seconds: Double) {
        pause = DiktatTablePause.clamped(seconds)
    }

    private mutating func advance(slow: Bool) -> DiktatTableCommand {
        let row = played
        played += 1
        plays[row] += 1
        if slow { slowRows.insert(row) }
        speaking = row
        deadline = nil
        wroteSincePlay = false
        return .play(row)
    }

    private mutating func arm(now: Date) {
        guard mode == .auto, wroteSincePlay, speaking == nil, !penIsDown, !allPlayed, !isRevealed else {
            if mode != .auto || allPlayed || isRevealed { deadline = nil }
            return
        }
        deadline = now.addingTimeInterval(pause)
    }

    // MARK: Reveal and marks

    /// Alle aufdecken: after the last word, or at any time in study mode.
    func canRevealAll(study: Bool) -> Bool {
        !isRevealed && played > 0 && (allPlayed || study)
    }

    /// Every heard row shows its word; rows never played drop out of the round.
    mutating func revealAll() {
        guard played > 0 else { return }
        isRevealed = true
        deadline = nil
        revealedRows = Set(0..<played)
    }

    /// Study mode: one heard row shows its word, the rest go on.
    mutating func reveal(row: Int) {
        guard row >= 0, row < played else { return }
        revealedRows.insert(row)
    }

    /// ✓ or ✗ on a revealed row; the same mark again opens it.
    mutating func mark(_ row: Int, right: Bool) {
        guard revealedRows.contains(row) else { return }
        marks[row] = marks[row] == right ? nil : right
    }

    /// A typed row's mark from `DiktatScorer`, set when it is revealed.
    mutating func setMark(_ row: Int, _ value: Bool?) {
        guard row >= 0, row < count else { return }
        marks[row] = value
    }

    /// Rest richtig: every revealed row still open is marked ✓.
    mutating func markRestRight() {
        for row in revealedRows where marks[row] == nil { marks[row] = true }
    }

    /// Revealed rows not yet marked.
    var openCount: Int { revealedRows.filter { marks[$0] == nil }.count }
    /// Fertig: everything heard is revealed and marked.
    var canFinish: Bool { isRevealed && openCount == 0 }
    var rightCount: Int { (0..<played).filter { marks[$0] == true }.count }
    var replays: Int { plays.reduce(0) { $0 + max(0, $1 - 1) } }
}

/// The table's rows in the canvas's space: points, top of the first row at 0.
nonisolated struct DiktatTableGeometry: Equatable, Sendable {
    var rowHeight: Double
    var rows: Int

    static let minimumRowHeight = 64.0
    static let maximumRowHeight = 96.0

    /// A row height that fits `rows` into `height` points, kept between 64 and 96 (more rows than
    /// that scroll).
    static func rowHeight(fitting rows: Int, in height: Double) -> Double {
        guard rows > 0, height.isFinite, height > 0 else { return maximumRowHeight }
        return min(maximumRowHeight, max(minimumRowHeight, (height / Double(rows)).rounded(.down)))
    }

    var height: Double { rowHeight * Double(max(0, rows)) }

    func top(of row: Int) -> Double { rowHeight * Double(row) }

    /// The row a stroke belongs to, by its middle: a capital or a descender crossing a line stays
    /// with its word, and so does a late umlaut dot. Nil outside the table.
    func row(forStrokeFrom minY: Double, to maxY: Double) -> Int? {
        guard rowHeight > 0, rows > 0, minY.isFinite, maxY.isFinite else { return nil }
        let mid = (minY + maxY) / 2
        guard mid >= 0, mid < height else { return nil }
        return min(rows - 1, Int(mid / rowHeight))
    }

    /// The rows with ink in them, from the strokes' vertical extents.
    func rowsWithInk(_ strokes: [(minY: Double, maxY: Double)]) -> Set<Int> {
        Set(strokes.compactMap { row(forStrokeFrom: $0.minY, to: $0.maxY) })
    }
}

/// A finished table as the round's items.
nonisolated enum DiktatTableRound {

    /// A typed row scored as today (`DiktatScorer`, the first word's case counts).
    static func scored(_ sentence: DiktatSentence, typed: String, strictSpelling: Bool) -> DiktatResult {
        DiktatScorer.score(reference: sentence.text, typed: typed, focusByWord: sentence.focuses,
                           firstWordCaseFree: false, strictSpelling: strictSpelling)
    }

    /// One row. `typed` nil: written in ink, and the learner's mark is the score (a ✗ counts every
    /// word of the row missed, a ✓ every word right; nothing reads ink). Typed: scored by
    /// `DiktatScorer`, and a mark the learner changed wins (`selfMarked`).
    static func item(row: Int, sentence: DiktatSentence, typed: String?, mark: Bool?, plays: Int,
                     slow: Bool, voice: String?, strictSpelling: Bool) -> HoerenItem {
        var item = HoerenItem(id: row, expected: sentence.text, spoken: sentence.text)
        item.replays = max(0, plays - 1)
        item.slow = slow
        item.sentenceSourceRaw = sentence.source.rawValue
        item.headword = sentence.headword
        item.headwordEnglish = sentence.headwordEnglish
        item.voice = voice
        if let typed {
            let result = scored(sentence, typed: typed, strictSpelling: strictSpelling)
            item.typed = typed
            item.diktat = result
            item.correct = mark ?? result.isPerfect
            if let mark, mark != result.isPerfect { item.selfMarked = mark }
        } else {
            let right = mark ?? true
            let count = DiktatScorer.words(sentence.text).count
            item.diktat = DiktatScorer.selfChecked(reference: sentence.text, missed: right ? [] : Set(0..<count))
            item.correct = right
            item.selfChecked = true
            item.selfMarked = right
        }
        return item
    }

    /// The heard rows as items, in order. `typed[row]` nil for ink.
    static func items(flow: DiktatTableFlow, sentences: [DiktatSentence], typed: [String?],
                      voices: [String?], strictSpelling: Bool) -> [HoerenItem] {
        (0..<min(flow.played, sentences.count)).map { row in
            item(row: row, sentence: sentences[row], typed: typed.indices.contains(row) ? typed[row] : nil,
                 mark: flow.marks[row], plays: flow.plays[row], slow: flow.slowRows.contains(row),
                 voice: voices.indices.contains(row) ? voices[row] : nil, strictSpelling: strictSpelling)
        }
    }

    /// The rows marked wrong, for „Nur diese nochmal“.
    static func misses(_ items: [HoerenItem]) -> [Int] {
        items.filter { !$0.correct }.map(\.id)
    }

    /// „8 of 10 right, by your own marks. 2 replays (counted).“
    static func summary(_ items: [HoerenItem]) -> String {
        let right = items.filter(\.correct).count
        let replays = items.reduce(0) { $0 + $1.replays }
        let own = items.contains { $0.selfMarked != nil || $0.selfChecked == true }
        var line = "\(right) of \(items.count) right" + (own ? ", by your own marks." : ".")
        if replays > 0 { line += " \(replays) \(replays == 1 ? "replay" : "replays") (counted)." }
        return line
    }
}
