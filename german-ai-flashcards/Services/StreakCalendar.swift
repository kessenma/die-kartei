//
//  StreakCalendar.swift
//  german-ai-flashcards
//
//  The streak calendar's rules, apart from its views (StreakCalendarView.swift): the four ranges,
//  the per-day "how much" numbers and their 0…4 shade bands, the calendar maths behind the
//  Week/Month pages and the range summary, and what the day sheet lists for a day's totals. Every
//  number is read off the study-day log (`StudyDayCounts`), so iOS's `StudyDay` and Android's
//  `StudyDayRecord` give the same calendar. Shared with Android (DieKarteiCore).
//

import Foundation

// MARK: - Range

/// The four zoom levels the streak calendar offers, chosen by the segmented control.
nonisolated enum StreakRange: String, CaseIterable, Identifiable {
    case week, month, threeMonths, year
    var id: String { rawValue }

    var label: String {
        switch self {
        case .week:        return "Week"
        case .month:       return "Month"
        case .threeMonths: return "3 Mo"
        case .year:        return "Year"
        }
    }

    /// The dense heatmap views use tiny cells; only the two calendar views (and 3-Month) are big
    /// enough to tap comfortably, so Year stays an overview.
    var isTappable: Bool { self != .year }
}

// MARK: - The log, as the calendar reads it

/// What the calendar needs from the study-day log, read once: each active day's item count and
/// seconds, the active rows for the range summary, and the streak.
nonisolated struct StreakLog {
    /// Per local midnight: every signal the streak counts, summed into one "how much" number.
    let items: [Date: Int]
    /// Per local midnight: seconds on task.
    let seconds: [Date: Int]
    /// The active rows (`dayStart`, `totalSeconds`), for the range summary.
    let activeRows: [(dayStart: Date, seconds: Int)]
    let streak: Int

    init<D: StudyDayCounts>(_ days: [D], asOf now: Date = Date(), calendar: Calendar = .current) {
        var items: [Date: Int] = [:]
        var seconds: [Date: Int] = [:]
        var rows: [(dayStart: Date, seconds: Int)] = []
        for day in days where day.hasActivity {
            let key = calendar.startOfDay(for: day.dayStart)
            // Story reading joins as one unit per minute, which puts a ten-minute read in the same
            // band as ten cards; a word copied out on a Schreibblatt counts like a card.
            items[key, default: 0] += Self.items(day)
            seconds[key, default: 0] += day.totalSeconds
            rows.append((day.dayStart, day.totalSeconds))
        }
        self.items = items
        self.seconds = seconds
        self.activeRows = rows
        self.streak = StudyStreak.currentStreak(days, asOf: now, calendar: calendar)
    }

    /// One day's "how much": cards, grammar, chats, story questions, story minutes, Schreibblatt
    /// words and Hören items.
    static func items<D: StudyDayCounts>(_ day: D) -> Int {
        day.count("cardsReviewed") + day.count("grammarExercises") + day.count("conversations")
            + day.count("storyQuestions") + day.count("storySeconds") / 60
            + day.count("sheetWordsWritten") + day.count("hoerenItems")
    }

    func metrics(byTime: Bool) -> DayMetrics {
        DayMetrics(items: items, seconds: seconds, byTime: byTime)
    }

    /// The log summed over `start ..< end` (both at midnight), as `StudyStreak.timeSummary`.
    func timeSummary(from start: Date, to end: Date) -> StudyTimeSummary {
        var total = 0
        var active = 0
        for row in activeRows where row.dayStart >= start && row.dayStart < end {
            active += 1
            total += row.seconds
        }
        return StudyTimeSummary(totalSeconds: total, activeDays: active)
    }
}

// MARK: - Per-day metrics

/// Both "how much" measures for every logged day, plus which one the calendar is currently shaded
/// by. Passed down whole so a cell can shade by one and still describe the other out loud.
nonisolated struct DayMetrics {
    let items: [Date: Int]
    let seconds: [Date: Int]
    /// Set by the Items/Time switch under the calendar.
    let byTime: Bool

    func itemCount(on date: Date) -> Int { items[Calendar.current.startOfDay(for: date)] ?? 0 }
    func secondsSpent(on date: Date) -> Int { seconds[Calendar.current.startOfDay(for: date)] ?? 0 }

    /// 0…4 shade band for a day, by whichever measure is selected.
    func level(on date: Date) -> Int {
        byTime ? StreakShade.level(forSeconds: secondsSpent(on: date))
               : StreakShade.level(for: itemCount(on: date))
    }

    /// What VoiceOver reads for a cell — always both measures, whichever is being shaded.
    func spokenValue(on date: Date) -> String {
        let count = itemCount(on: date)
        let secs = secondsSpent(on: date)
        guard count > 0 || secs > 0 else { return "No study" }
        var parts: [String] = []
        if count > 0 { parts.append("\(count) items studied") }
        if secs > 0 { parts.append(StudyTimeFormat.long(secs)) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Shade scale

/// The empty → deep-blue ramp, shared by every view and the legend so they never drift. The
/// colours are in StreakCalendarView.swift.
nonisolated enum StreakShade {
    /// 0 = nothing, 4 = a heavy day. Buckets are by total items studied.
    static func level(for count: Int) -> Int {
        switch count {
        case 0:        return 0
        case 1...4:    return 1
        case 5...14:   return 2
        case 15...29:  return 3
        default:       return 4
        }
    }

    /// The same ramp measured in time instead of items: a five-minute sitting is a light day, half
    /// an hour or more is a heavy one. Anything under a minute reads as a light day rather than a
    /// blank one, so a quick drill still shows up.
    static func level(forSeconds seconds: Int) -> Int {
        switch seconds / 60 {
        case ..<0:     return 0
        case 0:        return seconds > 0 ? 1 : 0
        case 1...5:    return 1
        case 6...15:   return 2
        case 16...29:  return 3
        default:       return 4
        }
    }
}

// MARK: - Calendar maths

nonisolated enum StreakCalendarMath {
    /// Monday (locale-independent) of the week containing `date`, so rows/strips are always Mon…Sun.
    static func mondayOfWeek(containing date: Date, calendar cal: Calendar = .current) -> Date {
        let day = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: day) // 1 = Sun … 7 = Sat
        let daysSinceMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysSinceMonday, to: day) ?? day
    }

    /// The half-open span the summary describes — the page you're on for Week/Month, and the
    /// trailing window the heatmap draws for 3-Month/Year.
    static func summaryRange(_ range: StreakRange, weekOffset: Int, monthOffset: Int,
                             now: Date = Date(), calendar cal: Calendar = .current) -> (start: Date, end: Date) {
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        switch range {
        case .week:
            let monday = cal.date(byAdding: .day, value: 7 * weekOffset,
                                  to: mondayOfWeek(containing: today, calendar: cal)) ?? today
            return (monday, cal.date(byAdding: .day, value: 7, to: monday) ?? monday)
        case .month:
            let firstOfThis = cal.date(from: cal.dateComponents([.year, .month], from: today)) ?? today
            let start = cal.date(byAdding: .month, value: monthOffset, to: firstOfThis) ?? firstOfThis
            return (start, cal.date(byAdding: .month, value: 1, to: start) ?? start)
        case .threeMonths:
            let start = cal.date(byAdding: .day, value: -7 * 12,
                                 to: mondayOfWeek(containing: today, calendar: cal)) ?? today
            return (start, tomorrow)
        case .year:
            let start = cal.date(byAdding: .day, value: -7 * 52,
                                 to: mondayOfWeek(containing: today, calendar: cal)) ?? today
            return (start, tomorrow)
        }
    }

    /// The Month page's cells: leading `nil` pads (for the weekdays before the 1st) then one entry
    /// per day of the month.
    static func monthCells(firstOfMonth: Date, calendar cal: Calendar = .current) -> [Date?] {
        let weekday = cal.component(.weekday, from: firstOfMonth)
        let leading = (weekday + 5) % 7
        let dayCount = cal.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        var result: [Date?] = Array(repeating: nil, count: leading)
        for d in 0..<dayCount {
            result.append(cal.date(byAdding: .day, value: d, to: firstOfMonth))
        }
        return result
    }
}

// MARK: - Durations

/// The one place study durations turn into text, so the calendar, the day sheet, and the range
/// summary always phrase the same number the same way. Rolls up to hours once there are any.
nonisolated enum StudyTimeFormat {
    /// `"—"` / `"< 1 min"` / `"37 min"` / `"2 h 05 min"` / `"3 h"`.
    static func long(_ seconds: Int) -> String {
        guard seconds > 0 else { return "—" }
        guard seconds >= 60 else { return "< 1 min" }
        let minutes = seconds / 60
        guard minutes >= 60 else { return "\(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) h" : "\(hours) h \(String(format: "%02d", rest)) min"
    }

    /// The compact form for tight spots (a cell's accessibility value, a summary chip): `"45m"`,
    /// `"2h 05m"`.
    static func short(_ seconds: Int) -> String {
        guard seconds >= 60 else { return seconds > 0 ? "<1m" : "0m" }
        let minutes = seconds / 60
        guard minutes >= 60 else { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(String(format: "%02d", rest))m"
    }

    /// Story times as the story screens write them: `"45 s"`, `"12 min"`, `"1 h 05 min"`.
    static func storyShort(_ seconds: Int) -> String {
        if seconds < 60 { return "\(max(0, seconds)) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min" }
        return "\(minutes / 60) h \(String(format: "%02d", minutes % 60)) min"
    }
}

// MARK: - Day sheet facts

/// One activity family's share of a day's time, for the day sheet's breakdown.
struct DayTimeSliceFact: Equatable {
    let label: String
    let icon: String
    let accent: TodayAccent
    let seconds: Int
}

/// A row the day sheet builds from a day's totals: iOS only for a day that left no per-record
/// trail (a cross-deck Daily Review), Android for every day (it keeps no per-round list there).
struct DayTotalsFact: Equatable {
    enum Kind: Equatable { case cards, grammar, conversation, storyReading, games, hoeren, sheetWords }
    let kind: Kind
    let icon: String
    let accent: TodayAccent
    let title: String
    let subtitle: String
}

enum DayDetailFacts {
    /// The day's time on task, split by activity family, biggest first — the same numbers the
    /// calendar shades and the range summary totals.
    static func timeSlices<D: StudyDayCounts>(_ day: D) -> [DayTimeSliceFact] {
        let candidates: [DayTimeSliceFact] = [
            DayTimeSliceFact(label: "Cards", icon: "rectangle.on.rectangle.angled", accent: .blue,
                             seconds: day.count("cardSeconds")),
            DayTimeSliceFact(label: "Grammar", icon: "checklist", accent: .purple,
                             seconds: day.count("grammarSeconds")),
            DayTimeSliceFact(label: "Conversation", icon: "bubble.left.and.bubble.right.fill", accent: .green,
                             seconds: day.count("conversationSeconds")),
            DayTimeSliceFact(label: "Stories", icon: "book.pages", accent: .pink,
                             seconds: day.count("storySeconds")),
            DayTimeSliceFact(label: "Story questions", icon: "text.badge.checkmark", accent: .orange,
                             seconds: day.count("storyQuizSeconds")),
            DayTimeSliceFact(label: "Spiele", icon: "gamecontroller.fill", accent: .teal,
                             seconds: day.count("gameSeconds")),
            DayTimeSliceFact(label: "Zeichnen", icon: "pencil.and.scribble", accent: .indigo,
                             seconds: day.count("drawingSeconds")),
            DayTimeSliceFact(label: "Schreiben", icon: "square.and.pencil", accent: .mint,
                             seconds: day.count("writingSeconds")),
            DayTimeSliceFact(label: "Hören", icon: "headphones", accent: .brown,
                             seconds: day.count("hoerenSeconds")),
        ]
        return candidates.filter { $0.seconds > 0 }.sorted { $0.seconds > $1.seconds }
    }

    /// One row per activity family the day has a count for. iOS's fallback uses the first four
    /// kinds (its other activities always leave a record of their own).
    static func totals<D: StudyDayCounts>(_ day: D) -> [DayTotalsFact] {
        guard day.hasActivity else { return [] }
        var out: [DayTotalsFact] = []
        let cards = day.count("cardsReviewed")
        if cards > 0 {
            out.append(DayTotalsFact(kind: .cards, icon: "rectangle.on.rectangle.angled", accent: .blue,
                                     title: "Flashcard review", subtitle: "\(cards) cards reviewed"))
        }
        let grammar = day.count("grammarExercises")
        if grammar > 0 {
            out.append(DayTotalsFact(kind: .grammar, icon: "checklist", accent: .purple,
                                     title: "Grammar practice", subtitle: "\(grammar) exercises"))
        }
        let chats = day.count("conversations")
        if chats > 0 {
            out.append(DayTotalsFact(kind: .conversation, icon: "bubble.left.and.bubble.right.fill", accent: .green,
                                     title: "Conversation practice", subtitle: "\(chats) finished"))
        }
        let story = day.count("storySeconds")
        if story > 0 {
            out.append(DayTotalsFact(kind: .storyReading, icon: "book.pages", accent: .pink,
                                     title: "Story reading", subtitle: StudyTimeFormat.storyShort(story)))
        }
        let games = day.count("gameWordsSolved")
        if games > 0 {
            out.append(DayTotalsFact(kind: .games, icon: "gamecontroller.fill", accent: .teal,
                                     title: "Spiele", subtitle: "\(games) \(games == 1 ? "word" : "words") solved"))
        }
        let hoeren = day.count("hoerenItems")
        if hoeren > 0 {
            out.append(DayTotalsFact(kind: .hoeren, icon: "headphones", accent: .brown,
                                     title: "Hören", subtitle: "\(hoeren) \(hoeren == 1 ? "item" : "items") heard"))
        }
        let sheet = day.count("sheetWordsWritten")
        if sheet > 0 {
            out.append(DayTotalsFact(kind: .sheetWords, icon: "hand.draw", accent: .schreiben,
                                     title: "Schreibblatt",
                                     subtitle: "\(sheet) \(sheet == 1 ? "word" : "words") written by hand"))
        }
        return out
    }
}
