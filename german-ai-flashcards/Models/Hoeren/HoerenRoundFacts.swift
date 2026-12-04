//
//  HoerenRoundFacts.swift
//  german-ai-flashcards
//
//  One finished Hören round as the shared code reads it: the raw values `HoerenRound` stores and
//  what they mean (its kind, level, playback, the line Zuletzt and Verlauf show). `HoerenRound`
//  (the SwiftData model) adopts it, and so does Android's `HoerenRoundRecord`, so the stats, the
//  Hör-Check and the round rows run on either. Foundation only (DieKarteiCore).
//

import Foundation

protocol HoerenRoundFacts {
    var date: Date { get }
    /// A `HoerenRoundKind` raw value.
    var kindRaw: String { get }
    /// Zahlen: a `HoerenNumberMode` raw value. Diktat and gist: empty.
    var modeRaw: String { get }
    /// A `HoerenPlayback` raw value.
    var playbackRaw: String { get }
    /// A `CEFRLevel` raw value.
    var levelRaw: String { get }
    /// Where the items came from; a Hör-Check's start with `HoerenCheck.tag` + ":".
    var sourceRaw: String { get }
    var askedCount: Int { get }
    var correctCount: Int { get }
    var firstPassCount: Int { get }
    var replayCount: Int { get }
    var durationSeconds: Int { get }
    /// The round's items, in order.
    var items: [HoerenItem] { get }
}

extension HoerenRoundFacts {
    var kind: HoerenRoundKind? { HoerenRoundKind(rawValue: kindRaw) }
    var level: CEFRLevel? { CEFRLevel(rawValue: levelRaw) }
    var playback: HoerenPlayback? { HoerenPlayback(rawValue: playbackRaw) }

    /// A round of the four-weekly Hör-Check.
    var isCheck: Bool { sourceRaw.hasPrefix(HoerenCheck.tag + ":") }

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
            // A deck round (Diktat ▸ Wörter) dictates words, not sentences.
            parts.append("\(askedCount) \(DiktatWordSource.isDeckRound(sourceRaw) ? "words" : "sentences")")
            if words > 0 { parts.append("\(Int((Double(right) / Double(words) * 100).rounded()))% of words") }
        default:
            parts.append("\(correctCount)/\(askedCount) right")
            if firstPassCount < correctCount { parts.append("\(firstPassCount) first pass") }
        }
        if replayCount > 0 { parts.append("\(replayCount) replay\(replayCount == 1 ? "" : "s")") }
        return parts.joined(separator: " · ")
    }

    /// The round's title in Zuletzt and Verlauf: the room's name and the level (a gist round: the
    /// story's title).
    var rowTitle: String {
        let label = kind?.germanLabel ?? "Hören"
        if kind == .gist, let story = items.first?.expected, !story.isEmpty { return "\(label) · \(story)" }
        return levelRaw.isEmpty ? label : "\(label) · \(levelRaw)"
    }
}
