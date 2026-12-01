//
//  DayRoundRows.swift
//  german-ai-flashcards
//
//  The streak calendar's day sheet, one row per saved round: what each kind of round says (its
//  icon, colour, title and „12 nouns · 9/12 first try · 48s“ line). Moved out of iOS's loader
//  (DayDetailSheet+Platform.swift) so both apps word a round the same way; each app's loader finds
//  the day's rounds in its own store. Foundation only (DieKarteiCore); the colour is a name the
//  sheet maps (`DayExercise.init(_:)`, DayDetailSheet.swift).
//

import Foundation

struct DayRoundRow {
    enum Tint: Equatable {
        case accent(TodayAccent)
        /// A Kasus round wears its topic's colour (purple without one).
        case topic(GrammarTopic?)
    }

    let time: Date
    let icon: String
    let tint: Tint
    let title: String
    let subtitle: String
    /// The day-totals family this round counts toward (nil: none of them alone), so a loader
    /// that adds totals rows for what no round shows doesn't show the same work twice.
    var family: DayTotalsFact.Kind? = nil
}

enum DayRoundRows {
    static func conversation(createdAt: Date, title: String) -> DayRoundRow {
        DayRoundRow(time: createdAt, icon: "bubble.left.and.bubble.right.fill", tint: .accent(.green),
                    title: title.isEmpty ? "Conversation" : title, subtitle: "Conversation practice",
                    family: .conversation)
    }

    static func matching(_ r: some MatchingRoundTotals, date: Date) -> DayRoundRow {
        var parts = ["\(r.pairCount) pairs", "\(r.firstTryCount)/\(r.pairCount) first try"]
        if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
        return DayRoundRow(time: date, icon: "square.grid.2x2.fill", tint: .accent(.orange),
                           title: r.topic.isEmpty ? "Card matching" : "Matching · \(r.topic)",
                           subtitle: parts.joined(separator: " · "))
    }

    static func article(_ r: some GrammarRoundTotals, topic: String) -> DayRoundRow {
        var parts = ["\(r.questionCount) nouns", "\(r.firstTryCount)/\(r.questionCount) first try"]
        if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
        return DayRoundRow(time: r.date, icon: "textformat.abc", tint: .accent(.indigo),
                           title: topic.isEmpty ? "Der · Die · Das" : "Der · Die · Das · \(topic)",
                           subtitle: parts.joined(separator: " · "), family: .grammar)
    }

    static func preposition(_ r: some GrammarRoundTotals, topic: String) -> DayRoundRow {
        var parts = ["\(r.questionCount) prepositions", "\(r.firstTryCount)/\(r.questionCount) first try"]
        if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
        return DayRoundRow(time: r.date, icon: "arrow.triangle.branch", tint: .accent(.purple),
                           title: topic.isEmpty ? "Präpositionen" : "Präpositionen · \(topic)",
                           subtitle: parts.joined(separator: " · "), family: .grammar)
    }

    /// Hören: a Zahlen-Diktat or Diktat set, or one story's Worum geht's? Nil for a kind this
    /// build doesn't know.
    static func hoeren(_ r: some HoerenRoundFacts) -> DayRoundRow? {
        guard let kind = r.kind else { return nil }
        var subtitle = r.summaryLine
        if r.durationSeconds > 0 {
            subtitle += " · \(r.durationSeconds / 60 > 0 ? "\(r.durationSeconds / 60) min" : "\(r.durationSeconds)s")"
        }
        return DayRoundRow(time: r.date, icon: kind.systemImage, tint: .accent(.brown),
                           title: "Hören · \(kind.germanLabel)", subtitle: subtitle, family: .hoeren)
    }

    /// Kasus path: a story's Markieren or Endungen (Finden or Einsetzen on older days), or a
    /// unit's Schnellrunde. `storyTitle` names a story round's story (looked up from its id, so a
    /// renamed story still reads right on old days); only called for story rounds.
    static func kasus(_ r: some KasusRoundFacts, storyTitle: () -> String?) -> DayRoundRow {
        // The two story steps count by the round's own state; every other step by its meta.
        // A step this build doesn't know counts plain answers.
        let step = r.step
        let noun: String = switch step {
        case .find?:      r.isMarkingRound ? "words" : "phrases"
        case .fill?:      r.isLegacyStoryRound ? "articles" : "endings"
        case let known?:  known.meta.countNoun.en
        case nil:         "answers"
        }
        var parts: [String] = []
        if step?.meta.filing == .lesson {
            // A read lesson: nothing asked, so „gelesen“ instead of 0/0.
            parts.append("gelesen")
        } else if let score = r.markScore {
            parts.append("\(r.askedCount) \(noun)")
            parts.append(score.scoreLabel)
        } else {
            parts.append("\(r.askedCount) \(noun)")
            parts.append("\(r.firstTryCount)/\(r.askedCount) first try")
        }
        if let hint = r.hintLevel { parts.append(hint.germanLabel) }
        if r.revealedAnswers { parts.append("Lösung angezeigt") }
        if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
        // "Kasus · Der verlorene Schlüssel · Markieren · Dativ", "Kasus · Schnellrunde · Dativ",
        // "Kasus · Rollen · Dativ" (Verstehen), "Kasus · Lektion · Dativ".
        let title: [String?] = if let step, step.meta.filing != .story {
            ["Kasus", step.germanLabel, r.topic?.germanTitle]
        } else {
            ["Kasus", storyTitle(), r.stepLabel]
        }
        return DayRoundRow(time: r.date, icon: r.topic?.symbol ?? "checklist", tint: .topic(r.topic),
                           title: title.compactMap { $0 }.joined(separator: " · "),
                           subtitle: parts.joined(separator: " · "), family: .grammar)
    }

    /// A story reading or listening stretch.
    static func reading(_ r: some StoryReadingFacts) -> DayRoundRow {
        var parts = [StoryProgressService.formatShort(r.seconds)]
        if r.lookups > 0 { parts.append("\(r.lookups) looked up") }
        if r.wordsSaved > 0 { parts.append("\(r.wordsSaved) saved") }
        return DayRoundRow(time: r.date, icon: r.wasListening ? "ear" : "book.pages", tint: .accent(.pink),
                           title: r.wasListening ? "Hören · \(r.storyTitle)" : r.storyTitle,
                           subtitle: parts.joined(separator: " · "), family: .storyReading)
    }

    /// A story's comprehension quiz.
    static func storyQuiz(_ q: some StoryQuizFacts) -> DayRoundRow {
        var parts = ["\(q.questionCount) questions", "\(q.scorePercentage)%"]
        if q.durationSeconds > 0 { parts.append(StoryProgressService.formatShort(q.durationSeconds)) }
        return DayRoundRow(time: q.date, icon: "checklist", tint: .accent(.pink),
                           title: "Fragen · \(q.storyTitle)", subtitle: parts.joined(separator: " · "),
                           family: .storyReading)
    }
}
