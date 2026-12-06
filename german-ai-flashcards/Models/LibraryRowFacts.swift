//
//  LibraryRowFacts.swift
//  german-ai-flashcards
//
//  What the Library's rows say about a deck, a deck's past sessions and a saved chat. Foundation
//  only and shared with the Android app (DieKarteiCore): iOS builds the facts from `SavedDeck`,
//  `QuizResult` and `ChatConversation`, Android from the matching records, and both draw them
//  with the shared row views (Features/Library/LibraryRows.swift).
//

import Foundation

/// One finished session on a deck, as a deck row's "Last:" line and the stats sheet show it.
struct DeckResultFacts: Identifiable, Equatable {
    var id: UUID
    var date: Date
    var correctCount: Int
    var totalCards: Int
    var durationSeconds: Int
    var mode: FlashcardStyle

    var incorrectCount: Int { totalCards - correctCount }
    var scorePercentage: Int { Self.scorePercentage(correct: correctCount, total: totalCards) }
    var formattedDuration: String { Self.formattedDuration(durationSeconds) }

    /// "Last: 12/17 — 70% — 1m 42s" (no time when none was kept).
    var lastLine: String {
        "Last: \(correctCount)/\(totalCards) — \(scorePercentage)%\(durationSeconds > 0 ? " — \(formattedDuration)" : "")"
    }

    static func scorePercentage(correct: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        return Int(Double(correct) / Double(total) * 100)
    }

    /// "1m 42s", or "42s" under a minute.
    static func formattedDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let rest = seconds % 60
        if minutes > 0 {
            return "\(minutes)m \(rest)s"
        }
        return "\(rest)s"
    }
}

/// Where a deck came from, as its row names it ("From the story …").
struct DeckSource: Equatable {
    let text: String
    let symbol: String
}

/// A Library deck row: the topic, its badges, the last session and when it was made.
struct DeckRowFacts {
    var topic: String
    var cardCount: Int
    var includeExamples = false
    var includeConjugations = false
    /// The deck asked for verbs on purpose (not "all word types").
    var showsVerbs = false
    var hasPausedSession = false
    var createdAt: Date
    var generationTimeSeconds: Double = 0
    /// The model's logo asset, when a downloadable model made the deck.
    var logoName: String? = nil
    /// A symbol for document decks, which no single model made.
    var kindSymbol: String? = nil
    var course: String? = nil
    var source: DeckSource? = nil
    var latest: DeckResultFacts? = nil

    /// "42s (2.5s/card)" under a minute, else "1m 42s".
    var generationTimeLabel: String {
        let s = generationTimeSeconds
        if s < 60 {
            return cardCount > 0 ? "\(Int(s))s (\(String(format: "%.1f", s / Double(cardCount)))s/card)" : "\(Int(s))s"
        }
        let m = Int(s) / 60
        let rem = Int(s) % 60
        return "\(m)m \(rem)s"
    }

    static func showsVerbs(_ filter: WordTypeFilter) -> Bool {
        filter.includesVerbs && filter != .all
    }

    /// The logo asset for the deck's generator, or nil when there's none to show (the built-in
    /// model has no asset).
    static func logoName(generatorRaw: String) -> String? {
        if let model = MLXModel(rawValue: generatorRaw) {
            return model.usesSFSymbolLogo ? nil : model.logoName
        }
        if generatorRaw == "goethe" { return "logo-goethe" }
        return nil
    }
}

extension DeckKind {
    /// A symbol standing for the deck's source when it has no model logo: the document kinds.
    var rowSymbol: String? {
        switch self {
        case .job: "briefcase.fill"
        case .song: "music.note"
        case .classNotes: "graduationcap.fill"
        case .document: "doc.plaintext"
        case .story: "book.pages"
        case .paper: "doc.text"
        case .conversation: "bubble.left.and.bubble.right"
        case .phrase: "ear.badge.waveform"
        default: nil
        }
    }
}

/// A saved chat's row in the Library: what it practised, when, for how long, what it used.
struct ConversationRowFacts {
    var symbolName: String
    var title: String
    var subtitle: String
    var createdAt: Date
    var durationLabel: String
    var hintsUsed = 0
    var translationsUsed = 0
    var typed = false
    var hasReport = false
    var model: MLXModel? = nil

    /// "m:ss".
    static func durationLabel(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    static func symbolName(mode: ConversationMode, scenario: ConversationScenario?) -> String {
        if let scenario { return scenario.systemImage }
        return mode.systemImage
    }

    /// "Beim Bäcker · A2 · Dativ" or "Interview prep · Technical round · Company · City · B1".
    static func subtitle(mode: ConversationMode, scenario: ConversationScenario?, interviewRound: InterviewRound?,
                         company: String?, location: String?, level: CEFRLevel, focusAreas: [GrammarFocus]) -> String {
        var parts: [String] = []
        if mode == .scenario, let scenario {
            parts.append(scenario.germanTitle)
        } else if mode == .interview {
            // What the chat rehearsed.
            parts.append(mode.libraryLabel)
            if let interviewRound { parts.append(interviewRound.label) }
            for detail in [company, location] {
                if let detail = detail?.trimmingCharacters(in: .whitespacesAndNewlines), !detail.isEmpty {
                    parts.append(detail)
                }
            }
        } else {
            parts.append(mode.rawValue)
        }
        parts.append(level.rawValue)
        if !focusAreas.isEmpty {
            parts.append(focusAreas.map(\.germanLabel).joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }
}

extension ChatSetup {
    /// The row subtitle for a chat kept as this setup (Android's records).
    var librarySubtitle: String {
        ConversationRowFacts.subtitle(mode: mode, scenario: scenario, interviewRound: interviewRound,
                                      company: jobCompany, location: jobLocation, level: level,
                                      focusAreas: focusAreas)
    }
}

// MARK: - From the records (Android's stores)

extension QuizResultRecord {
    var facts: DeckResultFacts {
        DeckResultFacts(id: id, date: date, correctCount: correctCount, totalCards: totalCards,
                        durationSeconds: durationSeconds, mode: FlashcardStyle(rawValue: studyModeRaw) ?? .default)
    }
}

extension DeckRecord {
    /// The row for this deck, given its card count and newest result. A paused session isn't
    /// kept in the record (it never syncs).
    func rowFacts(cardCount: Int, latest: QuizResultRecord?) -> DeckRowFacts {
        let kind = DeckKind(generatorRaw: generatorRaw)
        return DeckRowFacts(
            topic: topic,
            cardCount: cardCount,
            includeExamples: includeExamples,
            includeConjugations: includeConjugations,
            showsVerbs: DeckRowFacts.showsVerbs(WordTypeFilter(rawValue: wordTypeFilterRaw) ?? .all),
            createdAt: createdAt,
            generationTimeSeconds: generationTimeSeconds,
            logoName: DeckRowFacts.logoName(generatorRaw: generatorRaw),
            kindSymbol: kind.rowSymbol,
            latest: latest?.facts
        )
    }
}

extension ChatConversationRecord {
    /// The row for this chat. Hints and translations come from the report when there is one,
    /// else from `messages` (as iOS counts them).
    func rowFacts(messages: [ChatMessageRecord] = []) -> ConversationRowFacts {
        let setup = self.setup
        let report = try? summary?.decoded(as: ConversationSummary.self)
        return ConversationRowFacts(
            symbolName: ConversationRowFacts.symbolName(mode: setup.mode, scenario: setup.scenario),
            title: title,
            subtitle: setup.librarySubtitle,
            createdAt: createdAt,
            durationLabel: ConversationRowFacts.durationLabel(durationSeconds),
            hintsUsed: report?.hintsUsed ?? messages.filter(\.usedHint).count,
            translationsUsed: report?.translationsUsed
                ?? messages.filter { $0.roleRaw != ChatRole.user.rawValue && $0.translationText != nil }.count,
            typed: setup.inputMode == .type,
            hasReport: summary != nil,
            model: setup.model
        )
    }
}
