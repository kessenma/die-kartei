//
//  WriteListRound.swift
//  german-ai-flashcards
//
//  Schreiben as a list (iPad, `cards.writeFaceLayout = list`): the round's cards as rows under
//  each other, each written, shown and rated where it was written (docs/WRITING_RECALL.md ▸
//  Liste). This file is the pure part: which rows there are, what each one holds, when a chosen
//  rating counts (commit on move-on), the cards that come back at the end, what is still unrated,
//  and the row geometry. The player (`CardDeckView+WriteList`) applies each commit through the
//  same path as the one-card face's Next, so a card is rated exactly once per row.
//
//  App-only (not in DieKarteiCore): Android keeps the one-card face.
//

import CoreGraphics
import Foundation

// MARK: - The setting

/// How the Schreiben face shows a round on an iPad: one card at a time (as before) or the list.
nonisolated enum WriteFaceLayout: String, CaseIterable, Sendable {
    case oneCard
    case list

    static let key = "cards.writeFaceLayout"

    var label: String {
        switch self {
        case .oneCard: String.bi("Eine Karte · One card")
        case .list: String.bi("Liste · List")
        }
    }

    /// The line under the picker.
    static let caption = "Liste: the round's cards under each other, like an endless Schreibblatt. You write, show and rate each row where you wrote it. New words aren't shown first in the list."

    static func stored(_ defaults: UserDefaults = .standard) -> WriteFaceLayout {
        WriteFaceLayout(rawValue: defaults.string(forKey: key) ?? "") ?? .oneCard
    }

    /// The list runs when the layout says so on an iPad with the face on, in a session that rates
    /// its cards (Default with a saved deck, Anki, Leitner). Everything else keeps the one card.
    static func usesList(layout: WriteFaceLayout, iPad: Bool, faceOn: Bool, rated: Bool) -> Bool {
        layout == .list && iPad && faceOn && rated
    }
}

// MARK: - Ratings

/// Which rating row the list shows: the mode's own.
nonisolated enum WriteListMode: Sendable, Equatable {
    case anki, leitner, classic

    /// Leitner and the quiz have two buttons and no Hard.
    var twoButtons: Bool { self != .anki }
    /// A miss comes back at the end (Anki and Leitner re-queue, as in the one-card player).
    var bringsMissesBack: Bool { self != .classic }
}

/// A rating chip on a row. Anki shows all four; Leitner and the quiz show missed / knew.
nonisolated enum WriteListChip: String, CaseIterable, Hashable, Sendable {
    case missed, hard, knew, easy

    var isMiss: Bool { self == .missed }

    static func chips(for mode: WriteListMode) -> [WriteListChip] {
        mode.twoButtons ? [.missed, .knew] : [.missed, .hard, .knew, .easy]
    }

    /// The chip a revealed answer pre-selects (`WriteFaceRules.preselect`), nil for none.
    init?(_ preselect: WriteFaceRules.Preselect?) {
        switch preselect {
        case .knew: self = .knew
        case .hard: self = .hard
        case .didntKnow: self = .missed
        case nil: return nil
        }
    }

    var ankiRating: AnkiRating {
        switch self {
        case .missed: .again
        case .hard: .hard
        case .knew: .good
        case .easy: .easy
        }
    }

    /// The chip's words in a mode: Anki's own labels, Leitner's Wrong / Correct, the quiz's
    /// Didn't know / Knew it (what the one-card player's buttons say).
    func label(in mode: WriteListMode) -> String {
        switch mode {
        case .anki: ankiRating.label
        case .leitner: isMiss ? "Wrong" : "Correct"
        case .classic: isMiss ? "✗ Didn't know" : "✓ Knew it"
        }
    }
}

// MARK: - Rows

/// One row of the list: a card's showing. A card rated Didn't know comes back as a new row.
nonisolated struct WriteListRow: Identifiable, Equatable, Sendable {
    let id: Int
    /// Index into the session's cards.
    let card: Int
    /// 0 the first time, 1+ when it came back.
    let pass: Int
}

nonisolated struct WriteListRowState: Equatable, Sendable {
    /// There is ink (or typed text) in the row: the eye turns blue.
    var wrote = false
    var usedHint = false
    /// Set by Aufdecken.
    var outcome: WriteFaceOutcome?
    /// What the reveal pre-selected. A suggestion: it never counts until a chip is tapped.
    var suggested: WriteListChip?
    /// Tapped by the learner, still changeable.
    var chosen: WriteListChip?
    /// Applied to the card (folded row).
    var committed: WriteListChip?

    var isRevealed: Bool { outcome != nil }
    var isCommitted: Bool { committed != nil }
    /// Revealed and not applied yet: its rating can still change.
    var isOpen: Bool { isRevealed && !isCommitted }
    /// The chip drawn as selected: the committed one, else the tapped one.
    var shownChip: WriteListChip? { committed ?? chosen }
}

/// A row's rating applied: the player hands it to the mode's scheduler.
nonisolated struct WriteListCommit: Equatable, Sendable {
    let row: Int
    let card: Int
    let chip: WriteListChip
    /// The card comes back at the end of the list (a new row was added).
    let cameBack: Bool
}

// MARK: - The round

/// The list's state machine. Every rating is chosen by a tap (`choose`); it counts once the
/// learner moves on: works in another row (`work`), or the round reaches its end / is paused /
/// left (`commitChosen`). A suggestion alone never counts, and a revealed row nobody rated is
/// asked at the end (`unrated`), so nothing is rated silently.
nonisolated struct WriteListRound: Equatable, Sendable {
    let mode: WriteListMode
    let repeatMissed: Bool
    private(set) var rows: [WriteListRow]
    private(set) var states: [Int: WriteListRowState] = [:]
    /// The row the learner last worked in.
    private(set) var active: Int?
    /// The session's misses and returns, kept with the one-card player's rules
    /// (`AnkiSessionRules.requeue`: at most twice per card, only with "repeat missed" on).
    private(set) var lapses: Set<Int>
    private(set) var requeueCounts: [Int: Int]
    /// Distinct cards the session set out to rate (those done before the list took over included).
    let totalCards: Int
    private var nextID: Int

    /// `cards`: the cards still to ask, in order (a card may appear twice when the one-card
    /// player had re-queued it before the list took over). `totalCards` defaults to the distinct
    /// cards given.
    init(mode: WriteListMode, cards: [Int], repeatMissed: Bool, lapses: Set<Int> = [],
         requeueCounts: [Int: Int] = [:], totalCards: Int? = nil) {
        self.mode = mode
        self.repeatMissed = repeatMissed
        self.lapses = lapses
        self.requeueCounts = requeueCounts
        var seen: [Int: Int] = [:]
        var made: [WriteListRow] = []
        for (id, card) in cards.enumerated() {
            made.append(WriteListRow(id: id, card: card, pass: seen[card, default: 0]))
            seen[card, default: 0] += 1
        }
        rows = made
        nextID = cards.count
        self.totalCards = max(totalCards ?? 0, Set(cards).count)
    }

    func state(_ row: Int) -> WriteListRowState { states[row] ?? WriteListRowState() }
    func row(_ id: Int) -> WriteListRow? { rows.first { $0.id == id } }

    // MARK: Events

    /// The learner works in `row` (the pen, typing, the hint, Aufdecken): every other open row
    /// with a tapped rating counts now. Returns what was applied, in row order.
    mutating func work(in row: Int) -> [WriteListCommit] {
        active = row
        return commit { $0 != row }
    }

    /// Ink or typed text came or went in a row. Writing is working there.
    mutating func noteWriting(_ row: Int, wrote: Bool) -> [WriteListCommit] {
        guard !state(row).isRevealed else { return [] }
        states[row, default: WriteListRowState()].wrote = wrote
        return wrote ? work(in: row) : []
    }

    mutating func useHint(_ row: Int) -> [WriteListCommit] {
        guard !state(row).isRevealed else { return [] }
        states[row, default: WriteListRowState()].usedHint = true
        return work(in: row)
    }

    /// Aufdecken: the row shows its answer and the reveal's suggestion. Nothing is applied.
    mutating func reveal(_ row: Int, outcome: WriteFaceOutcome) -> [WriteListCommit] {
        guard self.row(row) != nil, !state(row).isRevealed else { return [] }
        let commits = work(in: row)
        var next = state(row)
        next.outcome = outcome
        next.suggested = WriteListChip(WriteFaceRules.preselect(outcome, twoButtons: mode.twoButtons))
        states[row] = next
        return commits
    }

    /// A chip tapped on an open row. False when the row isn't revealed, is already applied, or the
    /// chip isn't one of the mode's.
    @discardableResult
    mutating func choose(_ chip: WriteListChip, for row: Int) -> Bool {
        guard state(row).isOpen, WriteListChip.chips(for: mode).contains(chip) else { return false }
        states[row, default: WriteListRowState()].chosen = chip
        return true
    }

    /// The end of the round, a pause or leaving: every open row with a tapped rating counts.
    /// Rows with only a suggestion stay open (asked at the end).
    mutating func commitChosen() -> [WriteListCommit] {
        commit { _ in true }
    }

    private mutating func commit(where include: (Int) -> Bool) -> [WriteListCommit] {
        var out: [WriteListCommit] = []
        for row in rows where include(row.id) {
            let current = state(row.id)
            guard current.isOpen, let chip = current.chosen else { continue }
            states[row.id, default: WriteListRowState()].committed = chip
            var cameBack = false
            if chip.isMiss, mode.bringsMissesBack {
                // The one-card player's rule, with the card's return at the end of the list.
                var scratch = rows.map(\.card)
                cameBack = AnkiSessionRules.requeue(row.card, into: &scratch, after: scratch.count,
                                                    lapses: &lapses, counts: &requeueCounts,
                                                    repeatMissed: repeatMissed)
                if cameBack {
                    rows.append(WriteListRow(id: nextID, card: row.card, pass: row.pass + 1))
                    nextID += 1
                }
            }
            out.append(WriteListCommit(row: row.id, card: row.card, chip: chip, cameBack: cameBack))
        }
        return out
    }

    // MARK: Where the round stands

    /// Rows not shown yet.
    var unrevealedCount: Int { rows.filter { !state($0.id).isRevealed }.count }

    /// Revealed rows nobody rated: asked at the end.
    var unrated: [WriteListRow] { rows.filter { state($0.id).isOpen && state($0.id).chosen == nil } }

    /// Every row is shown and every open row has a tapped rating: "Runde abschließen" may apply them.
    var canFinish: Bool {
        unrevealedCount == 0 && unrated.isEmpty && rows.contains { state($0.id).isOpen }
    }

    /// Every row applied.
    var isFinished: Bool { rows.allSatisfy { state($0.id).isCommitted } }

    /// Distinct cards still to rate (a card that comes back counts once).
    var remainingCards: Int { Set(rows.filter { !state($0.id).isCommitted }.map(\.card)).count }

    /// Distinct cards rated at least once, for "3 von 12 bewertet" (a card that came back was
    /// rated: it counts; cards missed before a pause are in `lapses`).
    var doneCards: Int {
        let rated = Set(rows.filter { state($0.id).isCommitted }.map(\.card))
        let notYet = Set(rows.map(\.card)).subtracting(rated).subtracting(lapses)
        return max(0, totalCards - notYet.count)
    }

    /// A "Kommt wieder · Again" line goes above this row: the first of a run of returns.
    func startsReturns(at index: Int) -> Bool {
        guard rows.indices.contains(index), rows[index].pass > 0 else { return false }
        return index == 0 || rows[index - 1].pass == 0
    }

    /// The queue as the one-card player keeps it, for pause/resume: applied rows first (in row
    /// order), then the rest; `done` is how many are applied. A resumed session continues at the
    /// first row not applied, so nothing is rated twice.
    var savedOrder: (cards: [Int], done: Int) {
        let applied = rows.filter { state($0.id).isCommitted }.map(\.card)
        let open = rows.filter { !state($0.id).isCommitted }.map(\.card)
        return (applied + open, applied.count)
    }

    /// The first row not applied yet (the one-card player's current card if the list is left).
    var firstOpenCard: Int? { rows.first { !state($0.id).isCommitted }?.card }

    /// An empty round (no rows), for a binding's fallback.
    static let empty = WriteListRound(mode: .classic, cards: [], repeatMissed: false)
}

// MARK: - Geometry

/// Row sizes and where things sit in a row, in points. Each row has its own canvas, so a stroke
/// always belongs to the row it was written in; within a row the ruled bands decide where the
/// German goes once shown (under the ink, its letters lined up with the ink's).
nonisolated enum WriteListLayout {
    /// A word: three ruled bands (exercise-book lines about 39 points apart).
    static let rowHeight: CGFloat = 124
    /// A phrase or a gap sentence: a longer cue and a longer answer.
    static let tallRowHeight: CGFloat = 164
    /// A rated row, folded to one line.
    static let foldedHeight: CGFloat = 80
    static let tallFoldedHeight: CGFloat = 108
    /// Under the strip of a revealed row when the German can't sit in the band under the ink.
    static let answerBand: CGFloat = 40
    static let cueWidth: CGFloat = 236
    static let endWidth: CGFloat = 76
    /// The paper is drawn at this zoom, as on the one-card pad.
    static let zoom: CGFloat = 1.4
    /// The paper's line spacing in its own points (`PencilBlankPaper`'s default).
    static let lineSpacing: CGFloat = 28
    /// The widest a row gets (landscape, a 13" iPad).
    static let maxRowWidth: CGFloat = 900

    /// A row is tall for a phrase card or a sentence with a gap.
    static func isTall(kind: WriteRecallPrompt.Kind, isPhrase: Bool) -> Bool {
        kind != .cue || isPhrase
    }

    static func height(tall: Bool) -> CGFloat { tall ? tallRowHeight : rowHeight }
    static func foldedHeight(tall: Bool) -> CGFloat { tall ? tallFoldedHeight : foldedHeight }

    /// The writing strip's width in a row this wide.
    static func stripWidth(rowWidth: CGFloat) -> CGFloat {
        max(160, min(rowWidth, maxRowWidth) - cueWidth - endWidth)
    }

    /// The paper behind a strip, in its own points: drawn at `zoom`, fitted to the strip's width.
    static func sheetSize(strip: CGSize) -> CGSize {
        CGSize(width: (strip.width / zoom).rounded(), height: (strip.height / zoom).rounded())
    }

    /// One ruled band's height on screen.
    static var bandHeight: CGFloat { lineSpacing * zoom }

    /// Ruled bands in a strip this tall (the lines between them are the paper's).
    static func bandCount(stripHeight: CGFloat) -> Int {
        max(1, Int((stripHeight / bandHeight).rounded(.down)))
    }

    /// The band (0 at the top) holding a point `y` points down the strip, clamped to the strip.
    static func band(atY y: CGFloat, stripHeight: CGFloat) -> Int {
        let count = bandCount(stripHeight: stripHeight)
        return min(max(0, Int((y / bandHeight).rounded(.down))), count - 1)
    }

    /// Where the shown German goes: left-aligned with the ink (`x`, strip points) and in the band
    /// under the band holding the ink's middle (`band`), or under the strip (`band` nil) when the
    /// ink reaches into the last band or there is no ink. `inkBounds` is in the paper's points;
    /// `answerWidth` keeps the German inside the strip.
    static func answerSlot(inkBounds: CGRect?, stripSize: CGSize, answerWidth: CGFloat,
                           inset: CGFloat = 12) -> (x: CGFloat, band: Int?) {
        let maxX = max(inset, stripSize.width - answerWidth - inset)
        guard let ink = inkBounds, !ink.isNull, !ink.isEmpty else { return (inset, nil) }
        let x = min(max(inset, ink.minX * zoom), maxX)
        let count = bandCount(stripHeight: stripSize.height)
        let middle = band(atY: ink.midY * zoom, stripHeight: stripSize.height)
        let next = middle + 1
        // The ink must end within its band (a small descender's slack) so the German doesn't sit on it.
        let inkBottom = ink.maxY * zoom
        guard next < count, inkBottom <= CGFloat(next) * bandHeight + 8 else { return (x, nil) }
        return (x, next)
    }

    /// The ink shrunk (never grown) to fit a folded row's line, keeping its shape. `ink` is the
    /// ink's size in the paper's points.
    static func foldedInkSize(ink: CGSize, maxWidth: CGFloat, maxHeight: CGFloat) -> CGSize {
        guard ink.width > 0, ink.height > 0, maxWidth > 0, maxHeight > 0 else { return .zero }
        let onScreen = CGSize(width: ink.width * zoom, height: ink.height * zoom)
        let scale = min(1, maxWidth / onScreen.width, maxHeight / onScreen.height)
        return CGSize(width: onScreen.width * scale, height: onScreen.height * scale)
    }
}
