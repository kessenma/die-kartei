//
//  Lautpaare.swift
//  german-ai-flashcards
//
//  Lautpaare · Sound pairs (docs/ON_DEVICE_AI.md ▸ 4): hear one word in one German voice, pick
//  which of two it was. The pairs are authored and bundled (`Resources/lautpaare.json`, built by
//  training/scripts/lautpaare_build.py from the pairs that passed the Mac voice check); nothing
//  here generates content. This file is the pure part, shared with Android through DieKarteiCore:
//  the content's shape and its checks, which items a round asks (weakest contrasts first), which
//  voice reads each item (never the same twice running), a round's answers as `HoerenItem`s, and
//  the stats per contrast folded back out of them.
//
//  Foundation only.
//

import Foundation

// MARK: - Content

/// The bundled pairs, grouped by contrast.
nonisolated struct LautpaareContent: Codable, Sendable, Equatable {
    var version: Int
    var contrasts: [LautpaareContrast]
    var pairs: [LautpaarePair]

    static let resourceName = "lautpaare"

    /// The bundled file, read once. Empty when it is missing or unreadable (the row then says so).
    static let bundled: LautpaareContent = {
        guard let url = AppResources.url(resourceName, "json"),
              let data = try? Data(contentsOf: url),
              let content = try? JSONDecoder().decode(LautpaareContent.self, from: data)
        else { return LautpaareContent(version: 0, contrasts: [], pairs: []) }
        return content
    }()

    func contrast(_ id: String) -> LautpaareContrast? { contrasts.first { $0.id == id } }
    func pair(_ id: String) -> LautpaarePair? { pairs.first { $0.id == id } }
    func pairs(in contrast: String) -> [LautpaarePair] { pairs.filter { $0.contrast == contrast } }

    /// Contrasts that have at least one pair, in the file's order.
    var activeContrasts: [LautpaareContrast] {
        contrasts.filter { c in pairs.contains { $0.contrast == c.id } }
    }

    /// What is wrong with the content, for the tests and the content check: duplicate ids, a pair
    /// whose contrast is unknown, two words that are the same, empty words or glosses, a word on
    /// both sides of two pairs of one contrast, a contrast with no pairs, a word without a source.
    func problems() -> [String] {
        var found: [String] = []
        var seen = Set<String>()
        for c in contrasts {
            if !seen.insert("c:" + c.id).inserted { found.append("duplicate contrast \(c.id)") }
            if c.label.isEmpty || c.english.isEmpty { found.append("contrast \(c.id) has no label") }
            if pairs(in: c.id).isEmpty { found.append("contrast \(c.id) has no pairs") }
        }
        for p in pairs {
            if !seen.insert("p:" + p.id).inserted { found.append("duplicate pair \(p.id)") }
            if contrast(p.contrast) == nil { found.append("pair \(p.id): unknown contrast \(p.contrast)") }
            if p.a.text == p.b.text { found.append("pair \(p.id): the same word twice") }
            for w in p.words {
                if w.text.trimmingCharacters(in: .whitespaces).isEmpty { found.append("pair \(p.id): an empty word") }
                if w.english.trimmingCharacters(in: .whitespaces).isEmpty { found.append("pair \(p.id): \(w.text) has no English") }
                if w.source.isEmpty { found.append("pair \(p.id): \(w.text) has no source") }
                if w.text.contains(" ") { found.append("pair \(p.id): \(w.text) is not one word") }
            }
        }
        return found
    }
}

/// One contrast, e.g. „ü / u“.
nonisolated struct LautpaareContrast: Codable, Sendable, Hashable, Identifiable {
    var id: String
    /// As the app shows it: „lang / kurz“, „ü / u“, „Umlaut-Plural“.
    var label: String
    var english: String
    /// One short line on how to hear (and say) it.
    var tip: String
}

/// One word of a pair.
nonisolated struct LautpaareWord: Codable, Sendable, Hashable {
    var text: String
    var english: String
    /// noun, verb, adjective, adverb, pronoun, preposition, conjunction, article, determiner, numeral.
    var pos: String
    var article: String? = nil
    /// The dictionary form when `text` is an inflected one (Hüte → Hut).
    var lemma: String? = nil
    /// What form it is (plural, past, Konjunktiv II, comparative).
    var form: String? = nil
    /// The lowest Goethe list (A1, A2, B1) with the word or its lemma, nil if none.
    var goethe: String? = nil
    /// Where the word is attested: `goethe-a1`…, `wiktionary` (the bundled db), or `closed-class`
    /// (function words neither list carries: wen, ihn, den, vier, diese).
    var source: String
}

/// Two words that differ by one contrast.
nonisolated struct LautpaarePair: Codable, Sendable, Hashable, Identifiable {
    var id: String
    var contrast: String
    var a: LautpaareWord
    var b: LautpaareWord
    /// The Mac voice check: German macOS voices it ran in, and in how many the two words came
    /// apart (training/lautpaare/VOICE_CHECK.md). Not the iOS voices.
    var macVoices: Int? = nil
    var macVoicesPassed: Int? = nil

    var words: [LautpaareWord] { [a, b] }

    /// Side 0 is `a`, any other is `b`.
    func word(_ side: Int) -> LautpaareWord { side == 0 ? a : b }
}

// MARK: - A round

/// One item of a round: the pair, which of its words plays, and in which voice.
nonisolated struct LautpaareItem: Hashable, Sendable, Identifiable {
    var id: Int
    var pairID: String
    var contrastID: String
    /// 0: the pair's first word plays; 1: the second.
    var target: Int
    /// A voice identifier of this device; nil: the app's voice.
    var voice: String?
}

/// The settings keys. Global, per device (not synced, like every device pref).
nonisolated enum LautpaarePrefs {
    /// The row in the Hören room. Default on: a way to hide it, not to find it.
    static let shownKey = "hoeren.lautpaareShown"
    static let shownDefault = true
    /// Items in a round.
    static let roundSize = 20
    /// How many of the weakest contrasts lead a round.
    static let focusCount = 2
}

nonisolated enum LautpaarePlanner {

    /// A round of `count` items. Every contrast gets at least one item while there's room, the
    /// rest go mostly to the weaker ones; the (up to) two weakest contrasts with history come
    /// first, the rest follow shuffled. Within a contrast, weaker pairs first; a pair plays both
    /// its words before it repeats; never the same pair twice running when there is a choice.
    static func round<R: RandomNumberGenerator>(
        content: LautpaareContent, stats: [String: LautpaareContrastStat] = [:],
        pairStats: [String: LautpaareTally] = [:], count: Int = LautpaarePrefs.roundSize,
        voices: [String] = [], rng: inout R
    ) -> [LautpaareItem] {
        let order = LautpaareStats.weakestFirst(content: content, stats: stats)
        guard count > 0, !order.isEmpty else { return [] }
        let share = allocate(count: count, order: order, content: content, stats: stats)

        var byContrast: [String: [LautpaareItem]] = [:]
        for contrast in order {
            let n = share[contrast.id] ?? 0
            guard n > 0 else { continue }
            byContrast[contrast.id] = items(for: contrast.id, count: n, content: content,
                                            pairStats: pairStats, rng: &rng)
        }

        let focus = LautpaareStats.focus(content: content, stats: stats)
        var head = focus.flatMap { byContrast[$0.id] ?? [] }
        head.shuffle(using: &rng)
        var tail = order.filter { c in !focus.contains(c) }.flatMap { byContrast[$0.id] ?? [] }
        tail.shuffle(using: &rng)
        var all = spreadPairs(spreadPairs(head) + spreadPairs(tail))

        let voicePlan = LautpaareVoicePlan.sequence(count: all.count, voices: voices, rng: &rng)
        for i in all.indices {
            all[i].id = i
            all[i].voice = voicePlan[i]
        }
        return all
    }

    /// Items per contrast: one each (weakest first) while there is room, the rest by weakness
    /// (largest remainder), never more than twice a contrast's pairs.
    static func allocate(count: Int, order: [LautpaareContrast], content: LautpaareContent,
                         stats: [String: LautpaareContrastStat]) -> [String: Int] {
        var share: [String: Int] = [:]
        let caps = Dictionary(uniqueKeysWithValues: order.map { ($0.id, content.pairs(in: $0.id).count * 2) })
        var left = count
        for c in order where left > 0 {
            share[c.id] = 1
            left -= 1
        }
        while left > 0 {
            let open = order.filter { (share[$0.id] ?? 0) < (caps[$0.id] ?? 0) }
            guard !open.isEmpty else { break }
            let weights = open.map { weight(stats[$0.id]) }
            let total = weights.reduce(0, +)
            let before = left
            var remainders: [(String, Double)] = []
            var given = 0
            for (c, w) in zip(open, weights) {
                let exact = Double(before) * w / total
                let room = (caps[c.id] ?? 0) - (share[c.id] ?? 0)
                let whole = min(room, Int(exact.rounded(.down)))
                share[c.id, default: 0] += whole
                given += whole
                remainders.append((c.id, exact - Double(whole)))
            }
            left -= given
            // The rest one by one, largest remainder first (ties keep the weakest-first order).
            for (id, _) in remainders.enumerated().sorted(by: { $0.element.1 > $1.element.1 || ($0.element.1 == $1.element.1 && $0.offset < $1.offset) }).map(\.element) {
                guard left > 0 else { break }
                if (share[id] ?? 0) < (caps[id] ?? 0) {
                    share[id, default: 0] += 1
                    left -= 1
                }
            }
            if left == before { break }
        }
        return share
    }

    /// A weak contrast weighs more; a strong one keeps a little weight so it still comes up.
    static func weight(_ stat: LautpaareContrastStat?) -> Double {
        let score = stat?.score ?? LautpaareContrastStat.priorScore
        return (1 - score) + 0.15
    }

    /// `count` items of one contrast: the weakest pairs first, each pair's two words in turn.
    static func items<R: RandomNumberGenerator>(
        for contrast: String, count: Int, content: LautpaareContent,
        pairStats: [String: LautpaareTally], rng: inout R
    ) -> [LautpaareItem] {
        var pairs = content.pairs(in: contrast)
        guard !pairs.isEmpty else { return [] }
        pairs.shuffle(using: &rng)
        // Stable sort on the shuffled list: ties stay in random order.
        pairs = pairs.enumerated().sorted { l, r in
            let a = pairStats[l.element.id]?.score ?? LautpaareContrastStat.priorScore
            let b = pairStats[r.element.id]?.score ?? LautpaareContrastStat.priorScore
            return a != b ? a < b : l.offset < r.offset
        }.map(\.element)
        var firstSide: [String: Int] = [:]
        var out: [LautpaareItem] = []
        for i in 0..<count {
            let pair = pairs[i % pairs.count]
            let lap = i / pairs.count
            let first = firstSide[pair.id] ?? Int.random(in: 0...1, using: &rng)
            firstSide[pair.id] = first
            out.append(LautpaareItem(id: 0, pairID: pair.id, contrastID: contrast,
                                     target: (first + lap) % 2, voice: nil))
        }
        return out
    }

    /// Moves items so the same pair never plays twice running when a later item can swap in
    /// without making a new repeat.
    static func spreadPairs(_ items: [LautpaareItem]) -> [LautpaareItem] {
        var list = items
        guard list.count > 2 else { return list }
        func repeats(around k: Int) -> Bool {
            (k > 0 && list[k].pairID == list[k - 1].pairID)
                || (k + 1 < list.count && list[k].pairID == list[k + 1].pairID)
        }
        for i in 1..<list.count where list[i].pairID == list[i - 1].pairID {
            // Later items first, then earlier ones; keep the first swap that leaves no repeat
            // around either place.
            let candidates = Array((i + 1)..<list.count) + Array((0..<(i - 1)).reversed())
            for j in candidates where list[j].pairID != list[i].pairID {
                list.swapAt(i, j)
                if !repeats(around: i), !repeats(around: j) { break }
                list.swapAt(i, j)
            }
        }
        return list
    }
}

/// Which voice reads each item. Every installed German voice takes its turn (shuffled decks), and
/// with two or more no voice reads two items running.
nonisolated enum LautpaareVoicePlan {
    static func sequence<R: RandomNumberGenerator>(count: Int, voices: [String], rng: inout R) -> [String?] {
        var unique: [String] = []
        for v in voices where !v.isEmpty && !unique.contains(v) { unique.append(v) }
        guard count > 0 else { return [] }
        guard !unique.isEmpty else { return Array(repeating: nil, count: count) }
        guard unique.count > 1 else { return Array(repeating: unique[0], count: count) }
        var out: [String?] = []
        while out.count < count {
            var deck = unique.shuffled(using: &rng)
            if let last = out.last ?? nil, deck.first == last {
                deck.swapAt(0, Int.random(in: 1..<deck.count, using: &rng))
            }
            out.append(contentsOf: deck.prefix(count - out.count).map { Optional($0) })
        }
        return out
    }
}

/// A round being played: which item is up, and the answers so far as `HoerenItem`s (how
/// `HoerenRound` stores every Hören room's items).
nonisolated struct LautpaareRound: Sendable {
    let items: [LautpaareItem]
    private(set) var index = 0
    private(set) var answers: [HoerenItem] = []

    init(items: [LautpaareItem]) {
        self.items = items
    }

    var current: LautpaareItem? { items.indices.contains(index) ? items[index] : nil }
    var isFinished: Bool { index >= items.count }
    /// The current item has been answered (and waits for Weiter).
    var isAnswered: Bool { answers.count > index }
    var currentAnswer: HoerenItem? { isAnswered ? answers[index] : nil }

    /// Records the pick for the current item (once). `choice` is 0 or 1 like `target`.
    @discardableResult
    mutating func answer(choice: Int, replays: Int, content: LautpaareContent) -> HoerenItem? {
        guard let item = current, !isAnswered, let pair = content.pair(item.pairID) else { return nil }
        let heard = pair.word(item.target), picked = pair.word(choice)
        var record = HoerenItem(id: item.id, expected: heard.text, spoken: heard.text)
        record.typed = picked.text
        record.correct = choice == item.target
        record.replays = max(0, replays)
        record.voice = item.voice
        record.soundPair = pair.id
        record.soundContrast = pair.contrast
        answers.append(record)
        return record
    }

    /// On to the next item (after an answer).
    mutating func advance() {
        guard isAnswered else { return }
        index += 1
    }

    var right: Int { answers.filter(\.correct).count }
    var firstPass: Int { answers.filter(\.firstPass).count }
    var replays: Int { answers.reduce(0) { $0 + $1.replays } }
}

// MARK: - Stats

/// Right of asked, with the score the planner sorts by.
nonisolated struct LautpaareTally: Hashable, Sendable {
    var asked = 0
    var right = 0

    /// (right + 1) / (asked + 2): a contrast never heard sits at ½, between a strong and a weak one.
    var score: Double { Double(right + 1) / Double(asked + 2) }
}

/// One contrast's record: items asked and right, rounds it came up in, when last.
nonisolated struct LautpaareContrastStat: Hashable, Sendable, Identifiable {
    var id: String
    var asked = 0
    var right = 0
    var rounds = 0
    var lastSeen: Date? = nil

    static let priorScore = 0.5

    var score: Double { LautpaareTally(asked: asked, right: right).score }
    /// Right ÷ asked, nil before the first item.
    var share: Double? { asked == 0 ? nil : Double(right) / Double(asked) }
    var percent: Int? { share.map { Int(($0 * 100).rounded()) } }
}

nonisolated enum LautpaareStats {

    /// Adds one round's items (any Hören items; only Lautpaare ones count).
    static func add(_ items: [HoerenItem], date: Date, to stats: inout [String: LautpaareContrastStat]) {
        var inRound = Set<String>()
        for item in items {
            guard let c = item.soundContrast else { continue }
            var s = stats[c] ?? LautpaareContrastStat(id: c)
            s.asked += 1
            if item.correct { s.right += 1 }
            if inRound.insert(c).inserted { s.rounds += 1 }
            s.lastSeen = max(s.lastSeen ?? date, date)
            stats[c] = s
        }
    }

    /// Per contrast, over every round given as (date, items).
    static func contrasts(_ rounds: [(date: Date, items: [HoerenItem])]) -> [String: LautpaareContrastStat] {
        var stats: [String: LautpaareContrastStat] = [:]
        for round in rounds { add(round.items, date: round.date, to: &stats) }
        return stats
    }

    /// Per pair.
    static func pairs(_ rounds: [(date: Date, items: [HoerenItem])]) -> [String: LautpaareTally] {
        var out: [String: LautpaareTally] = [:]
        for round in rounds {
            for item in round.items {
                guard let p = item.soundPair else { continue }
                out[p, default: LautpaareTally()].asked += 1
                if item.correct { out[p, default: LautpaareTally()].right += 1 }
            }
        }
        return out
    }

    /// The content's contrasts, weakest first: lowest score, then fewer asked, then file order.
    static func weakestFirst(content: LautpaareContent, stats: [String: LautpaareContrastStat]) -> [LautpaareContrast] {
        content.activeContrasts.enumerated().sorted { l, r in
            let a = stats[l.element.id], b = stats[r.element.id]
            let sa = a?.score ?? LautpaareContrastStat.priorScore, sb = b?.score ?? LautpaareContrastStat.priorScore
            if sa != sb { return sa < sb }
            let na = a?.asked ?? 0, nb = b?.asked ?? 0
            if na != nb { return na < nb }
            return l.offset < r.offset
        }.map(\.element)
    }

    /// The contrasts a round leads with: the (up to) two weakest, once something has been heard.
    /// Before any round there is no weakest, and the round is a plain mix.
    static func focus(content: LautpaareContent, stats: [String: LautpaareContrastStat]) -> [LautpaareContrast] {
        guard stats.values.contains(where: { $0.asked > 0 }) else { return [] }
        return Array(weakestFirst(content: content, stats: stats).prefix(LautpaarePrefs.focusCount))
    }
}
