//
//  TeacherReport.swift
//  german-ai-flashcards
//
//  Bericht für die Lehrerin (roadmap item 15, DLI-TI: feedback in writing that names the
//  deficiencies and the actions): the report's text from what each app gathered since the last
//  session (time practised, course words learned and failing, weak grammar with real examples,
//  the teacher's corrections, homework, open questions). iOS's `TeacherReportBuilder` gathers
//  from SwiftData, Android's from its records; both write the same German page here.
//  Foundation only (DieKarteiCore).
//

import Foundation

/// What the report says, gathered by each app.
struct TeacherReportFacts {
    var courseName: String
    var teacher: String?
    var since: Date
    /// Seconds practised on days with activity since `since`, and how many such days.
    var practisedSeconds: Int
    var practisedDays: Int
    /// Course-deck cards first reviewed since `since`.
    var learnedWords: Int
    /// "der Bahnhof", the course-deck words that keep failing, worst first.
    var failingWords: [String]
    /// The shakiest grammar points with up to two real examples each.
    var weakGrammar: [(focus: GrammarFocus, samples: [String])]
    /// The better versions the teacher gave since `since`.
    var corrections: [String]
    /// Homework from since `since`, or still open, oldest first.
    var homework: [(text: String, done: Bool)]
    var openQuestions: [String]
}

enum TeacherReport {

    /// The last session before today: by the schedule, else the newest entry before today, else a week.
    static func since(weekdaysRaw: String, entryDates: [Date], now: Date = .now, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        if let scheduled = ClassSchedule.previousSessionDay(weekdaysRaw: weekdaysRaw, from: now, calendar: calendar) {
            return scheduled
        }
        if let last = entryDates.filter({ $0 < today }).max() { return last }
        return calendar.date(byAdding: .day, value: -7, to: today) ?? today
    }

    /// The course words that keep failing (two lapses, or the last review missed), worst first.
    static func failingWords(_ cards: [(article: String?, word: String, lapses: Int, lastCorrect: Bool?)]) -> [String] {
        cards.filter { $0.lapses >= 2 || $0.lastCorrect == false }
            .sorted { $0.lapses > $1.lapses }
            .prefix(8)
            .map { card in [card.article, card.word].compactMap { $0 }.joined(separator: " ") }
    }

    /// The three shakiest grammar points of the coach's memory, with two examples each.
    static func weakGrammar(_ grammar: [String: GrammarSkill]) -> [(focus: GrammarFocus, samples: [String])] {
        grammar
            .compactMap { key, skill -> (GrammarFocus, GrammarSkill)? in
                guard skill.struggle >= GrammarSkill.shakyThreshold, let f = GrammarFocus(rawValue: key) else { return nil }
                return (f, skill)
            }
            .sorted { $0.1.struggle > $1.1.struggle }
            .prefix(3)
            .map { (focus: $0.0, samples: Array($0.1.samples.prefix(2))) }
    }

    /// The teacher's better versions on entries since `since`.
    static func corrections(_ entries: [some ClassEntryFacts], since: Date) -> [String] {
        entries.filter { $0.date >= since }.flatMap(\.teacherCorrections).map(\.better)
    }

    /// Homework set since `since`, or set earlier and still open, oldest first.
    static func homework(_ entries: [some ClassEntryFacts], since: Date) -> [(text: String, done: Bool)] {
        entries.filter { $0.hasHomework && ($0.date >= since || !$0.homeworkDone) }
            .sorted { $0.date < $1.date }
            .map { (text: String($0.homework.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)), done: $0.homeworkDone) }
    }

    static func text(_ facts: TeacherReportFacts) -> String {
        // German dates: the report is written for a German teacher.
        let sinceLabel = facts.since.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "de_DE")))
        var lines: [String] = []
        let teacher = facts.teacher?.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append("Bericht\(teacher.map { $0.isEmpty ? "" : " für \($0)" } ?? "") · \(facts.courseName)")
        lines.append("Seit dem \(sinceLabel)")
        lines.append("")

        // Time practised.
        let seconds = facts.practisedSeconds
        let days = facts.practisedDays
        lines.append("Geübt: \(seconds / 3600) Std. \(seconds % 3600 / 60) Min. an \(days) Tag\(days == 1 ? "" : "en")")

        // The course deck.
        lines.append("Neue Wörter aus dem Kurs geübt: \(facts.learnedWords)")
        if !facts.failingWords.isEmpty {
            lines.append("Wörter, die immer wieder falsch sind: " + facts.failingWords.joined(separator: ", "))
        }
        lines.append("")

        // Weak grammar with real examples from the coach's memory.
        if !facts.weakGrammar.isEmpty {
            lines.append("Grammatik, die noch wackelt:")
            for (focus, samples) in facts.weakGrammar {
                lines.append("• \(focus.germanLabel)")
                for sample in samples { lines.append("   \(sample)") }
            }
            lines.append("")
        }

        // Teacher-confirmed corrections since the last session.
        if !facts.corrections.isEmpty {
            lines.append("Ihre Korrekturen, die ich übe: " + facts.corrections.prefix(5).map { "„\($0)“" }.joined(separator: ", "))
            lines.append("")
        }

        // Homework.
        if !facts.homework.isEmpty {
            lines.append("Hausaufgaben:")
            for item in facts.homework {
                lines.append("• \(item.text) · \(item.done ? "erledigt" : "offen")")
            }
            lines.append("")
        }

        // Open questions.
        if !facts.openQuestions.isEmpty {
            lines.append("Meine Fragen:")
            for (i, q) in facts.openQuestions.enumerated() { lines.append("\(i + 1). \(q)") }
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
