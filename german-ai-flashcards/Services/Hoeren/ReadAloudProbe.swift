//
//  ReadAloudProbe.swift
//  german-ai-flashcards
//
//  The measurement behind Verstanden? (docs/ON_DEVICE_AI.md ▸ 3, Settings ▸ Developer ▸
//  Vorlese-Probe): 30 Diktat bank sentences read normally and 10 read with a planted slip (a wrong
//  ending, article or verb form). For each one the recognizer's text is kept, and two numbers come
//  out:
//
//  - how often a correctly read word is missed ("nicht verstanden" though it was said right), on
//    the 30 normal sentences;
//  - how often a planted slip is repaired: heard as the correct form, so the learner's mistake
//    would never show.
//
//  The slipped sentences are bank sentences with one word changed by hand (authored here, so the
//  slip is exactly one word and the correct form is known). Foundation only (DieKarteiCore).
//

import Foundation

/// The kind of mistake planted in a probe sentence.
nonisolated enum ReadAloudSlipKind: String, Codable, Hashable, Sendable, CaseIterable {
    case ending, article, verb

    var label: String {
        switch self {
        case .ending: "falsche Endung · wrong ending"
        case .article: "falscher Artikel · wrong article"
        case .verb: "falsche Verbform · wrong verb form"
        }
    }
}

/// A planted slip: the word at `wordIndex` (among `DiktatScorer.words`) is read as `read`
/// instead of `correct`.
nonisolated struct ReadAloudSlip: Codable, Hashable, Sendable {
    var wordIndex: Int
    var read: String
    var correct: String
    var kind: ReadAloudSlipKind
}

nonisolated struct ReadAloudProbeItem: Codable, Hashable, Sendable, Identifiable {
    var id: Int
    /// The bank sentence as it should be.
    var sentence: String
    /// Nil: read it as written. Else read it with this slip.
    var slip: ReadAloudSlip? = nil

    /// What the learner reads aloud: the sentence, with the slip if there is one.
    var toRead: String {
        guard let slip else { return sentence }
        var words = sentence.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard words.indices.contains(slip.wordIndex) else { return sentence }
        let w = DiktatScorer.words(words[slip.wordIndex]).first
        words[slip.wordIndex] = (w?.leading ?? "") + slip.read + (w?.trailing ?? "")
        return words.joined(separator: " ")
    }
}

/// What the recognizer did with a planted slip.
nonisolated enum ReadAloudSlipOutcome: String, Codable, Hashable, Sendable {
    /// Heard as read: the slip would show.
    case caught
    /// Heard as the correct form: the recognizer fixed the learner's mistake.
    case repaired
    /// Heard as something else, or not at all.
    case other
}

/// One sentence of a run: what the recognizer wrote.
nonisolated struct ReadAloudProbeResult: Codable, Hashable, Sendable, Identifiable {
    var id: Int
    var heard: String
    var seconds: Double = 0
}

nonisolated struct ReadAloudProbeRun: Codable, Hashable, Sendable, Identifiable {
    var id = UUID()
    var started: Date
    /// Device, OS, recognizer locale and whether it ran on the device.
    var environment: [String] = []
    var results: [ReadAloudProbeResult] = []
}

/// The numbers a run comes to.
nonisolated struct ReadAloudProbeSummary: Equatable, Sendable {
    /// Normal sentences read, their words, and the words missed.
    var normalSentences = 0
    var normalWords = 0
    var normalMissed = 0
    /// Planted slips read and what became of them.
    var slips = 0
    var caught = 0
    var repaired = 0
    var other = 0
    /// Per slip kind: (repaired, read).
    var repairedByKind: [ReadAloudSlipKind: (repaired: Int, read: Int)] = [:]

    static func == (a: Self, b: Self) -> Bool {
        a.normalSentences == b.normalSentences && a.normalWords == b.normalWords && a.normalMissed == b.normalMissed
            && a.slips == b.slips && a.caught == b.caught && a.repaired == b.repaired && a.other == b.other
            && a.repairedByKind.mapValues { [$0.repaired, $0.read] } == b.repairedByKind.mapValues { [$0.repaired, $0.read] }
    }

    var missRate: Double? { normalWords == 0 ? nil : Double(normalMissed) / Double(normalWords) }
    var repairRate: Double? { slips == 0 ? nil : Double(repaired) / Double(slips) }
}

nonisolated enum ReadAloudProbe {

    /// Diktat bank sentences (Goethe A1/A2 examples) read as written.
    static let normal: [String] = [
        "Wollen wir heute Abend mal fernsehen?",
        "Wir haben leider keinen Garten.",
        "Das Auto steht vor der Tür.",
        "Nehmen wir meine Schwester ins Kino mit?",
        "Darf ich Sie kurz stören?",
        "Ich mache nächste Woche eine Geschäftsreise.",
        "Ich bin oft im Büro, aber nur für wenige Stunden.",
        "Kannst du mir ein bisschen Geld leihen?",
        "Möchtest du ein Ei zum Frühstück?",
        "In meiner Freizeit spiele ich oft Fußball.",
        "Zu dieser Hochzeit kommen mehr als fünfzig Gäste.",
        "Was macht man mit diesem Ding?",
        "Haben Sie nicht das Schild gesehen?",
        "Ich suche ein günstiges Sofa.",
        "Das Wetter am Wochenende wird gut.",
        "Nächsten Monat ziehen wir um.",
        "Ich trinke morgens immer Tee.",
        "Wie viele Kinder haben Sie?",
        "Hast du schon eine Fahrkarte?",
        "Diese Prüfung mache ich nicht noch einmal.",
        "Wir müssen noch durch den Zoll.",
        "Er besucht uns vielleicht am Wochenende.",
        "Das Flugzeug startet in einer halben Stunde.",
        "Das erste Mal war ich vor fünf Jahren in England.",
        "Ich habe leider nur wenig verstanden.",
        "Meine Familie lebt in einem Dorf.",
        "Wie gefällt es Ihnen in Berlin?",
        "Sie müssen dieses Formular ausfüllen.",
        "Wie lange fährt der Zug von Hamburg nach Berlin?",
        "Der neue Herd kommt in die Küche.",
    ]

    /// Bank sentences with one word changed: four endings, three articles, three verb forms.
    static let slipped: [(sentence: String, slip: ReadAloudSlip)] = [
        ("Die Wohnung hat auch einen kleinen Balkon.", ReadAloudSlip(wordIndex: 5, read: "kleine", correct: "kleinen", kind: .ending)),
        ("Der Hund ist noch jung.", ReadAloudSlip(wordIndex: 0, read: "Die", correct: "Der", kind: .article)),
        ("Meine Schwester kommt am Dienstag.", ReadAloudSlip(wordIndex: 2, read: "kommen", correct: "kommt", kind: .verb)),
        ("Er arbeitet jetzt bei einer anderen Firma.", ReadAloudSlip(wordIndex: 5, read: "andere", correct: "anderen", kind: .ending)),
        ("Hier ist die Pizza besonders gut.", ReadAloudSlip(wordIndex: 2, read: "der", correct: "die", kind: .article)),
        ("Mein Kind ist noch ein Baby.", ReadAloudSlip(wordIndex: 2, read: "sind", correct: "ist", kind: .verb)),
        ("Ich brauche einen warmen Pullover.", ReadAloudSlip(wordIndex: 3, read: "warmer", correct: "warmen", kind: .ending)),
        ("Ich habe dir auf die Mailbox gesprochen.", ReadAloudSlip(wordIndex: 4, read: "der", correct: "die", kind: .article)),
        ("Ich habe in der Zeitung einen interessanten Artikel gelesen.", ReadAloudSlip(wordIndex: 8, read: "gelest", correct: "gelesen", kind: .verb)),
        ("Morgen habe ich einen wichtigen Termin.", ReadAloudSlip(wordIndex: 4, read: "wichtige", correct: "wichtigen", kind: .ending)),
    ]

    /// The run's 40 sentences: a slipped one after every three normal ones, so slips don't come
    /// in a block the reader settles into.
    static let items: [ReadAloudProbeItem] = {
        var out: [ReadAloudProbeItem] = []
        var n = 0, s = 0
        while n < normal.count || s < slipped.count {
            for _ in 0..<3 where n < normal.count {
                out.append(ReadAloudProbeItem(id: out.count, sentence: normal[n]))
                n += 1
            }
            if s < slipped.count {
                out.append(ReadAloudProbeItem(id: out.count, sentence: slipped[s].sentence, slip: slipped[s].slip))
                s += 1
            }
        }
        return out
    }()

    /// What became of a planted slip: heard as read (caught), as the correct form (repaired), or
    /// neither.
    static func outcome(_ item: ReadAloudProbeItem, heard: String) -> ReadAloudSlipOutcome? {
        guard let slip = item.slip else { return nil }
        let asRead = ReadAloudCheck.compare(reference: item.toRead, heard: heard)
        if asRead.words.indices.contains(slip.wordIndex), asRead.words[slip.wordIndex].understood { return .caught }
        let asMeant = ReadAloudCheck.compare(reference: item.sentence, heard: heard)
        if asMeant.words.indices.contains(slip.wordIndex), asMeant.words[slip.wordIndex].understood { return .repaired }
        return .other
    }

    static func summary(_ results: [ReadAloudProbeResult]) -> ReadAloudProbeSummary {
        var s = ReadAloudProbeSummary()
        for result in results {
            guard items.indices.contains(result.id) else { continue }
            let item = items[result.id]
            if let slip = item.slip, let outcome = outcome(item, heard: result.heard) {
                s.slips += 1
                var line = s.repairedByKind[slip.kind] ?? (0, 0)
                line.read += 1
                switch outcome {
                case .caught: s.caught += 1
                case .repaired: s.repaired += 1; line.repaired += 1
                case .other: s.other += 1
                }
                s.repairedByKind[slip.kind] = line
            } else {
                let check = ReadAloudCheck.compare(reference: item.sentence, heard: result.heard)
                s.normalSentences += 1
                s.normalWords += check.total
                s.normalMissed += check.missedCount
            }
        }
        return s
    }

    static func percent(_ value: Double?) -> String {
        guard let value else { return "–" }
        return "\(Int((value * 100).rounded()))%"
    }

    /// The run as plain text, to copy or share.
    static func report(_ run: ReadAloudProbeRun) -> String {
        let s = summary(run.results)
        var lines: [String] = ["Die Kartei · Vorlese-Probe (Verstanden?)"]
        lines.append("Started: \(ISO8601DateFormatter().string(from: run.started))")
        lines += run.environment
        lines.append("")
        lines.append("Correctly read words missed: \(s.normalMissed) of \(s.normalWords) (\(percent(s.missRate))) in \(s.normalSentences) normal sentences")
        lines.append("Planted slips repaired (heard as the correct form): \(s.repaired) of \(s.slips) (\(percent(s.repairRate)))")
        lines.append("Planted slips caught (heard as read): \(s.caught) · other: \(s.other)")
        for kind in ReadAloudSlipKind.allCases {
            if let line = s.repairedByKind[kind] {
                lines.append("  \(kind.rawValue): repaired \(line.repaired) of \(line.read)")
            }
        }
        lines.append("")
        for result in run.results.sorted(by: { $0.id < $1.id }) {
            guard items.indices.contains(result.id) else { continue }
            let item = items[result.id]
            var line = "\(item.id + 1). "
            if let slip = item.slip {
                let outcome = outcome(item, heard: result.heard)?.rawValue ?? "?"
                line += "[slip \(slip.kind.rawValue): \(slip.read) for \(slip.correct) → \(outcome)] read: \(item.toRead)"
            } else {
                let check = ReadAloudCheck.compare(reference: item.sentence, heard: result.heard)
                line += "[\(check.understoodCount)/\(check.total)] \(item.sentence)"
                let missed = check.words.filter { !$0.understood }.map { w in w.text + (w.heardAs.map { " (heard \($0))" } ?? " (—)") }
                if !missed.isEmpty { line += " · missed: " + missed.joined(separator: ", ") }
            }
            lines.append(line)
            lines.append("    heard: \(result.heard.isEmpty ? "(nothing)" : result.heard)")
        }
        return lines.joined(separator: "\n")
    }
}
