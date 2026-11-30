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
//  The value types (the kind, the playback, one item) are in HoerenItem.swift, shared with Android.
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

    var kind: HoerenRoundKind? { HoerenRoundKind(rawValue: kindRaw) }
    var level: CEFRLevel? { CEFRLevel(rawValue: levelRaw) }
    var playback: HoerenPlayback? { HoerenPlayback(rawValue: playbackRaw) }

    var items: [HoerenItem] {
        get { itemsData.flatMap { try? JSONDecoder().decode([HoerenItem].self, from: $0) } ?? [] }
        set { itemsData = try? JSONEncoder().encode(newValue) }
    }

    /// One line for the day detail and Verlauf.
    var summaryLine: String {
        var parts: [String] = []
        switch kind {
        case .gist:
            let points = items.first?.keyPoints?.count ?? 0
            if points > 0 {
                parts.append("\(HoerenStats.halfString(correctCount)) of \(points) points (self-checked)")
            } else {
                parts.append("Summary written")
            }
        case .diktat:
            let words = items.compactMap(\.diktat).reduce(0) { $0 + $1.referenceCount }
            let right = items.compactMap(\.diktat).reduce(0) { $0 + $1.rightCount }
            parts.append("\(askedCount) sentences")
            if words > 0 { parts.append("\(Int((Double(right) / Double(words) * 100).rounded()))% of words") }
        default:
            parts.append("\(correctCount)/\(askedCount) right")
            if firstPassCount < correctCount { parts.append("\(firstPassCount) first pass") }
        }
        if replayCount > 0 { parts.append("\(replayCount) replay\(replayCount == 1 ? "" : "s")") }
        return parts.joined(separator: " · ")
    }
}
