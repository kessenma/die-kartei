import Foundation
import Testing
@testable import DieKarteiCore

/// Lautpaare's pure core (Lautpaare.swift): the round planner (weakest contrasts first, no pair
/// twice running), the voice plan (never the same voice twice running), a round's answers as
/// `HoerenItem`s, the stats per contrast, and how a lautpaare round reads to the shared Hören
/// stats and to a build that doesn't know the kind.
@MainActor
@Suite struct LautpaareTests {

    nonisolated static func word(_ t: String, _ e: String) -> LautpaareWord {
        LautpaareWord(text: t, english: e, pos: "noun", source: "wiktionary")
    }

    /// Four contrasts, 2–4 pairs each.
    static let content: LautpaareContent = {
        let contrasts = ["lang-kurz", "u-ue", "ch-sch", "e-er"].map {
            LautpaareContrast(id: $0, label: $0, english: $0, tip: "tip")
        }
        func p(_ c: String, _ a: String, _ b: String) -> LautpaarePair {
            LautpaarePair(id: "\(a)-\(b)".lowercased(), contrast: c, a: word(a, a.lowercased()), b: word(b, b.lowercased()))
        }
        return LautpaareContent(version: 1, contrasts: contrasts, pairs: [
            p("lang-kurz", "Staat", "Stadt"), p("lang-kurz", "Miete", "Mitte"), p("lang-kurz", "Beet", "Bett"),
            p("lang-kurz", "Ofen", "offen"),
            p("u-ue", "drucken", "drücken"), p("u-ue", "Kuchen", "Küchen"), p("u-ue", "wurde", "würde"),
            p("ch-sch", "Kirche", "Kirsche"), p("ch-sch", "Buch", "Busch"),
            p("e-er", "bitte", "bitter"), p("e-er", "Wette", "Wetter"), p("e-er", "Lage", "Lager"),
        ])
    }()

    static func stat(_ id: String, _ right: Int, of asked: Int, rounds: Int = 3) -> LautpaareContrastStat {
        LautpaareContrastStat(id: id, asked: asked, right: right, rounds: rounds)
    }

    // MARK: Content

    @Test func theTestContentHasNoProblems() {
        #expect(Self.content.problems().isEmpty)
        var broken = Self.content
        broken.pairs.append(LautpaarePair(id: "staat-stadt", contrast: "nope", a: Self.word("X", ""), b: Self.word("X", "x")))
        let found = broken.problems()
        #expect(found.contains { $0.contains("duplicate pair") })
        #expect(found.contains { $0.contains("unknown contrast") })
        #expect(found.contains { $0.contains("the same word twice") })
        #expect(found.contains { $0.contains("no English") })
    }

    // MARK: Voices

    @Test func neverTheSameVoiceTwiceRunning() {
        for seed in 1...30 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let voices = ["anna", "markus", "petra"]
            let plan = LautpaareVoicePlan.sequence(count: 20, voices: voices, rng: &rng)
            #expect(plan.count == 20)
            for i in 1..<plan.count { #expect(plan[i] != plan[i - 1]) }
            // Every voice takes its turn: each used 6 or 7 times in 20.
            for v in voices {
                let n = plan.filter { $0 == v }.count
                #expect(n == 6 || n == 7)
            }
        }
        var rng = SeededGenerator(seed: 3)
        let two = LautpaareVoicePlan.sequence(count: 9, voices: ["a", "b"], rng: &rng)
        for i in 1..<two.count { #expect(two[i] != two[i - 1]) }
    }

    @Test func oneVoiceOrNone() {
        var rng = SeededGenerator(seed: 1)
        #expect(LautpaareVoicePlan.sequence(count: 4, voices: ["anna", "anna"], rng: &rng) == ["anna", "anna", "anna", "anna"])
        #expect(LautpaareVoicePlan.sequence(count: 3, voices: [], rng: &rng) == [nil, nil, nil])
        #expect(LautpaareVoicePlan.sequence(count: 0, voices: ["a"], rng: &rng).isEmpty)
    }

    // MARK: Planner

    @Test func aFirstRoundTouchesEveryContrastAndNeverRepeatsAPairRunning() {
        for seed in 1...40 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let items = LautpaarePlanner.round(content: Self.content, count: 20, voices: ["a", "b", "c"], rng: &rng)
            #expect(items.count == 20)
            #expect(Set(items.map(\.contrastID)) == Set(Self.content.contrasts.map(\.id)))
            #expect(items.map(\.id) == Array(0..<20))
            for i in 1..<items.count {
                #expect(items[i].pairID != items[i - 1].pairID, "seed \(seed) at \(i)")
                #expect(items[i].voice != items[i - 1].voice)
            }
            for item in items {
                #expect(Self.content.pair(item.pairID)?.contrast == item.contrastID)
                #expect(item.target == 0 || item.target == 1)
            }
        }
    }

    @Test func theSameSeedGivesTheSameRound() {
        var a = SeededGenerator(seed: 9), b = SeededGenerator(seed: 9)
        let one = LautpaarePlanner.round(content: Self.content, count: 20, voices: ["x", "y"], rng: &a)
        let two = LautpaarePlanner.round(content: Self.content, count: 20, voices: ["x", "y"], rng: &b)
        #expect(one == two)
    }

    @Test func theWeakestContrastsComeFirstAndGetMore() {
        let stats = [
            "lang-kurz": Self.stat("lang-kurz", 19, of: 20),
            "u-ue": Self.stat("u-ue", 6, of: 12),
            "ch-sch": Self.stat("ch-sch", 10, of: 10),
            "e-er": Self.stat("e-er", 8, of: 12),
        ]
        #expect(LautpaareStats.weakestFirst(content: Self.content, stats: stats).map(\.id) == ["u-ue", "e-er", "lang-kurz", "ch-sch"])
        #expect(LautpaareStats.focus(content: Self.content, stats: stats).map(\.id) == ["u-ue", "e-er"])
        for seed in 1...20 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let items = LautpaarePlanner.round(content: Self.content, stats: stats, count: 20, rng: &rng)
            let focusCount = items.filter { ["u-ue", "e-er"].contains($0.contrastID) }.count
            // The focus items lead the round (a swap to break a pair repeat may move one by a place).
            let head = items.prefix(focusCount - 1)
            #expect(head.allSatisfy { ["u-ue", "e-er"].contains($0.contrastID) }, "seed \(seed)")
            let n = Dictionary(grouping: items, by: \.contrastID).mapValues(\.count)
            #expect((n["u-ue"] ?? 0) > (n["lang-kurz"] ?? 0))
            #expect((n["ch-sch"] ?? 0) >= 1)
        }
    }

    @Test func allocationRespectsTheCapsAndAFewItems() {
        let order = LautpaareStats.weakestFirst(content: Self.content, stats: [:])
        let share = LautpaarePlanner.allocate(count: 100, order: order, content: Self.content, stats: [:])
        // Twice each pair at most: 8 + 6 + 4 + 6.
        #expect(share == ["lang-kurz": 8, "u-ue": 6, "ch-sch": 4, "e-er": 6])
        let few = LautpaarePlanner.allocate(count: 2, order: order, content: Self.content, stats: [:])
        #expect(few.values.reduce(0, +) == 2)
        var rng = SeededGenerator(seed: 4)
        #expect(LautpaarePlanner.round(content: Self.content, count: 100, rng: &rng).count == 24)
    }

    @Test func aRepeatedPairPlaysItsOtherWordNext() {
        var rng = SeededGenerator(seed: 2)
        let items = LautpaarePlanner.items(for: "ch-sch", count: 4, content: Self.content, pairStats: [:], rng: &rng)
        #expect(items.count == 4)
        let byPair = Dictionary(grouping: items, by: \.pairID)
        for (_, list) in byPair { #expect(Set(list.map(\.target)) == [0, 1]) }
    }

    @Test func weakerPairsFirstWithinAContrast() {
        var rng = SeededGenerator(seed: 5)
        let pairStats = ["wette-wetter": LautpaareTally(asked: 6, right: 1), "bitte-bitter": LautpaareTally(asked: 6, right: 6)]
        let items = LautpaarePlanner.items(for: "e-er", count: 3, content: Self.content, pairStats: pairStats, rng: &rng)
        // Weakest (wette) first, the unheard one (lage, ½) next, the strong one last.
        #expect(items.map(\.pairID) == ["wette-wetter", "lage-lager", "bitte-bitter"])
    }

    @Test func spreadPairsBreaksRepeats() {
        func item(_ p: String) -> LautpaareItem { LautpaareItem(id: 0, pairID: p, contrastID: "c", target: 0, voice: nil) }
        let spread = LautpaarePlanner.spreadPairs(["a", "a", "b", "c", "c", "d"].map(item)).map(\.pairID)
        for i in 1..<spread.count { #expect(spread[i] != spread[i - 1]) }
        #expect(spread.sorted() == ["a", "a", "b", "c", "c", "d"])
        // Nothing to swap with: left as it is.
        #expect(LautpaarePlanner.spreadPairs(["a", "a", "a"].map(item)).map(\.pairID) == ["a", "a", "a"])
    }

    // MARK: A round

    @Test func answersBecomeHoerenItems() {
        let items = [LautpaareItem(id: 0, pairID: "staat-stadt", contrastID: "lang-kurz", target: 1, voice: "anna"),
                     LautpaareItem(id: 1, pairID: "kirche-kirsche", contrastID: "ch-sch", target: 0, voice: "markus")]
        var round = LautpaareRound(items: items)
        #expect(!round.isAnswered && round.current?.id == 0)
        let first = round.answer(choice: 0, replays: 2, content: Self.content)
        #expect(first?.expected == "Stadt" && first?.typed == "Staat" && first?.correct == false)
        #expect(first?.voice == "anna" && first?.replays == 2)
        #expect(first?.soundPair == "staat-stadt" && first?.soundContrast == "lang-kurz")
        // A second tap on the same item changes nothing.
        #expect(round.answer(choice: 1, replays: 0, content: Self.content) == nil)
        #expect(round.answers.count == 1 && round.isAnswered)
        round.advance()
        round.advance()   // no answer yet: stays
        #expect(round.index == 1)
        round.answer(choice: 0, replays: 0, content: Self.content)
        round.advance()
        #expect(round.isFinished && round.current == nil)
        #expect(round.right == 1 && round.firstPass == 1 && round.replays == 2)
    }

    // MARK: Stats

    @Test func statsPerContrastFromRounds() {
        func item(_ c: String, _ p: String, _ ok: Bool) -> HoerenItem {
            var i = HoerenItem(id: 0, expected: "x", spoken: "x")
            i.correct = ok
            i.soundContrast = c
            i.soundPair = p
            return i
        }
        let d1 = Date(timeIntervalSinceReferenceDate: 800_000_000), d2 = d1.addingTimeInterval(86_400)
        let other = HoerenItem(id: 9, expected: "24", spoken: "vierundzwanzig")
        let rounds = [(date: d1, items: [item("u-ue", "a", true), item("u-ue", "a", false), item("ch-sch", "b", true), other]),
                      (date: d2, items: [item("u-ue", "c", true)])]
        let stats = LautpaareStats.contrasts(rounds)
        #expect(stats["u-ue"]?.asked == 3 && stats["u-ue"]?.right == 2 && stats["u-ue"]?.rounds == 2)
        #expect(stats["u-ue"]?.percent == 67 && stats["u-ue"]?.lastSeen == d2)
        #expect(stats["ch-sch"]?.rounds == 1 && stats["ch-sch"]?.percent == 100)
        #expect(stats.count == 2)
        let pairs = LautpaareStats.pairs(rounds)
        #expect(pairs["a"] == LautpaareTally(asked: 2, right: 1))
        // No history: no focus, and an unheard contrast scores ½.
        #expect(LautpaareStats.focus(content: Self.content, stats: [:]).isEmpty)
        #expect(LautpaareContrastStat(id: "x").score == 0.5 && LautpaareContrastStat(id: "x").percent == nil)
    }

    // MARK: Storage and older builds

    @Test func soundFieldsAreLeftOutWhenNil() throws {
        let plain = HoerenItem(id: 1, expected: "7", spoken: "sieben")
        let json = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!json.contains("sound"))
        var item = plain
        item.soundPair = "staat-stadt"
        item.soundContrast = "lang-kurz"
        let back = try JSONDecoder().decode(HoerenItem.self, from: JSONEncoder().encode(item))
        #expect(back == item)
    }

    @Test func aLautpaareRoundInTheSharedStatsAndRows() {
        var items: [HoerenItem] = []
        for i in 0..<4 {
            var it = HoerenItem(id: i, expected: "Stadt", spoken: "Stadt")
            it.typed = i == 0 ? "Staat" : "Stadt"
            it.correct = i != 0
            it.soundPair = "staat-stadt"
            it.soundContrast = "lang-kurz"
            items.append(it)
        }
        var round = HoerenRoundRecord(kind: .lautpaare, date: Date())
        round.askedCount = 4
        round.correctCount = 3
        round.firstPassCount = 3
        round.setItems(items)
        #expect(round.kind == .lautpaare)
        #expect(round.rowTitle == "Lautpaare")
        #expect(round.summaryLine == "3/4 right")
        let stats = HoerenStats(rounds: [round])
        #expect(stats.lautpaareAsked == 4 && stats.lautpaareRight == 3 && !stats.isEmpty)
        #expect(stats.diktatWords == 0 && stats.kinds.isEmpty)
        #expect(LautpaareStats.contrasts([(date: round.date, items: round.items)])["lang-kurz"]?.asked == 4)
    }

    /// What a build from before the kind sees: a kind it can't name reads as nil, the row falls
    /// back to „Hören“, and the stats skip it.
    @Test func aKindABuildDoesNotKnowStaysHarmless() {
        var round = HoerenRoundRecord(kindRaw: "spaeterNeu", date: Date())
        round.askedCount = 20
        round.correctCount = 17
        round.firstPassCount = 17
        #expect(round.kind == nil)
        #expect(round.rowTitle == "Hören")
        #expect(round.summaryLine == "17/20 right")
        #expect(HoerenStats(rounds: [round]).isEmpty)
    }
}
