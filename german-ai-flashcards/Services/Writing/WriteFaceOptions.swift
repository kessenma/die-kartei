//
//  WriteFaceOptions.swift
//  german-ai-flashcards
//
//  The Schreiben face's options (docs/WRITING_RECALL.md ▸ Settings), shared with Android
//  (DieKarteiCore): how a small slip is rated, which cards a session asks, and where the Pencil
//  pad sits. Pure, so the rules are tested once; the screens only bind to the keys.
//

import Foundation

// MARK: - A small slip

/// What Aufdecken pre-selects for a small slip: a letter or two off in a long word
/// (`WrittenVerdict.spelling`, "Bereitstelung"). Umlauts, ß, endings and articles are not small
/// slips (invariant 9). Default: mild (Kyle, 2026-12-04: Didn't know for one letter is harsh).
nonisolated enum WriteSlipRule: String, CaseIterable, Sendable {
    /// Didn't know (Anki Again, Leitner Wrong, quiz ✗), as before.
    case strict
    /// Anki pre-selects Hard; a mode with two buttons (Leitner, the quiz) chooses nothing.
    case mild
    /// Nothing is chosen: the learner rates it.
    case none

    static let key = "cards.writeFaceSlip"
    static let standard = WriteSlipRule.mild

    static func stored(_ defaults: UserDefaults = SharedDefaults.store) -> WriteSlipRule {
        defaults.string(forKey: key).flatMap(WriteSlipRule.init(rawValue:)) ?? standard
    }

    var label: String {
        switch self {
        case .strict: BilingualLabel.text("Streng · Didn't know")
        case .mild: BilingualLabel.text("Mild · Hard")
        case .none: BilingualLabel.text("Nichts vorwählen · Choose nothing")
        }
    }

    var caption: String {
        switch self {
        case .strict: "A letter off counts as Didn't know."
        case .mild: "A letter off chooses Hard in Anki; in Leitner and the quiz you choose."
        case .none: "A letter off chooses nothing: you rate it."
        }
    }
}

// MARK: - Which cards

/// Which cards a session asks while the Schreiben face is on (Kyle, 2026-12-04: phrase cards never
/// came up when he wanted to try them). Applied when the session is dealt; All changes nothing.
nonisolated enum WriteCardFilter: String, CaseIterable, Sendable {
    case all
    /// Phrase cards only (`CardKind.isPhrase`).
    case phrases
    /// Cards never reviewed: the ones look–cover–write shows first.
    case newWords

    static let key = "cards.writeFaceCards"

    static func stored(_ defaults: UserDefaults = SharedDefaults.store) -> WriteCardFilter {
        defaults.string(forKey: key).flatMap(WriteCardFilter.init(rawValue:)) ?? .all
    }

    var label: String {
        switch self {
        case .all: BilingualLabel.text("Alle · All")
        case .phrases: BilingualLabel.text("Nur Phrasen · Phrases")
        case .newWords: BilingualLabel.text("Nur neue Wörter · New words")
        }
    }

    func keeps(isPhrase: Bool, neverReviewed: Bool) -> Bool {
        switch self {
        case .all: true
        case .phrases: isPhrase
        case .newWords: neverReviewed
        }
    }

    /// The session's play order with only the cards this filter keeps, in the same order. With the
    /// face off nothing is filtered.
    func apply(to order: [Int], faceOn: Bool, isPhrase: (Int) -> Bool, neverReviewed: (Int) -> Bool) -> [Int] {
        guard faceOn, self != .all else { return order }
        return order.filter { keeps(isPhrase: isPhrase($0), neverReviewed: neverReviewed($0)) }
    }

    /// Said plainly when the filter leaves nothing to ask.
    var emptyMessage: String {
        switch self {
        case .all: "No cards to ask."
        case .phrases: "This deck has no phrase cards. Choose All to start."
        case .newWords: "No new words here: every card has been reviewed. Choose All to start."
        }
    }

    /// "3 of 40 cards": how many a filtered session asks.
    static func countLine(_ kept: Int, of total: Int) -> String {
        "\(kept) of \(total) \(total == 1 ? "card" : "cards")"
    }
}

// MARK: - The Pencil pad's place

/// A rectangle in points (Foundation-only and plain, so Android's core builds it the same way).
nonisolated struct PadRect: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var maxX: Double { x + width }
    var maxY: Double { y + height }
}

/// Where the Pencil pad sits on the Schreiben face, as fractions (0…1) of the writing area, so it
/// is the same from deck to deck and follows a rotation. Stored globally as "x,y,w,h"
/// (`key`); nothing stored is the default place (`defaultRect`). Zurücksetzen removes it.
nonisolated struct WritePadFrame: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    static let key = "cards.writeFacePadFrame"
    /// The smallest pad: a short word with its article still fits.
    static let minWidth = 220.0
    static let minHeight = 120.0
    /// The default pad: as wide as the area up to this, centred, at the top of the area.
    static let defaultMaxWidth = 680.0
    /// Taller than the first five-line strip (about 160 points), Kyle's iPad feedback 2026-12-04.
    static let defaultHeight = 300.0

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    /// Parses a stored value; nil for empty or anything unreadable (then the default applies).
    init?(stored: String) {
        let parts = stored.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 4, let x = parts[0], let y = parts[1], let w = parts[2], let h = parts[3],
              [x, y, w, h].allSatisfy({ $0.isFinite }), w > 0, h > 0 else { return nil }
        self.init(x: x, y: y, width: w, height: h)
    }

    var stored: String {
        [x, y, width, height].map { String(format: "%.4f", $0) }.joined(separator: ",")
    }

    /// The pad in an area of `areaWidth` × `areaHeight` points, kept inside it.
    func rect(areaWidth: Double, areaHeight: Double) -> PadRect {
        Self.clamp(PadRect(x: x * areaWidth, y: y * areaHeight, width: width * areaWidth, height: height * areaHeight),
                   areaWidth: areaWidth, areaHeight: areaHeight)
    }

    /// A rect in points as fractions of its area.
    static func normalised(_ rect: PadRect, areaWidth: Double, areaHeight: Double) -> WritePadFrame {
        guard areaWidth > 0, areaHeight > 0 else { return WritePadFrame(x: 0, y: 0, width: 1, height: 1) }
        return WritePadFrame(x: rect.x / areaWidth, y: rect.y / areaHeight,
                             width: rect.width / areaWidth, height: rect.height / areaHeight)
    }

    /// The default place: centred, as wide as the area up to `defaultMaxWidth`, `defaultHeight`
    /// tall (or the whole area when it is shorter), at its top.
    static func defaultRect(areaWidth: Double, areaHeight: Double) -> PadRect {
        let width = min(max(areaWidth, 0), defaultMaxWidth)
        let height = min(max(areaHeight, 0), defaultHeight)
        return PadRect(x: (max(areaWidth, 0) - width) / 2, y: 0, width: width, height: height)
    }

    /// The pad for a stored value (nil or unreadable: the default).
    static func rect(stored: String?, areaWidth: Double, areaHeight: Double) -> PadRect {
        if let stored, let frame = WritePadFrame(stored: stored) {
            return frame.rect(areaWidth: areaWidth, areaHeight: areaHeight)
        }
        return defaultRect(areaWidth: areaWidth, areaHeight: areaHeight)
    }

    /// At least the minimum size (or the whole area when that is smaller), no bigger than the area,
    /// and wholly inside it.
    static func clamp(_ rect: PadRect, areaWidth: Double, areaHeight: Double) -> PadRect {
        let aw = max(areaWidth, 0), ah = max(areaHeight, 0)
        let width = min(max(rect.width, min(minWidth, aw)), aw)
        let height = min(max(rect.height, min(minHeight, ah)), ah)
        let x = min(max(rect.x, 0), aw - width)
        let y = min(max(rect.y, 0), ah - height)
        return PadRect(x: x, y: y, width: width, height: height)
    }

    /// Dragged by its grip: the same size, moved, kept inside the area.
    static func moved(_ rect: PadRect, dx: Double, dy: Double, areaWidth: Double, areaHeight: Double) -> PadRect {
        clamp(PadRect(x: rect.x + dx, y: rect.y + dy, width: rect.width, height: rect.height),
              areaWidth: areaWidth, areaHeight: areaHeight)
    }

    /// Dragged by its corner handle (bottom right): the top-left corner stays, the size follows the
    /// drag, at least the minimum and not past the area's edge.
    static func resized(_ rect: PadRect, dw: Double, dh: Double, areaWidth: Double, areaHeight: Double) -> PadRect {
        let aw = max(areaWidth, 0), ah = max(areaHeight, 0)
        let width = min(max(rect.width + dw, min(minWidth, aw)), aw - rect.x)
        let height = min(max(rect.height + dh, min(minHeight, ah)), ah - rect.y)
        return clamp(PadRect(x: rect.x, y: rect.y, width: width, height: height), areaWidth: aw, areaHeight: ah)
    }
}
