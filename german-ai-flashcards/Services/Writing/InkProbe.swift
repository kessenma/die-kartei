//
//  InkProbe.swift
//  german-ai-flashcards
//
//  The 40-word ink probe (docs/WRITING_RECALL.md ▸ Phase 2, decision 2): before the app ever
//  reads a learner's handwriting to grade it, measure how often each on-device reader gets a card
//  word exactly right. Kyle writes the words one at a time on the shared Pencil pad; Vision
//  (`WorksheetInkReader.recognize`, de-DE, language correction off) and, on iOS 27 when it lists
//  German, `PKStrokeRecognizer` each read it. This file is the pure part: the words, what counts as
//  a hit, the summary and the text report. The screen is `InkProbeView` (Settings ▸ Developer,
//  iPad only).
//
//  Exact means the reading equals the word after `WrittenAnswerCheck.normalize` (NFC, quotes,
//  spaces, a final full stop): case, umlauts and ß must match, because that is what Phase 4's
//  "Prüfen" would have to grade. "Ignoring case" is reported beside it, as a hint of what a
//  capital-only rule would change.
//

import Foundation

nonisolated struct InkProbeResult: Codable, Hashable, Identifiable, Sendable {
    var id: Int
    var word: String
    /// Vision's best reading; nil when it read nothing.
    var vision: String?
    var visionConfidence: Float?
    /// `PKStrokeRecognizer`'s reading; nil when it read nothing or wasn't run.
    var pencilKit: String?
    /// Whether `PKStrokeRecognizer` ran for this word (iOS 27 with German listed).
    var pencilKitRan: Bool = false
    var strokes: Int = 0
}

nonisolated enum InkProbe {

    /// Card words chosen to cover what handwriting reading gets wrong: umlauts (also as capitals at
    /// the start), ß, capitalised nouns with their article, long compounds, short words, and phrases.
    static let words: [String] = [
        "das Mädchen", "die Straße", "der Schlüssel", "die Größe", "grüßen",
        "müde", "schön", "der Fußball", "die Brücke", "fahren",
        "der Bahnhof", "die Berechtigung", "die Schnittstelle", "der Zugriff", "die Bereitstellung",
        "Österreich", "Übung", "Ärger", "heißen", "weiß",
        "das Frühstück", "die Tür", "zuverlässig", "der Käse", "die Wohnung",
        "abfahren", "verstehen", "gemütlich", "die Gebühr", "außerdem",
        "eine Störung beheben", "Bescheid sagen", "der Meinung sein", "sich freuen auf", "zur Verfügung stellen",
        "die Anwendung", "das Gemüse", "ungefähr", "die Prüfung", "Grüß Gott",
    ]

    static func isExact(_ reading: String?, _ word: String) -> Bool {
        guard let reading else { return false }
        return WrittenAnswerCheck.normalize(reading) == WrittenAnswerCheck.normalize(word)
    }

    static func isLoose(_ reading: String?, _ word: String) -> Bool {
        guard let reading else { return false }
        return WrittenAnswerCheck.normalize(reading).lowercased() == WrittenAnswerCheck.normalize(word).lowercased()
    }

    struct Summary: Equatable {
        var asked = 0
        var visionExact = 0, visionLoose = 0
        /// Words `PKStrokeRecognizer` ran on (0 when it never did).
        var pencilKitAsked = 0
        var pencilKitExact = 0, pencilKitLoose = 0
    }

    static func summary(_ results: [InkProbeResult]) -> Summary {
        var s = Summary()
        for r in results {
            s.asked += 1
            if isExact(r.vision, r.word) { s.visionExact += 1 }
            if isLoose(r.vision, r.word) { s.visionLoose += 1 }
            if r.pencilKitRan {
                s.pencilKitAsked += 1
                if isExact(r.pencilKit, r.word) { s.pencilKitExact += 1 }
                if isLoose(r.pencilKit, r.word) { s.pencilKitLoose += 1 }
            }
        }
        return s
    }

    /// "31/40 (78%)".
    static func rate(_ hits: Int, of asked: Int) -> String {
        guard asked > 0 else { return "–" }
        return "\(hits)/\(asked) (\(Int((Double(hits) / Double(asked) * 100).rounded()))%)"
    }

    /// The whole run as plain text, to copy or share: the rates, the recognizer's languages, then
    /// one tab-separated line per word (word, Vision, ✓/✗, PencilKit, ✓/✗).
    static func report(_ results: [InkProbeResult], pencilKitLanguages: [String]?, device: String,
                       osVersion: String, date: Date) -> String {
        let s = summary(results)
        var lines: [String] = []
        lines.append("Die Kartei · Ink probe · \(date.formatted(.iso8601.year().month().day()))")
        lines.append("Device: \(device), \(osVersion)")
        lines.append("Vision (de-DE): exact \(rate(s.visionExact, of: s.asked)), ignoring case \(rate(s.visionLoose, of: s.asked))")
        if let pencilKitLanguages {
            lines.append("PKStrokeRecognizer languages: \(pencilKitLanguages.isEmpty ? "none" : pencilKitLanguages.joined(separator: ", "))")
            lines.append(s.pencilKitAsked == 0
                         ? "PKStrokeRecognizer: not run (German not listed)"
                         : "PKStrokeRecognizer: exact \(rate(s.pencilKitExact, of: s.pencilKitAsked)), ignoring case \(rate(s.pencilKitLoose, of: s.pencilKitAsked))")
        } else {
            lines.append("PKStrokeRecognizer: needs iOS 27")
        }
        lines.append("")
        lines.append(["#", "word", "Vision", "", "PencilKit", ""].joined(separator: "\t"))
        for r in results {
            lines.append([
                "\(r.id + 1)", r.word,
                r.vision ?? "–", isExact(r.vision, r.word) ? "✓" : "✗",
                r.pencilKitRan ? (r.pencilKit ?? "–") : "n/a",
                r.pencilKitRan ? (isExact(r.pencilKit, r.word) ? "✓" : "✗") : "",
            ].joined(separator: "\t"))
        }
        return lines.joined(separator: "\n")
    }
}
