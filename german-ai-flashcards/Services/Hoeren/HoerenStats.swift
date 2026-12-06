//
//  HoerenStats.swift
//  german-ai-flashcards
//
//  The Hören stats (Hören ▸ Statistik): what the ear does well and where it slips, folded from the
//  stored rounds. Moved out of HoerenScoringService.swift so Android's records feed the same
//  screen. Foundation only (DieKarteiCore).
//

import Foundation

/// Numbers for the stats screen, computed from the stored rounds (iOS's `HoerenRound`s or
/// Android's records, through `HoerenRoundFacts`).
@MainActor
struct HoerenStats {
    struct KindLine: Identifiable {
        let kind: HoerenNumberKind
        let asked: Int
        let right: Int
        let firstPass: Int
        var id: String { kind.rawValue }
    }

    struct ConfusionPair: Identifiable, Hashable {
        let expected: String
        let typed: String
        let confusion: HoerenConfusion
        let count: Int
        var id: String { expected + "→" + typed }
    }

    var kinds: [KindLine] = []
    var bareRight = 0, bareAsked = 0
    var carrierRight = 0, carrierAsked = 0
    var confusions: [HoerenConfusion: Int] = [:]
    var pairs: [ConfusionPair] = []
    var diktatWords = 0, diktatRight = 0
    var diktatMisses: [DiktatClass: Int] = [:]
    var endingByFocus: [GrammarFocus: Int] = [:]
    var gistRounds = 0
    /// Lautpaare: items heard and picked right (the per-contrast numbers are `LautpaareStats`).
    var lautpaareAsked = 0, lautpaareRight = 0
    var predictionsMade = 0, predictionsHit = 0
    /// Per level: numbers right / asked, and Diktat words right / words (the listening profile).
    var numbersByLevel: [String: (right: Int, asked: Int)] = [:]
    var wordsByLevel: [String: (right: Int, total: Int)] = [:]
    /// Diktat ▸ Wörter: words from the learner's decks, right / dictated („Aus deinen Decks“).
    var deckWords = 0, deckRight = 0
    /// Verstanden?: sentences read aloud after a Diktat, their words, and the words understood.
    var readAloudSentences = 0, readAloudWords = 0, readAloudUnderstood = 0
    /// Hör-Checks, newest first: the day and each part's share right.
    var checks: [(date: Date, numbers: Double?, words: Double?)] = []

    init(rounds: [any HoerenRoundFacts]) {
        var byKind: [HoerenNumberKind: (asked: Int, right: Int, first: Int)] = [:]
        var pairCounts: [String: (String, String, HoerenConfusion, Int)] = [:]
        var checkDays: [Date: (n: (Int, Int), w: (Int, Int))] = [:]
        for round in rounds {
            let isCheck = round.isCheck
            let day = Calendar.current.startOfDay(for: round.date)
            switch round.kind {
            case .zahlen:
                var line = numbersByLevel[round.levelRaw] ?? (0, 0)
                line.right += round.correctCount
                line.asked += round.askedCount
                numbersByLevel[round.levelRaw] = line
                if isCheck { checkDays[day, default: ((0, 0), (0, 0))].n.0 += round.correctCount; checkDays[day, default: ((0, 0), (0, 0))].n.1 += round.askedCount }
            case .diktat:
                let results = round.items.compactMap(\.diktat)
                let right = results.reduce(0) { $0 + $1.rightCount }, total = results.reduce(0) { $0 + $1.referenceCount }
                // A deck's words (Diktat ▸ Wörter) have no level: they count in the totals below
                // and on their own line, not in the listening profile per level.
                if DiktatWordSource.isDeckRound(round.sourceRaw) {
                    deckRight += right
                    deckWords += total
                } else {
                    var line = wordsByLevel[round.levelRaw] ?? (0, 0)
                    line.right += right
                    line.total += total
                    wordsByLevel[round.levelRaw] = line
                }
                if isCheck { checkDays[day, default: ((0, 0), (0, 0))].w.0 += right; checkDays[day, default: ((0, 0), (0, 0))].w.1 += total }
            default: break
            }
            switch round.kind {
            case .zahlen:
                let carrier = round.modeRaw == HoerenNumberMode.carrier.rawValue
                for item in round.items {
                    guard let kind = item.numberKind else { continue }
                    var line = byKind[kind] ?? (0, 0, 0)
                    line.asked += 1
                    if item.correct { line.right += 1 }
                    if item.firstPass { line.first += 1 }
                    byKind[kind] = line
                    if carrier { carrierAsked += 1; if item.correct { carrierRight += 1 } }
                    else { bareAsked += 1; if item.correct { bareRight += 1 } }
                    if !item.correct, let c = item.confusion {
                        confusions[c, default: 0] += 1
                        if c != .other {
                            let key = item.expected + "→" + item.typed
                            let prev = pairCounts[key]?.3 ?? 0
                            pairCounts[key] = (item.expected, item.typed, c, prev + 1)
                        }
                    }
                }
            case .diktat:
                for read in round.items.compactMap(\.readAloud) {
                    readAloudSentences += 1
                    readAloudWords += read.words
                    readAloudUnderstood += read.understood
                }
                for result in round.items.compactMap(\.diktat) {
                    diktatWords += result.referenceCount
                    diktatRight += result.rightCount
                    for token in result.tokens where token.reference != nil && token.cls != .right {
                        diktatMisses[token.cls, default: 0] += 1
                        if token.cls == .ending, let f = token.focus { endingByFocus[f, default: 0] += 1 }
                    }
                }
            case .gist:
                gistRounds += 1
                for item in round.items {
                    predictionsMade += item.predictions?.count ?? 0
                    predictionsHit += item.predictionHits?.count ?? 0
                }
            case .lautpaare:
                lautpaareAsked += round.askedCount
                lautpaareRight += round.correctCount
            case nil:
                break
            }
        }
        checks = checkDays.sorted { $0.key > $1.key }.map { day, v in
            (date: day,
             numbers: v.n.1 > 0 ? Double(v.n.0) / Double(v.n.1) : nil,
             words: v.w.1 > 0 ? Double(v.w.0) / Double(v.w.1) : nil)
        }
        kinds = HoerenNumberKind.allCases.compactMap { k in
            byKind[k].map { KindLine(kind: k, asked: $0.asked, right: $0.right, firstPass: $0.first) }
        }
        pairs = pairCounts.values
            .map { ConfusionPair(expected: $0.0, typed: $0.1, confusion: $0.2, count: $0.3) }
            .sorted { $0.count > $1.count }
            .prefix(8).map { $0 }
    }

    var isEmpty: Bool { kinds.isEmpty && diktatWords == 0 && gistRounds == 0 && lautpaareAsked == 0 }

    /// A count kept in halves (teilweise = ½) as text: 5 → "2½".
    nonisolated static func halfString(_ halves: Int) -> String {
        let whole = halves / 2
        return halves % 2 == 0 ? "\(whole)" : (whole == 0 ? "½" : "\(whole)½")
    }
}
