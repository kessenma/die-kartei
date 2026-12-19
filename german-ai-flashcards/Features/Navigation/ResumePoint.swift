//
//  ResumePoint.swift
//  german-ai-flashcards
//
//  Where the learner left a saved thing (docs/NAVIGATION.md ▸ Follow-ups, open question 8): a
//  room's Weiter row opens the thing at that spot, not at its top. One small model for every
//  reader: the scroll offset (what puts the screen back), the share of the page read (the label,
//  and the fallback when the page got shorter or longer), an optional index for screens that
//  know their own unit (a card, a table), and when it was left. Stored on this device
//  (UserDefaults `nav.resumePoints`, newest first). Foundation-only and shared with Android.
//

import Foundation

nonisolated struct ResumePoint: Codable, Hashable, Sendable {
    /// The thing: a `MeinsItemRef.key` ("geschichten:<uuid>").
    var key: String
    /// The top of what was on screen, in points from the top of the content.
    var offset: Double
    /// `offset` as a share of everything that could be scrolled (0 = top, 1 = the end).
    var fraction: Double
    /// The screen's own unit, when it has one (a card number, a writing table).
    var index: Int?
    var updatedAt: Date

    init(key: String, offset: Double, fraction: Double, index: Int? = nil, updatedAt: Date) {
        self.key = key
        self.offset = max(0, offset)
        self.fraction = min(1, max(0, fraction))
        self.index = index
        self.updatedAt = updatedAt
    }

    var ref: MeinsItemRef? { MeinsItemRef(key: key) }

    /// From a scroll view's numbers: `offset` is the content offset below the top inset,
    /// `contentHeight` and `viewportHeight` what the view measured.
    static func at(key: String, offset: Double, contentHeight: Double, viewportHeight: Double,
                   index: Int? = nil, now: Date) -> ResumePoint {
        let scrollable = max(0, contentHeight - viewportHeight)
        let fraction = scrollable > 0 ? offset / scrollable : 0
        return ResumePoint(key: key, offset: offset, fraction: fraction, index: index, updatedAt: now)
    }

    /// Where to scroll back to on a page that measures `contentHeight` now: the same offset when
    /// it still fits, else the same share of the page (pictures not loaded yet, a translation
    /// shown instead, another device's text size). Never past the end.
    func restoreOffset(contentHeight: Double, viewportHeight: Double) -> Double {
        let scrollable = max(0, contentHeight - viewportHeight)
        guard scrollable > 0 else { return 0 }
        if offset <= scrollable { return offset }
        return min(scrollable, fraction * scrollable)
    }

    /// The page is long enough to scroll straight to the saved offset.
    func fits(contentHeight: Double, viewportHeight: Double) -> Bool {
        contentHeight - viewportHeight >= offset - 1
    }

    /// The top of the page: nothing to come back to inside it.
    var isAtTop: Bool { offset < 24 }

    /// The Weiter row's line: "bei 40 %" / "at 40%", or the screen's own unit.
    func caption(unit: (de: String, en: String)? = nil) -> (de: String, en: String) {
        if let index, let unit { return ("\(unit.de) \(index + 1)", "\(unit.en) \(index + 1)") }
        if isAtTop { return ("am Anfang", "at the start") }
        let percent = Int((fraction * 100).rounded())
        if percent >= 98 { return ("am Ende", "at the end") }
        return ("bei \(max(1, percent)) %", "at \(max(1, percent))%")
    }
}

nonisolated enum ResumePoints {
    static let defaultsKey = "nav.resumePoints"
    /// Enough for every room's recent things; older spots fall off.
    static let limit = 40

    static func decode(_ data: Data?) -> [ResumePoint] {
        guard let data, let points = try? JSONDecoder().decode([ResumePoint].self, from: data) else { return [] }
        return points
    }

    static func encode(_ points: [ResumePoint]) -> Data? {
        try? JSONEncoder().encode(points)
    }

    /// `point` replaces the thing's old spot and goes first; capped at `limit`.
    static func recording(_ point: ResumePoint, in points: [ResumePoint]) -> [ResumePoint] {
        Array(([point] + points.filter { $0.key != point.key }).prefix(limit))
    }

    static func point(for key: String, in points: [ResumePoint]) -> ResumePoint? {
        points.first { $0.key == key }
    }

    /// Weiter for a room: the thing of the room's `kinds` left most recently that still
    /// `exists`. Nil when the learner hasn't left one there yet (the room then shows its newest
    /// thing, as before).
    static func weiter(kinds: Set<MeinsKind>, in points: [ResumePoint],
                       exists: (MeinsItemRef) -> Bool) -> ResumePoint? {
        points.sorted { $0.updatedAt > $1.updatedAt }.first { point in
            guard let ref = point.ref, kinds.contains(ref.kind) else { return false }
            return exists(ref)
        }
    }
}
