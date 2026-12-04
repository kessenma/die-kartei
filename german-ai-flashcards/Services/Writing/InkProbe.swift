//
//  InkProbe.swift
//  german-ai-flashcards
//
//  The 40-word ink probe (docs/WRITING_RECALL.md ▸ Phase 2, decision 2): before the app ever
//  reads a learner's handwriting to grade it, measure how often each on-device reader gets a card
//  word exactly right. Kyle writes the words one at a time on the shared Pencil pad, and each word
//  is read four ways:
//
//  - Vision, language correction off (`WorksheetInkReader.recognize`, de-DE: the sheet check's path)
//  - Vision, language correction on (the same request otherwise)
//  - `PKStrokeRecognizer`'s text (iOS 27; always tried there, whatever `supportedLanguages` lists)
//  - `PKStrokeRecognizer.search` for the card's word (whole words, exact case): "is the word written
//    here?", the question a check would really ask. Near-miss decoys (`decoys(for:)`: an umlaut
//    dropped, ß as ss, the wrong article, a flipped capital) are searched too; a decoy found is a
//    false accept.
//
//  This file is the pure part: the words, the decoys, what counts as a hit, the summary and the
//  text report. The screen is `InkProbeView` (Settings ▸ Developer, iPad only). Each run is kept
//  on its own (`InkProbeRun`), so a new run never mixes with an earlier one's numbers.
//
//  Exact means the reading equals the word after `WrittenAnswerCheck.normalize` (NFC, quotes,
//  spaces, a final full stop): case, umlauts and ß must match, because that is what Phase 4's
//  "Prüfen" would have to grade. "Ignoring case" is reported beside it.
//

import Foundation

/// What `PKStrokeRecognizer.recognizedText()` gave for one word.
nonisolated enum InkProbePencilKitText: Codable, Hashable, Sendable {
    /// Not run: before iOS 27 (or the run predates this column).
    case notRun
    /// It ran and returned nil.
    case nothing
    case text(String)
    /// It didn't answer (a timeout).
    case failed(String)

    var reading: String? {
        if case .text(let text) = self { return text }
        return nil
    }

    var ran: Bool { self != .notRun }

    /// The report's cell: the text, or `nil` / `needs iOS 27` / `error: …`.
    var cell: String {
        switch self {
        case .notRun: return "needs iOS 27"
        case .nothing: return "nil"
        case .text(let text): return text.isEmpty ? "\"\"" : text
        case .failed(let why): return "error: \(why)"
        }
    }
}

/// A near-miss of a card word: what a reader must NOT accept as the word.
nonisolated struct InkProbeDecoy: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        /// ä ö ü Ä Ö Ü without their dots (schön → schon).
        case umlaut
        /// ß written as ss (weiß → weiss).
        case eszett
        /// A noun with the wrong article (die Tür → der Tür).
        case article
        /// The first letter's case flipped, for words with none of the above (fahren → Fahren).
        case capital
    }

    var kind: Kind
    var text: String
}

nonisolated struct InkProbeDecoyHit: Codable, Hashable, Sendable {
    var decoy: InkProbeDecoy
    /// The search found the decoy in the ink: a false accept.
    var found: Bool
}

/// Milliseconds each reader took for one word; nil when it didn't run.
nonisolated struct InkProbeTimings: Codable, Hashable, Sendable {
    var visionOff: Double?
    var visionOn: Double?
    /// New recognizer + `updateDrawing` + `recognizedText()`.
    var pencilKitText: Double?
    /// All `search` calls for the word: the word itself and its decoys.
    var pencilKitSearch: Double?
}

nonisolated struct InkProbeResult: Codable, Hashable, Identifiable, Sendable {
    var id: Int
    var word: String
    /// Vision's best reading with language correction off; nil when it read nothing.
    var visionOff: String? = nil
    var visionOffConfidence: Float? = nil
    /// The same with language correction on.
    var visionOn: String? = nil
    var visionOnConfidence: Float? = nil
    var pencilKit: InkProbePencilKitText = .notRun
    /// `search(word, fullWordsOnly: true, caseMatchingOnly: true)` found the word; nil when not run.
    var found: Bool? = nil
    var decoys: [InkProbeDecoyHit] = []
    /// Whether `indexableContent` ran; it is nil when it ran and the system cancelled it.
    var indexableRan: Bool = false
    var indexable: String? = nil
    var timings = InkProbeTimings()
    var strokes: Int = 0
}

/// The debug header: the facts that explain a run's numbers.
nonisolated struct InkProbeEnvironment: Codable, Hashable, Sendable {
    /// "1.7 (11)".
    var app: String
    /// "iPad iPad14,8".
    var device: String
    /// "iPadOS 27.2".
    var os: String
    /// `#available(iOS 27, *)`.
    var ios27: Bool
    /// `PKStrokeRecognizer.supportedLanguages` (maximal identifiers, sorted); nil before iOS 27.
    var pencilKitSupported: [String]?
    var pencilKitVersion: Int?
    /// The languages handed to `PKStrokeRecognizer(preferredLanguages:)`.
    var pencilKitPreferred: [String]
    /// `PKStrokeRecognizer.languages`: what it said it uses. Nil until a word was read.
    var pencilKitInUse: [String]?
    /// `Locale.preferredLanguages`.
    var deviceLanguages: [String]
}

/// One run through the 40 words. Runs never share numbers.
nonisolated struct InkProbeRun: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var started: Date
    /// The device and recognizer facts, refreshed with each word read.
    var environment: InkProbeEnvironment?
    var results: [InkProbeResult] = []
    /// Set on a run carried over from the first probe screen (Vision only, no header).
    var note: String? = nil
}

nonisolated enum InkProbe {

    /// Card words chosen to cover what handwriting reading gets wrong: umlauts (also as capitals at
    /// the start), ß, capitalised nouns with their article, long compounds, short words, and phrases.
    /// Fixed, so runs compare.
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

    // MARK: - Decoys

    private static let umlautFold: [Character: Character] = [
        "ä": "a", "ö": "o", "ü": "u", "Ä": "A", "Ö": "O", "Ü": "U",
    ]

    /// The wrong article for a noun: die ↔ der, das → der.
    private static let wrongArticle: [String: String] = ["die": "der", "der": "die", "das": "der"]

    /// Near-misses of a card word, one per kind that applies, each changing one thing: umlauts
    /// dropped, ß as ss, and for a noun with its article the wrong article. A word with none of
    /// those gets its first letter's case flipped instead, so every word has a decoy.
    static func decoys(for word: String) -> [InkProbeDecoy] {
        let word = WrittenAnswerCheck.normalize(word)
        var out: [InkProbeDecoy] = []
        let stripped = String(word.map { umlautFold[$0] ?? $0 })
        if stripped != word { out.append(InkProbeDecoy(kind: .umlaut, text: stripped)) }
        if word.contains("ß") {
            out.append(InkProbeDecoy(kind: .eszett, text: word.replacingOccurrences(of: "ß", with: "ss")))
        }
        let split = CardKind.split(word)
        if !split.isPhrase, let article = split.article, let other = wrongArticle[article] {
            let original = String(word.prefix(article.count))
            let swapped = original.first?.isUppercase == true ? other.capitalized : other
            out.append(InkProbeDecoy(kind: .article, text: swapped + word.dropFirst(article.count)))
        }
        if out.isEmpty, let first = word.first {
            let flipped = first.isUppercase ? first.lowercased() : first.uppercased()
            out.append(InkProbeDecoy(kind: .capital, text: flipped + word.dropFirst()))
        }
        return out
    }

    // MARK: - Summary

    /// Hits out of asked.
    struct Tally: Equatable {
        var asked = 0
        var hits = 0

        mutating func add(_ hit: Bool) {
            asked += 1
            if hit { hits += 1 }
        }
    }

    struct Summary: Equatable {
        var words = 0
        var visionOff = Tally(), visionOffLoose = Tally()
        var visionOn = Tally(), visionOnLoose = Tally()
        /// Over the words PencilKit ran on (nil and errors count as misses).
        var pencilKit = Tally(), pencilKitLoose = Tally()
        var pencilKitNil = 0, pencilKitFailed = 0
        /// The word found by search.
        var found = Tally()
        /// Decoys found by search: false accepts.
        var decoys = Tally()
        var decoysByKind: [InkProbeDecoy.Kind: Tally] = [:]
        /// `indexableContent` holds the word (exact case), over the words it answered for.
        var indexable = Tally()
        var indexableNil = 0
    }

    static func summary(_ results: [InkProbeResult]) -> Summary {
        var s = Summary()
        for r in results {
            s.words += 1
            s.visionOff.add(isExact(r.visionOff, r.word))
            s.visionOffLoose.add(isLoose(r.visionOff, r.word))
            if r.timings.visionOn != nil || r.visionOn != nil {
                s.visionOn.add(isExact(r.visionOn, r.word))
                s.visionOnLoose.add(isLoose(r.visionOn, r.word))
            }
            if r.pencilKit.ran {
                s.pencilKit.add(isExact(r.pencilKit.reading, r.word))
                s.pencilKitLoose.add(isLoose(r.pencilKit.reading, r.word))
                if r.pencilKit == .nothing { s.pencilKitNil += 1 }
                if case .failed = r.pencilKit { s.pencilKitFailed += 1 }
            }
            if let found = r.found { s.found.add(found) }
            for hit in r.decoys {
                s.decoys.add(hit.found)
                s.decoysByKind[hit.decoy.kind, default: Tally()].add(hit.found)
            }
            if r.indexableRan {
                if let content = r.indexable {
                    s.indexable.add(indexableHolds(content, r.word))
                } else {
                    s.indexableNil += 1
                }
            }
        }
        return s
    }

    /// `indexableContent` may hold several candidate readings run together: the word counts as
    /// there when any of it contains the word, case and umlauts as written.
    static func indexableHolds(_ content: String, _ word: String) -> Bool {
        WrittenAnswerCheck.normalize(content).contains(WrittenAnswerCheck.normalize(word))
    }

    /// "31/40 (78%)".
    static func rate(_ hits: Int, of asked: Int) -> String {
        guard asked > 0 else { return "–" }
        return "\(hits)/\(asked) (\(Int((Double(hits) / Double(asked) * 100).rounded()))%)"
    }

    static func rate(_ tally: Tally) -> String { rate(tally.hits, of: tally.asked) }

    /// Average milliseconds per word for each reader, over the words it ran on.
    static func averageMilliseconds(_ results: [InkProbeResult]) -> (visionOff: Double?, visionOn: Double?, pencilKitText: Double?, pencilKitSearch: Double?) {
        func average(_ values: [Double?]) -> Double? {
            let ran = values.compactMap { $0 }
            return ran.isEmpty ? nil : ran.reduce(0, +) / Double(ran.count)
        }
        return (average(results.map { $0.timings.visionOff }), average(results.map { $0.timings.visionOn }),
                average(results.map { $0.timings.pencilKitText }), average(results.map { $0.timings.pencilKitSearch }))
    }

    static func milliseconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
    }

    // MARK: - Report

    /// The debug header's facts, one per line.
    static func environmentLines(_ env: InkProbeEnvironment?) -> [String] {
        guard let env else { return ["Device: not recorded (run from the first probe screen)"] }
        var lines: [String] = []
        lines.append("App: \(env.app)")
        lines.append("Device: \(env.device) · \(env.os) · #available(iOS 27): \(env.ios27 ? "yes" : "no")")
        if let supported = env.pencilKitSupported {
            lines.append("PKStrokeRecognizer.supportedLanguages (\(supported.count)): \(supported.isEmpty ? "empty" : supported.joined(separator: ", "))")
        } else {
            lines.append("PKStrokeRecognizer.supportedLanguages: n/a (needs iOS 27)")
        }
        lines.append("PKStrokeRecognizer.recognitionVersion: \(env.pencilKitVersion.map(String.init) ?? "n/a")")
        lines.append("PencilKit preferredLanguages: \(env.pencilKitPreferred.isEmpty ? "–" : env.pencilKitPreferred.joined(separator: ", "))"
                     + " · languages in use: \(env.pencilKitInUse.map { $0.isEmpty ? "empty" : $0.joined(separator: ", ") } ?? "–")")
        lines.append("Locale.preferredLanguages: \(env.deviceLanguages.isEmpty ? "empty" : env.deviceLanguages.joined(separator: ", "))")
        return lines
    }

    static func timingLine(_ results: [InkProbeResult]) -> String {
        let ms = averageMilliseconds(results)
        func f(_ value: Double?) -> String { value.map { "\(Int($0.rounded())) ms" } ?? "–" }
        return "Avg per word: Vision off \(f(ms.visionOff)) · Vision on \(f(ms.visionOn)) · PK text \(f(ms.pencilKitText)) · PK search \(f(ms.pencilKitSearch))"
    }

    /// The rates, one reader per line.
    static func rateLines(_ results: [InkProbeResult]) -> [String] {
        let s = summary(results)
        var lines: [String] = []
        lines.append("Vision, correction off: exact \(rate(s.visionOff)), ignoring case \(rate(s.visionOffLoose))")
        lines.append(s.visionOn.asked == 0
                     ? "Vision, correction on: not run"
                     : "Vision, correction on: exact \(rate(s.visionOn)), ignoring case \(rate(s.visionOnLoose))")
        if s.pencilKit.asked == 0 {
            lines.append("PencilKit text: not run")
        } else {
            lines.append("PencilKit text: exact \(rate(s.pencilKit)), ignoring case \(rate(s.pencilKitLoose))"
                         + " · nil \(s.pencilKitNil) · errors \(s.pencilKitFailed)")
            lines.append("PencilKit search, word found: \(rate(s.found))")
            let kinds = InkProbeDecoy.Kind.allCases.compactMap { kind in
                s.decoysByKind[kind].map { "\(kind.rawValue) \($0.hits)/\($0.asked)" }
            }
            lines.append("PencilKit search, decoy found (false accept): \(rate(s.decoys))"
                         + (kinds.isEmpty ? "" : " · " + kinds.joined(separator: ", ")))
            lines.append("PencilKit indexableContent holds the word: \(rate(s.indexable)) · nil \(s.indexableNil)")
        }
        return lines
    }

    static let columns = ["#", "word", "vision_off", "off_ok", "vision_on", "on_ok", "pk_text", "pk_ok",
                          "pk_found", "decoys_found", "decoys", "index_has", "index_text", "strokes",
                          "ms_off", "ms_on", "ms_pk", "ms_search"]

    /// One pipe-separated line per word, the same columns as `columns`.
    static func line(_ r: InkProbeResult) -> String {
        func ok(_ hit: Bool) -> String { hit ? "✓" : "✗" }
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: "|", with: "/").replacingOccurrences(of: "\n", with: " / ")
        }
        func ms(_ value: Double?) -> String { value.map { String(Int($0.rounded())) } ?? "-" }
        let decoysFound = r.decoys.isEmpty ? "-" : "\(r.decoys.filter { $0.found }.count)/\(r.decoys.count)"
        let decoys = r.decoys.isEmpty ? "-" : r.decoys.map { "\($0.decoy.kind.rawValue):\($0.decoy.text)=\($0.found ? "FOUND" : "no")" }.joined(separator: "; ")
        let indexHas: String
        if !r.indexableRan { indexHas = "-" }
        else if let content = r.indexable { indexHas = indexableHolds(content, r.word) ? "yes" : "no" }
        else { indexHas = "nil" }
        let visionOnRan = r.timings.visionOn != nil || r.visionOn != nil
        return [
            "\(r.id + 1)", r.word,
            clean(r.visionOff ?? "(none)"), ok(isExact(r.visionOff, r.word)),
            visionOnRan ? clean(r.visionOn ?? "(none)") : "-", visionOnRan ? ok(isExact(r.visionOn, r.word)) : "-",
            clean(r.pencilKit.cell), r.pencilKit.ran ? ok(isExact(r.pencilKit.reading, r.word)) : "-",
            r.found.map { $0 ? "yes" : "no" } ?? "-", decoysFound, clean(decoys),
            indexHas, clean(r.indexable ?? "-"), "\(r.strokes)",
            ms(r.timings.visionOff), ms(r.timings.visionOn), ms(r.timings.pencilKitText), ms(r.timings.pencilKitSearch),
        ].joined(separator: "|")
    }

    /// The whole run as plain text, to copy or share: the debug header, the rates, then a header
    /// row and one pipe-separated line per word.
    static func report(_ run: InkProbeRun) -> String {
        var lines: [String] = []
        lines.append("Die Kartei · Ink probe · run started \(run.started.formatted(.iso8601))")
        if let note = run.note { lines.append(note) }
        lines.append(contentsOf: environmentLines(run.environment))
        lines.append(timingLine(run.results))
        lines.append("Words: \(run.results.count)/\(words.count)")
        lines.append(contentsOf: rateLines(run.results))
        lines.append("")
        lines.append(columns.joined(separator: "|"))
        lines.append(contentsOf: run.results.map(line))
        return lines.joined(separator: "\n")
    }
}

/// The first probe screen's stored result (`inkProbe.results`, TestFlight 1.7 (10)), read once so
/// that run is kept as an earlier run and the new one starts empty.
nonisolated struct InkProbeLegacyResult: Codable, Sendable {
    var id: Int
    var word: String
    var vision: String?
    var visionConfidence: Float?
    var pencilKit: String?
    var pencilKitRan: Bool = false
    var strokes: Int = 0

    var result: InkProbeResult {
        InkProbeResult(id: id, word: word, visionOff: vision, visionOffConfidence: visionConfidence,
                       pencilKit: pencilKitRan ? (pencilKit.map { .text($0) } ?? .nothing) : .notRun,
                       strokes: strokes)
    }
}
