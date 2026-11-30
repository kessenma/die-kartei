//
//  HoerenCheck+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of `HoerenCheck` (HoerenCheck.swift, shared): the last check and whether one is due,
//  read from the stored `HoerenRound`s. Android reads its records (`HoerenHistory`).
//

import Foundation
import SwiftData

extension HoerenCheck {
    /// The newest check round's date, if any.
    @MainActor
    static func lastCheck(in context: ModelContext) -> Date? {
        let prefix = tag + ":"
        var d = FetchDescriptor<HoerenRound>(predicate: #Predicate { $0.sourceRaw.starts(with: prefix) },
                                             sortBy: [SortDescriptor(\.date, order: .reverse)])
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first?.date
    }

    /// Due for someone who uses Hören: never checked, or four weeks since the last check.
    @MainActor
    static func isDue(in context: ModelContext, now: Date = .now) -> Bool {
        let anyRound = ((try? context.fetchCount(FetchDescriptor<HoerenRound>())) ?? 0) > 0
        guard anyRound else { return false }
        return isDue(hasAnyRound: anyRound, lastCheck: lastCheck(in: context), now: now)
    }
}
