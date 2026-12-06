//
//  ScorerProbe.swift
//  german-ai-flashcards
//
//  The scorer probe in Swift: every bundled keyed gap (the reflexive gaps, the placement check and
//  its cloze texts, the preposition exercises), each option filled in and scored through the
//  tutor, the best compared with the key. The same items and the same rules as
//  docs/on-device-ai/probes/scorer_probe.py in its "en" mode, so the app's scorer can be checked
//  against the Python numbers (E2B: 323 of 331). Run on the Mac with `-scorer.debugProbe <out.json>`
//  (ScorerProbeRunner.swift). Pure; shared with Android (DieKarteiCore).
//

import Foundation

nonisolated struct ScorerProbeItem: Equatable, Sendable {
    var id: String
    /// "reflexiv/case", "placement/A1", "placement/cloze", "uebung/praep-wechsel".
    var set: String
    /// The sentence around the gap.
    var before: String
    var after: String
    var options: [String]
    var answer: String
    /// The English line; empty for the cloze texts (they have none).
    var english: String

    /// The sentence with `option` in the gap; capitalised when the gap opens it (as the probe did).
    func filled(_ option: String) -> String {
        let text = before + option + after
        guard before.isEmpty, let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    /// The sentence with the pick in brackets, as the Python rows show it.
    func marked(_ option: String) -> String { before + "[" + option + "]" + after }
}

/// One scored item, with the Python probe's field names (`e2b-en.json`).
nonisolated struct ScorerProbeRow: Codable, Equatable, Sendable {
    var id: String
    var set: String
    var answer: String
    var pick: String
    var right: Bool
    /// Best minus second.
    var margin: Double
    /// The key minus the best other option.
    var key_margin: Double
    var sentence: String
    var scores: [String: Double]
    var ms: Double
}

nonisolated enum ScorerProbe {

    // MARK: Items

    /// Every bundled keyed gap with exactly one blank and its key among the options, in the
    /// probe's order. `nil` data is skipped (a test can pass one file).
    static func items(gapChoice: Data?, placement: Data?, exercises: Data?) -> [ScorerProbeItem] {
        var out: [ScorerProbeItem] = []
        func object(_ data: Data?) -> [String: Any]? {
            data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        }
        func add(id: String, set: String, template: String, marker: String, options: [String], answer: String, english: String) {
            let parts = template.components(separatedBy: marker)
            guard parts.count == 2, options.contains(answer) else { return }
            out.append(ScorerProbeItem(id: id, set: set, before: parts[0], after: parts[1],
                                       options: options, answer: answer, english: english))
        }

        for item in object(gapChoice)?["items"] as? [[String: Any]] ?? [] {
            guard let gap = (item["gaps"] as? [[String: Any]])?.first else { continue }
            add(id: item["id"] as? String ?? "", set: "reflexiv/" + (item["focus"] as? String ?? ""),
                template: item["sentence"] as? String ?? "", marker: "{1}",
                options: gap["options"] as? [String] ?? [], answer: gap["answer"] as? String ?? "",
                english: item["english"] as? String ?? "")
        }

        let placementJSON = object(placement)
        for item in placementJSON?["items"] as? [[String: Any]] ?? [] {
            add(id: item["id"] as? String ?? "", set: "placement/" + (item["level"] as? String ?? ""),
                template: item["sentence"] as? String ?? "", marker: "______",
                options: item["options"] as? [String] ?? [], answer: item["correct"] as? String ?? "",
                english: item["english"] as? String ?? "")
        }
        for cloze in placementJSON?["cloze"] as? [[String: Any]] ?? [] {
            let gaps = cloze["gaps"] as? [[String: Any]] ?? []
            let text = cloze["text"] as? String ?? ""
            for (i, gap) in gaps.enumerated() {
                // The other gaps filled with their keys, this one left open.
                var template = text
                for (j, other) in gaps.enumerated() {
                    template = template.replacingOccurrences(of: "{\(j)}", with: j == i ? "\u{1}GAP\u{1}" : (other["correct"] as? String ?? ""))
                }
                add(id: "\(cloze["id"] as? String ?? "")#\(i)", set: "placement/cloze", template: template,
                    marker: "\u{1}GAP\u{1}", options: gap["options"] as? [String] ?? [],
                    answer: gap["correct"] as? String ?? "", english: "")
            }
        }

        for category in object(exercises)?["categories"] as? [[String: Any]] ?? [] {
            let shared = category["options"] as? [String] ?? []
            for exercise in category["exercises"] as? [[String: Any]] ?? [] {
                let own = exercise["options"] as? [String] ?? []
                add(id: exercise["id"] as? String ?? "", set: "uebung/" + (category["id"] as? String ?? ""),
                    template: exercise["sentence"] as? String ?? "", marker: "______",
                    options: own.isEmpty ? shared : own, answer: exercise["correctAnswer"] as? String ?? "",
                    english: exercise["english"] as? String ?? "")
            }
        }
        return out
    }

    // MARK: Scoring

    /// Scores one item: every option through the tutor with the item's English (or the neutral
    /// request), the best compared with the key. Ties go the way Python's sort sends them.
    @MainActor
    static func run(_ item: ScorerProbeItem, scorer: any TutorScoring, model: MLXModel) async throws -> ScorerProbeRow {
        let start = Date()
        let user = TutorScorer.request(english: item.english)
        let scores = try await scorer.scoreCandidates(user: user, candidates: item.options.map(item.filled), model: model)
        let ms = Date().timeIntervalSince(start) * 1000
        let ranked = zip(scores, item.options).sorted { a, b in a.0 != b.0 ? a.0 > b.0 : a.1 > b.1 }
        let best = ranked[0], second = ranked.count > 1 ? ranked[1].0 : ranked[0].0
        let keyScore = ranked.first { $0.1 == item.answer }?.0 ?? -.infinity
        let other = ranked.filter { $0.1 != item.answer }.map(\.0).max() ?? keyScore
        return ScorerProbeRow(
            id: item.id, set: item.set, answer: item.answer, pick: best.1, right: best.1 == item.answer,
            margin: round3(best.0 - second), key_margin: round3(keyScore - other),
            sentence: item.marked(best.1),
            scores: Dictionary(ranked.map { ($0.1, (($0.0) * 100).rounded() / 100) }, uniquingKeysWith: { a, _ in a }),
            ms: (ms * 10).rounded() / 10)
    }

    /// The summary lines the Python probe prints: overall, per set, the lead gate.
    static func summary(_ rows: [ScorerProbeRow], label: String) -> String {
        let n = rows.count
        guard n > 0 else { return "== \(label): no items" }
        let right = rows.filter(\.right).count
        let ms = rows.map(\.ms).reduce(0, +) / Double(n)
        var lines = ["== \(label) · \(n) gaps · \(String(format: "%.0f", ms)) ms per gap",
                     "overall: \(right)/\(n) = \(percent(right, n))"]
        let sets = Dictionary(grouping: rows, by: \.set)
        for key in sets.keys.sorted() {
            let v = sets[key]!
            lines.append("  \(key.padding(toLength: 28, withPad: " ", startingAt: 0)) \(v.filter(\.right).count)/\(v.count)")
        }
        lines.append("gate (answer only when the best option leads by ≥ τ nats):")
        for tau in [0.0, 0.5, 1, 2, 3, 4] {
            let kept = rows.filter { $0.margin >= tau }
            guard !kept.isEmpty else { continue }
            let wrong = kept.filter { !$0.right }.count
            lines.append("  τ=\(tau): answers \(kept.count)/\(n), wrong \(wrong)")
        }
        let misses = rows.filter { !$0.right }
        if !misses.isEmpty {
            lines.append("misses:")
            for r in misses { lines.append("  \(r.id): key \(r.answer), picked \(r.pick) by \(r.margin) · \(r.sentence)") }
        }
        return lines.joined(separator: "\n")
    }

    private static func round3(_ x: Double) -> Double { (x * 1000).rounded() / 1000 }

    private static func percent(_ a: Int, _ b: Int) -> String {
        String(format: "%.1f%%", Double(a) / Double(b) * 100)
    }
}
