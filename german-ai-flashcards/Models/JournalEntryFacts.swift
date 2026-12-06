//
//  JournalEntryFacts.swift
//  german-ai-flashcards
//
//  A journal entry as the shared code reads it: the fields `JournalEntry` stores, decoded, and
//  what they mean (kind, level, the title a row shows, word count, whether the check is stale).
//  `JournalEntry` (the SwiftData model) adopts it, and so does Android's `JournalEntryRecord`, so
//  the rows, the check and the editor's header run on either. Foundation only (DieKarteiCore).
//

import Foundation

protocol JournalEntryFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var updatedAt: Date { get }
    /// Local midnight of the day the entry belongs to.
    var day: Date { get }
    /// A `JournalKind` raw value.
    var kindRaw: String { get }
    var title: String { get }
    var text: String { get }
    /// A `CEFRLevel` raw value.
    var levelRaw: String { get }
    var promptID: String? { get }
    var promptDE: String? { get }
    var promptEN: String? { get }
    /// A `JournalPromptSource` raw value.
    var promptSourceRaw: String? { get }
    /// A `GrammarFocus` raw value.
    var promptFocusRaw: String? { get }
    var targetMin: Int { get }
    var targetMax: Int { get }
    var inkHeight: Int { get }
    var inkStrokeCount: Int { get }
    var checkedAt: Date? { get }
    var checkedModelID: String? { get }
    var checkedTextHash: String? { get }
    var sharedWithCoachAt: Date? { get }
    var creditedWords: Int { get }
    /// The stored check, decoded.
    var check: WritingCheck? { get }
    /// True when a check is stored (even one this build can't read).
    var hasCheck: Bool { get }
    var lookups: [JournalLookup] { get }
}

extension JournalEntryFacts {
    var kind: JournalKind { JournalKind(rawValue: kindRaw) ?? .tagebuch }

    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }

    var promptSource: JournalPromptSource? { promptSourceRaw.flatMap(JournalPromptSource.init(rawValue:)) }

    var promptFocus: GrammarFocus? { promptFocusRaw.flatMap(GrammarFocus.init(rawValue:)) }

    var hasPrompt: Bool { !(promptDE ?? "").isEmpty }
    var hasTarget: Bool { targetMax > 0 }
    var hasInk: Bool { inkHeight > 0 && inkStrokeCount > 0 }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var wordCount: Int { WritingSentences.wordCount(text) }

    /// The first line of the text, for a row with no title.
    var firstLine: String {
        text.split(whereSeparator: \.isNewline).first.map {
            String($0).trimmingCharacters(in: .whitespaces)
        } ?? ""
    }

    /// The title, else the prompt, else the first line, else the date.
    var displayTitle: String {
        if !trimmedTitle.isEmpty { return trimmedTitle }
        if let promptDE, !promptDE.isEmpty { return promptDE }
        if !firstLine.isEmpty { return firstLine }
        return day.formatted(date: .abbreviated, time: .omitted)
    }

    /// "Mo., 21. Sept." in the device's locale.
    var dateLine: String {
        day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    var isEmpty: Bool {
        trimmedTitle.isEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasInk
    }

    /// True when the text has changed since the last check.
    var checkIsStale: Bool {
        guard let checkedTextHash else { return false }
        return checkedTextHash != WritingCheck.hash(of: text)
    }
}

/// The Schreiben room's rules over a set of entries, shared by both apps' lists.
enum JournalEntries {
    /// The day credit: words an entry gained since it was last credited go to today's study day.
    /// A handful of words is not a session, so nothing under `minimumDelta` is counted; the
    /// high-water mark means a reopened entry credits only what was added.
    static let minimumDelta = 10

    /// Words to credit now, or nil when the gain is under `minimumDelta`.
    static func wordsToCredit(_ entry: some JournalEntryFacts) -> Int? {
        let delta = entry.wordCount - entry.creditedWords
        return delta >= minimumDelta ? delta : nil
    }

    /// Today's Tagebuch page, the newest if there are several.
    static func todayTagebuch<E: JournalEntryFacts>(in entries: [E], now: Date = .now,
                                                    calendar: Calendar = .current) -> E? {
        let start = calendar.startOfDay(for: now)
        return entries.filter { $0.day == start && $0.kindRaw == JournalKind.tagebuch.rawValue }
            .max { $0.updatedAt < $1.updatedAt }
    }

    /// The Today plan's Schreiben input (`TodaySnapshot.WritingInfo`): whether a page was written
    /// today, the days since the newest entry, and today's Tagebuch prompt from the bank.
    static func writingInfo<E: JournalEntryFacts>(_ entries: [E], level: CEFRLevel, dayIndex: Int, now: Date = .now,
                                                  calendar: Calendar = .current) -> TodaySnapshot.WritingInfo {
        let today = calendar.startOfDay(for: now)
        let wroteToday = entries.contains { $0.day == today }
        let days = entries.map(\.day).max().map { calendar.dateComponents([.day], from: $0, to: today).day ?? 0 }
        let prompt = WritingPromptBank.daily(level: level, kind: .tagebuch, dayIndex: dayIndex)?.de
        return .init(wroteToday: wroteToday, daysSinceLastEntry: days, prompt: prompt)
    }

    /// The prompt frozen on a page: its bank id and English when the bank has it.
    struct FrozenPrompt {
        var id: String?
        var de: String
        var en: String?
        var source: JournalPromptSource
        var focus: GrammarFocus?
    }

    /// The Today plan's "write a few lines" puts the day's bank prompt on today's page, from the
    /// coach, when the page is still blank and has none (`JournalTodayWriteView`).
    static func todayPrompt(_ prompt: String?, for page: some JournalEntryFacts) -> FrozenPrompt? {
        guard let prompt, page.isEmpty, !page.hasPrompt else { return nil }
        let bank = WritingPromptBank.all.first { $0.de == prompt }
        return FrozenPrompt(id: bank?.id, de: prompt, en: bank?.en, source: .coach, focus: bank?.grammarFocus)
    }

    /// The timeline's filter.
    enum Filter: String, CaseIterable, Identifiable {
        case all, tagebuch, aufsatz
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: "Alle"
            case .tagebuch: "Tagebuch"
            case .aufsatz: "Aufsatz"
            }
        }

        func includes(_ entry: some JournalEntryFacts) -> Bool {
            switch self {
            case .all: true
            case .tagebuch: entry.kind == .tagebuch
            case .aufsatz: entry.kind == .aufsatz
            }
        }
    }

    /// (month label, entries), newest month first, in the order `entries` comes in.
    static func months<E: JournalEntryFacts>(_ entries: [E], calendar: Calendar = .current) -> [(label: String, entries: [E])] {
        var order: [DateComponents] = []
        var groups: [DateComponents: [E]] = [:]
        for entry in entries {
            let key = calendar.dateComponents([.year, .month], from: entry.day)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(entry)
        }
        return order.map { key in
            let date = calendar.date(from: key) ?? .now
            return (label: date.formatted(.dateTime.month(.wide).year()), entries: groups[key] ?? [])
        }
    }
}
