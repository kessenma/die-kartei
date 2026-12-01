//
//  KasusRoundRecord+Facts.swift
//  german-ai-flashcards
//
//  The Kasus side of `KasusRoundRecord` (Records/KasusRecords.swift, which the sync engine
//  builds on its own and so can't name Kasus types): a finished round as a record, and the
//  record read through `KasusRoundFacts`. Android stores its rounds this way; the progress,
//  path and Verwechslungs-Paare read them as they read iOS's `KasusRound`. Foundation only.
//

import Foundation

extension KasusRoundRecord {
    /// A finished round, as iOS's `KasusService.round(for:date:)` stores it: the same counts, the
    /// same answers (`KasusService.roundItems`) and per-case tally, its id as `roundKey`.
    init(result: KasusRoundResult, date: Date = Date()) {
        self.init(date: date, storyID: result.storyID, unitRaw: result.topic.key, stepRaw: result.step.rawValue,
                  roundKey: result.id.uuidString)
        hintLevelRaw = result.hintLevel?.rawValue ?? ""
        askedCount = result.askedCount
        firstTryCount = result.firstTryCount
        durationSeconds = result.durationSeconds
        let tally = Dictionary(uniqueKeysWithValues: result.perCase.map { ($0.key.rawValue, $0.value) })
        perCaseJSON = (try? JSONEncoder().encode(tally)).flatMap { try? SyncJSON(data: $0) }
        let items = KasusService.roundItems(for: result)
        itemsJSON = items.isEmpty ? nil : (try? JSONEncoder().encode(items)).flatMap { try? SyncJSON(data: $0) }
        feedbackModeRaw = result.feedbackMode?.rawValue ?? ""
        markCaseRaw = result.markCase?.rawValue ?? ""
        wrongCount = result.wrongCount
        revealedAnswers = result.revealedAnswers
    }

    /// Lösung zeigen after the round was recorded, as iOS's `KasusRound.applyAnswersShown()`.
    mutating func applyAnswersShown() {
        let shown = itemsWithAnswersShown
        revealedAnswers = true
        itemsJSON = shown.isEmpty ? nil : (try? JSONEncoder().encode(shown)).flatMap { try? SyncJSON(data: $0) }
    }
}

/// Android's rounds feed the same progress, path and Verwechslungs-Paare as iOS's `KasusRound`.
extension KasusRoundRecord: KasusRoundFacts {
    /// Android has no DEBUG record check, so every stored round happened.
    var countsAsStudy: Bool { true }

    var items: [KasusRoundItem] {
        guard let itemsJSON else { return [] }
        return (try? JSONDecoder().decode([KasusRoundItem].self, from: itemsJSON.canonicalData)) ?? []
    }

    var perCase: [GrammarCase: KasusCaseTally] {
        perCaseTally(stored: perCaseJSON.flatMap { try? JSONDecoder().decode([String: KasusCaseTally].self, from: $0.canonicalData) })
    }
}
