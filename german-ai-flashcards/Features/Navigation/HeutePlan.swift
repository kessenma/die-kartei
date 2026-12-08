//
//  HeutePlan.swift
//  german-ai-flashcards
//
//  Heute's „Dein Plan“: today's Up Next recommendations (`TodayPlanner`, unchanged) cut to a
//  short list with minutes, plus one rotating skill slot, so Hören, Lieder, Schreiben and the
//  rest come round on their own day even when nothing is due there. An item gets its check when
//  the learner starts it from the plan; checked items stay on the list for the rest of the day.
//  Pure (the view hands in the recommendations and today's done log); shared with Android.
//

import Foundation

/// The skills the rotating slot takes turns with, one a day.
enum HeuteSkill: String, CaseIterable, Sendable {
    case hoeren, lieder, schreiben, sprechen, lesen, spiele, schreibblatt

    var german: String {
        switch self {
        case .hoeren: "Hören"
        case .lieder: "Lieder"
        case .schreiben: "Schreiben"
        case .sprechen: "Sprechen"
        case .lesen: "Lesen"
        case .spiele: "Spiele"
        case .schreibblatt: "Schreibblatt"
        }
    }

    var english: String {
        switch self {
        case .hoeren: "Listening"
        case .lieder: "Songs"
        case .schreiben: "Writing"
        case .sprechen: "Speaking"
        case .lesen: "Reading"
        case .spiele: "Games"
        case .schreibblatt: "Writing sheet"
        }
    }

    /// What the slot suggests, one plain line.
    var suggestion: String {
        switch self {
        case .hoeren: "A dictation or the numbers"
        case .lieder: "A song you like, line by line"
        case .schreiben: "A few lines in your Tagebuch"
        case .sprechen: "A short conversation"
        case .lesen: "A story at your level"
        case .spiele: "A quick game with your words"
        case .schreibblatt: "Write some words by hand"
        }
    }

    var systemImage: String {
        switch self {
        case .hoeren: "ear"
        case .lieder: "music.note.list"
        case .schreiben: "book.closed"
        case .sprechen: "bubble.left.and.bubble.right"
        case .lesen: "book.pages"
        case .spiele: "gamecontroller"
        case .schreibblatt: "pencil.and.list.clipboard"
        }
    }

    /// The room the slot opens (Lieder: the Hören room's song list, via its feature id).
    var room: NavRoom {
        switch self {
        case .hoeren, .lieder: .hoeren
        case .schreiben, .schreibblatt: .schreiben
        case .sprechen: .sprechen
        case .lesen: .lesen
        case .spiele: .spiele
        }
    }

    /// The feature the slot opens, when it is one exercise rather than the whole room.
    var featureID: String? {
        switch self {
        case .lieder: "lieder"
        case .schreiben: "tagebuch"
        case .schreibblatt: "schreibblatt"
        case .sprechen: "gespraech"
        case .lesen: "geschichten"
        case .hoeren, .spiele: nil
        }
    }

    var minutes: Int {
        switch self {
        case .hoeren: 5
        case .lieder: 8
        case .schreiben: 8
        case .sprechen: 8
        case .lesen: 8
        case .spiele: 4
        case .schreibblatt: 8
        }
    }
}

/// One row of the plan.
struct HeutePlanItem: Identifiable, Equatable {
    enum Source: Equatable {
        /// One of today's Up Next recommendations.
        case recommendation(TodayIntent)
        /// The rotating skill slot.
        case skill(HeuteSkill)
        /// Done earlier today and no longer recommended: shown checked, does nothing.
        case done
    }

    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let minutes: Int
    let source: Source
    var isDone: Bool
}

/// What today's done log remembers about a checked item, so it can stay on the list.
struct HeuteDoneEntry: Codable, Equatable {
    var id: String
    var title: String
    var subtitle: String
    var systemImage: String
    var minutes: Int
}

/// The done log: today's day stamp plus the checked items, as JSON in `heute.done`.
struct HeuteDoneLog: Codable, Equatable {
    static let defaultsKey = "heute.done"

    var day: String
    var entries: [HeuteDoneEntry]

    static func dayStamp(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The stored log, or an empty one when it is from another day or unreadable.
    static func decode(_ stored: String, today: String) -> HeuteDoneLog {
        guard let data = stored.data(using: .utf8),
              let log = try? JSONDecoder().decode(HeuteDoneLog.self, from: data),
              log.day == today else { return HeuteDoneLog(day: today, entries: []) }
        return log
    }

    func encoded() -> String {
        (try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    func marking(_ item: HeutePlanItem) -> HeuteDoneLog {
        guard !entries.contains(where: { $0.id == item.id }) else { return self }
        var copy = self
        copy.entries.append(.init(id: item.id, title: item.title, subtitle: item.subtitle,
                                  systemImage: item.systemImage, minutes: item.minutes))
        return copy
    }

    var doneIDs: Set<String> { Set(entries.map(\.id)) }
}

enum HeutePlan {
    /// The plan is 3 to 5 rows, the skill slot included.
    static let minItems = 3
    static let maxItems = 5

    /// A rough time for each kind of recommendation, for the row and the plan's total.
    static func minutes(for intent: TodayIntent) -> Int {
        switch intent {
        case .reviewDueCards: 6
        case .grammar: 4
        case .chat: 8
        case .buildDrillDeck: 3
        case .generateDeck: 3
        case .resumePausedDeck: 5
        case .wortschatz: 6
        case .verbReview: 4
        case .write: 8
        case .easyRound: 3
        case .classWords: 5
        case .worksheetRedo: 10
        case .beforeClass, .afterClass: 5
        case .foerderplan: 5
        case .hoerCheck: 6
        }
    }

    /// The skill a recommendation already covers, so the slot doesn't repeat it.
    static func coveredSkill(_ intent: TodayIntent) -> HeuteSkill? {
        switch intent {
        case .write: .schreiben
        case .chat: .sprechen
        case .hoerCheck: .hoeren
        default: nil
        }
    }

    /// Today's skill: one per day in turn, skipping any the plan already covers.
    static func rotatingSkill(dayIndex: Int, excluding: Set<HeuteSkill> = []) -> HeuteSkill {
        let skills = HeuteSkill.allCases
        let start = ((dayIndex % skills.count) + skills.count) % skills.count
        for step in 0..<skills.count {
            let skill = skills[(start + step) % skills.count]
            if !excluding.contains(skill) { return skill }
        }
        return skills[start]
    }

    /// The plan: up to `cap` (3…5) rows. Items checked earlier today come first and stay; then
    /// the open recommendations in the planner's order; the skill slot last.
    static func build(recommendations: [TodayRecommendation], dayIndex: Int,
                      done: HeuteDoneLog, cap: Int = 4) -> [HeutePlanItem] {
        let cap = min(max(cap, minItems), maxItems)
        let doneIDs = done.doneIDs

        let skill = rotatingSkill(dayIndex: dayIndex,
                                  excluding: Set(recommendations.compactMap { coveredSkill($0.intent) }))
        let skillItem = HeutePlanItem(
            id: "skill-\(skill.rawValue)", title: skill.german, subtitle: skill.suggestion,
            systemImage: skill.systemImage, minutes: skill.minutes, source: .skill(skill),
            isDone: doneIDs.contains("skill-\(skill.rawValue)"))

        // Done entries, in the order they were done, minus the slot (it keeps its own place).
        var items: [HeutePlanItem] = done.entries
            .filter { $0.id != skillItem.id }
            .prefix(cap - 1)
            .map { entry in
                let live = recommendations.first { $0.id == entry.id }
                return HeutePlanItem(id: entry.id, title: entry.title, subtitle: entry.subtitle,
                                     systemImage: entry.systemImage, minutes: entry.minutes,
                                     source: live.map { .recommendation($0.intent) } ?? .done, isDone: true)
            }

        // At least one open recommendation always gets a row, when there is one.
        let openRoom = max(1, cap - 1 - items.count)
        let open = recommendations.filter { !doneIDs.contains($0.id) }.prefix(openRoom)
        items += open.map { rec in
            let line = timedSubtitle(rec.subtitle)
            return HeutePlanItem(id: rec.id, title: rec.title, subtitle: line.subtitle, systemImage: rec.systemImage,
                                 minutes: line.minutes ?? minutes(for: rec.intent),
                                 source: .recommendation(rec.intent), isDone: false)
        }
        items.append(skillItem)
        return items
    }

    /// The planner's own estimate at the end of a subtitle ("Spaced repetition · ~4 min"): the row's
    /// minutes column shows it, so the line drops it and the two never disagree.
    static func timedSubtitle(_ subtitle: String) -> (subtitle: String, minutes: Int?) {
        let marker = " · ~"
        guard let range = subtitle.range(of: marker, options: .backwards),
              subtitle.hasSuffix(" min") else { return (subtitle, nil) }
        let number = subtitle[range.upperBound...].dropLast(" min".count)
        guard let minutes = Int(number), minutes > 0 else { return (subtitle, nil) }
        return (String(subtitle[..<range.lowerBound]), minutes)
    }

    /// What „Weiter“ starts: the first row not yet done.
    static func next(_ items: [HeutePlanItem]) -> HeutePlanItem? {
        items.first { !$0.isDone }
    }

    /// Minutes left in the plan.
    static func minutesLeft(_ items: [HeutePlanItem]) -> Int {
        items.filter { !$0.isDone }.reduce(0) { $0 + $1.minutes }
    }
}
