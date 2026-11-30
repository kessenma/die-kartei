//
//  JournalEntryRecord+Facts.swift
//  german-ai-flashcards
//
//  The Schreiben side of the journal record (Records/JournalRecords.swift, which the sync engine
//  builds on its own and so can't name Schreiben types): a record read through
//  `JournalEntryFacts`, and its check and looked-up words written as `JournalEntry`'s setters
//  write them (a default `JSONEncoder`, carried as the parsed JSON the codec writes). Android keeps
//  its journal this way; its rows, the check and the editor read it as iOS reads `JournalEntry`.
//  Foundation only.
//

import Foundation

@MainActor
extension JournalEntryRecord {
    /// A new entry at `level`, as `JournalEntry(kind:day:level:)` starts one.
    init(kind: JournalKind, level: CEFRLevel, day: Date = .now, calendar: Calendar = .current, now: Date = Date()) {
        self.init(kindRaw: kind.rawValue, levelRaw: level.rawValue,
                  dayKey: SyncDayKey.key(for: calendar.startOfDay(for: day), calendar: calendar), now: now)
    }

    /// A new essay with its prompt frozen on it (`JournalEntryStore.makeEssay`).
    static func essay(de: String, en: String?, promptID: String?, source: JournalPromptSource,
                      focus: GrammarFocus?, target: ClosedRange<Int>?, level: CEFRLevel) -> JournalEntryRecord {
        var entry = JournalEntryRecord(kind: .aufsatz, level: level)
        entry.promptID = promptID
        entry.promptDE = de
        entry.promptEN = en
        entry.promptSourceRaw = source.rawValue
        entry.promptFocusRaw = focus?.rawValue
        if let target {
            entry.targetMin = target.lowerBound
            entry.targetMax = target.upperBound
        }
        return entry
    }

    /// `JournalEntry.check`'s setter.
    mutating func setCheck(_ check: WritingCheck?) {
        checkJSON = check.flatMap { Self.encoded($0) }
    }

    /// `JournalEntry.lookups`' setter: nil when empty.
    mutating func setLookups(_ lookups: [JournalLookup]) {
        lookupsJSON = lookups.isEmpty ? nil : Self.encoded(lookups)
    }

    /// A finished check, as `WritingCheckRunner.run(entry:tutor:in:)` writes it onto the row.
    mutating func record(_ check: WritingCheck, checkedText: String, now: Date = Date()) {
        setCheck(check)
        checkedAt = check.checkedAt
        checkedModelID = check.modelID
        checkedTextHash = WritingCheck.hash(of: checkedText)
        updatedAt = now
    }

    mutating func touch(_ now: Date = Date()) { updatedAt = now }

    static func encoded<T: Encodable>(_ value: T) -> SyncJSON? {
        (try? JSONEncoder().encode(value)).flatMap { try? SyncJSON(data: $0) }
    }

    /// The inverse of `encoded`, and of the codec's base64 fallback for data that wasn't JSON.
    static func decoded<T: Decodable>(_ type: T.Type, _ json: SyncJSON?) -> T? {
        guard let json else { return nil }
        if let s = json.stringValue, s.hasPrefix("base64:") {
            return Data(base64Encoded: String(s.dropFirst(7))).flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        return try? JSONDecoder().decode(type, from: json.canonicalData)
    }
}

extension JournalEntryRecord: JournalEntryFacts {
    var day: Date { SyncDayKey.dayStart(for: dayKey) ?? Calendar.current.startOfDay(for: createdAt) }
    var check: WritingCheck? { Self.decoded(WritingCheck.self, checkJSON) }
    var hasCheck: Bool { checkJSON != nil }
    var lookups: [JournalLookup] { Self.decoded([JournalLookup].self, lookupsJSON) ?? [] }
}
