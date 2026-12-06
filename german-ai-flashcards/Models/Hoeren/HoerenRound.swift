//
//  HoerenRound.swift
//  german-ai-flashcards
//
//  One finished round in the Hören room (docs/HOEREN.md): a Zahlen-Diktat set, a Diktat set, or
//  one story's Worum geht's? (predict, listen, summarise, compare). One model for all three, so
//  stats, the day detail and sync each have one place to read. Each round keeps its items, which
//  is what the stats screen and its confusion pairs are computed from; nothing else is stored.
//
//  Additive, with every field defaulted: the store recreates itself when a migration fails, so a
//  new model must never be the thing that makes one fail. Synced append-only by `HoerenRoundCodec`.
//  The value types (the kind, the playback, one item) are in HoerenItem.swift, and what a round
//  means (kind, level, summary line) in HoerenRoundFacts.swift, both shared with Android.
//

import Foundation
import SwiftData

@Model
final class HoerenRound {
    var date: Date = Date()
    /// A UUID string; the sync key.
    var roundKey: String = ""
    /// A `HoerenRoundKind` raw value.
    var kindRaw: String = ""
    /// Zahlen: a `HoerenNumberMode` raw value. Diktat and gist: empty.
    var modeRaw: String = ""
    /// A `HoerenPlayback` raw value.
    var playbackRaw: String = ""
    /// A `CEFRLevel` raw value.
    var levelRaw: String = ""
    /// Where the items came from: "vocab,perfekt,kasus", "course:<id>", "story:<id>", or the
    /// Zahlen kinds joined by commas.
    var sourceRaw: String = ""
    var askedCount: Int = 0
    /// Zahlen: numbers right. Diktat: sentences with every word right. Gist: points ticked ja,
    /// counting teilweise as half, times two (so it stays an integer).
    var correctCount: Int = 0
    /// Items right with no replay.
    var firstPassCount: Int = 0
    var replayCount: Int = 0
    var durationSeconds: Int = 0
    /// Encoded `[HoerenItem]`, in order.
    var itemsData: Data? = nil

    init(kind: HoerenRoundKind, date: Date = Date(), roundKey: String = UUID().uuidString) {
        self.kindRaw = kind.rawValue
        self.date = date
        self.roundKey = roundKey
    }

    var items: [HoerenItem] {
        get { itemsData.flatMap { try? JSONDecoder().decode([HoerenItem].self, from: $0) } ?? [] }
        set { itemsData = try? JSONEncoder().encode(newValue) }
    }
}

/// Its kind, level, playback and summary line: `HoerenRoundFacts`, shared with Android.
extension HoerenRound: HoerenRoundFacts {}
