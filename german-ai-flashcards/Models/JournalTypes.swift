//
//  JournalTypes.swift
//  german-ai-flashcards
//
//  The Schreiben room's plain values: what kind of entry it is, where an essay's prompt came
//  from, and the tutor's check as it is stored on the entry. Moved out of JournalEntry.swift
//  unchanged so Android's journal (DieKarteiCore) reads and writes the same shapes. Foundation
//  only. See docs/SCHREIBEN.md.
//

import Foundation

// MARK: - Kinds

enum JournalKind: String, CaseIterable, Codable, Identifiable {
    /// Free writing, kept as a diary.
    case tagebuch
    /// Writing to a prompt, checked and scored.
    case aufsatz

    var id: String { rawValue }

    var germanLabel: String {
        switch self {
        case .tagebuch: "Tagebuch"
        case .aufsatz: "Aufsatz"
        }
    }

    var englishLabel: String {
        switch self {
        case .tagebuch: "Journal"
        case .aufsatz: "Essay"
        }
    }

    var title: String { BilingualLabel.text(de: germanLabel, en: englishLabel) }

    var systemImage: String {
        switch self {
        case .tagebuch: "book.closed"
        case .aufsatz: "doc.text"
        }
    }
}

/// Where an essay's prompt came from.
enum JournalPromptSource: String, Codable {
    case bank, coach, tutor, own
}

// MARK: - The check, as stored

/// What the tutor said about one piece of writing, sentence by sentence, with the app's own
/// score beside it. Stored whole on the entry.
struct WritingCheck: Codable, Hashable {
    var sentences: [WritingSentenceCheck]
    /// The tutor's one-sentence comment, or the app's line when the tutor's failed its gate.
    var comment: String?
    /// True when `comment` is the app's own fallback, not the tutor's words.
    var commentIsFallback: Bool = false
    /// Essays only; nil for a Tagebuch entry or a text too short to score.
    var score: WritingScore?
    var modelID: String?
    var checkedAt: Date
    /// When the text had more sentences than one run checks, how many were checked.
    var checkedSentenceLimit: Int?

    var okCount: Int { sentences.filter { $0.outcome == .ok }.count }
    var fixCount: Int { sentences.filter { $0.outcome == .fix }.count }
    var unsureCount: Int { sentences.filter { $0.outcome == .unsure }.count }
    var skippedCount: Int { sentences.filter { $0.outcome == .skipped }.count }

    /// Counts of corrected sentences by category, most frequent first.
    var categoryCounts: [(category: String, count: Int)] {
        var counts: [String: Int] = [:]
        for s in sentences where s.outcome == .fix {
            counts[s.categoryRaw ?? "-", default: 0] += 1
        }
        return counts.map { (category: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.category < $1.category }
    }

    /// A short, stable fingerprint of the text a check was made on. Not cryptographic: it only
    /// has to notice an edit.
    static func hash(of text: String) -> String {
        var h: UInt64 = 1_469_598_103_934_665_603
        for byte in text.utf8 {
            h ^= UInt64(byte)
            h = h &* 1_099_511_628_211
        }
        return String(h, radix: 16)
    }
}

/// One sentence's verdict.
struct WritingSentenceCheck: Codable, Hashable, Identifiable {
    enum Outcome: String, Codable {
        /// Correct as written.
        case ok
        /// The tutor offered a correction that passed every gate.
        case fix
        /// The tutor was unsure, silent, or its correction failed a gate: "prüfen", never wrong.
        case unsure
        /// Left alone: not German (a Tagebuch entry written in English).
        case skipped
    }

    var index: Int
    var original: String
    var outcome: Outcome
    var corrected: String?
    var reason: String?
    /// A `GrammarFocus` raw value, or one of the check's own extra categories
    /// (`WritingTutorCheck.extraCategories`), or nil.
    var categoryRaw: String?
    /// The learner took the correction into the text.
    var applied: Bool = false

    var id: Int { index }

    var focus: GrammarFocus? { categoryRaw.flatMap(GrammarFocus.init(rawValue:)) }
}

/// The app's score for an essay. Computed from the sentence verdicts and the prompt's target
/// length; the tutor assigns nothing.
struct WritingScore: Codable, Hashable {
    var ok: Int
    var fix: Int
    var unsure: Int
    var skipped: Int
    var words: Int
    var targetMin: Int
    var targetMax: Int

    /// Sentences with a verdict either way.
    var checked: Int { ok + fix }

    /// Too few judged sentences to put a number on.
    static let minimumChecked = 3

    var cleanRatio: Double { checked > 0 ? Double(ok) / Double(checked) : 0 }

    /// 1 inside the target, falling off linearly outside it; 1 when the prompt set no target.
    var lengthScore: Double {
        guard targetMax > 0, targetMax > targetMin else { return 1 }
        if words >= targetMin && words <= targetMax { return 1 }
        let distance = words < targetMin ? targetMin - words : words - targetMax
        return max(0, 1 - Double(distance) / Double(targetMax - targetMin))
    }

    /// 0…100, or nil when fewer than `minimumChecked` sentences were judged. Seven tenths how
    /// clean, three tenths how close to the target length.
    var points: Int? {
        guard checked >= Self.minimumChecked else { return nil }
        return Int((70 * cleanRatio + 30 * lengthScore).rounded())
    }
}

/// A word the learner looked up while writing.
struct JournalLookup: Codable, Hashable, Identifiable {
    var german: String
    var english: String
    var at: Date

    var id: String { german.lowercased() }
}
