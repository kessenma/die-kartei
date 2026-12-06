//
//  ReadAloudCheck.swift
//  german-ai-flashcards
//
//  Verstanden? (docs/ON_DEVICE_AI.md ▸ 3): after a Diktat sentence the learner reads it aloud and
//  the system speech recognizer writes down what it heard. This compares that text with the
//  sentence, word by word: each word of the sentence was understood or it wasn't. No score, no
//  grade, never "wrong": a recognizer is not a teacher (its language model repairs some slips by
//  itself and it is hard on accents).
//
//  Rules:
//  - Words split as `DiktatScorer.words` (punctuation shown, never compared). Case, hyphens and
//    apostrophes are ignored, ß and ss are the same. Umlauts are NOT folded: „schon“ for „schön“
//    is a word the machine heard differently, which is exactly what reading aloud is about.
//  - A number the recognizer wrote as digits matches its German word (3 ↔ drei, 50 ↔ fünfzig,
//    1987 ↔ neunzehnhundertsiebenundachtzig, 3. ↔ dritten), both ways round.
//  - A compound the recognizer split or joined still counts (Wochenende ↔ Wochen Ende,
//    zu Hause ↔ zuhause), up to three parts.
//  - Filler sounds (äh, ähm, hm) are dropped; extra words are shown, never counted.
//  - The words in a run of misses are paired with what was heard in their place, for the
//    „Gehört · Heard“ line.
//
//  The expected sentence is never handed to the recognizer (no contextual strings): it would
//  hear what it expects. Results are the learner's own stats (`ReadAloudRecord` on `HoerenItem`)
//  and never touch the SRS schedule, `LearnerProfile.grammar` or the coach's slips.
//
//  Foundation only, shared with Android (DieKarteiCore).
//

import Foundation

/// One word of the sentence, as the recognizer took it.
nonisolated struct ReadAloudWord: Hashable, Sendable, Identifiable {
    var id: Int
    /// The sentence's word without its punctuation.
    var text: String
    var leading: String = ""
    var trailing: String = ""
    var understood: Bool
    /// What the recognizer wrote in its place, for a missed word. Nil: nothing there.
    var heardAs: String? = nil
}

/// One word of what the recognizer wrote, and whether it lined up with the sentence.
nonisolated struct ReadAloudHeardWord: Hashable, Sendable, Identifiable {
    var id: Int
    /// As written, punctuation included.
    var text: String
    /// Lined up with a word of the sentence. False: in a missed word's place, or extra.
    var matched: Bool
}

nonisolated struct ReadAloudResult: Hashable, Sendable {
    var words: [ReadAloudWord]
    var heard: [ReadAloudHeardWord]

    var total: Int { words.count }
    var understoodCount: Int { words.filter(\.understood).count }
    var missedCount: Int { total - understoodCount }
    var allUnderstood: Bool { total > 0 && missedCount == 0 }
    var nothingHeard: Bool { heard.isEmpty }
    /// Share of the sentence's words understood (0…1).
    var share: Double { total == 0 ? 0 : Double(understoodCount) / Double(total) }

    /// The heard text around the words it didn't line up: two words before the first, one after
    /// the last, „…“ where it was cut. Each part says whether it's an unmatched word (shown bold).
    /// Nil when everything heard lined up.
    var heardSnippet: [(text: String, unmatched: Bool)]? {
        guard let first = heard.firstIndex(where: { !$0.matched }),
              let last = heard.lastIndex(where: { !$0.matched }) else { return nil }
        let start = max(0, first - 2), end = min(heard.count - 1, last + 1)
        var parts: [(text: String, unmatched: Bool)] = []
        if start > 0 { parts.append((text: "…", unmatched: false)) }
        for word in heard[start...end] { parts.append((text: word.text, unmatched: !word.matched)) }
        if end < heard.count - 1 { parts.append((text: "…", unmatched: false)) }
        return parts
    }

    /// Missed words with nothing heard in their place (the recognizer left them out).
    var missedUnheard: [String] {
        words.filter { !$0.understood && $0.heardAs == nil }.map(\.text)
    }

    /// What is kept on the Diktat item.
    func record(tries: Int) -> ReadAloudRecord {
        ReadAloudRecord(words: total, understood: understoodCount, tries: max(1, tries))
    }
}

/// What a read-aloud leaves on its Diktat item (`HoerenItem.readAloud`): the last reading's
/// counts and how many times the sentence was read. Practice only: never the Diktat score, the
/// schedule or the coach. The recognized text and the recording are not kept.
nonisolated struct ReadAloudRecord: Codable, Hashable, Sendable {
    var words: Int
    var understood: Int
    var tries: Int = 1
}

nonisolated enum ReadAloudCheck {

    /// Sounds the recognizer may write down that aren't words of a sentence.
    static let fillers: Set<String> = ["äh", "ähm", "öh", "öhm", "hm", "hmm", "mhm", "ehm"]

    /// Compares what the recognizer heard with the sentence.
    static func compare(reference: String, heard: String) -> ReadAloudResult {
        let ref = DiktatScorer.words(reference)
        let got = heardWords(heard)
        let refKeys = ref.map { key($0.core) }
        let gotKeys = got.map { key($0.core) }

        // Edit distance over words: a match (1:1, or a compound split up to three ways either
        // side) costs nothing, a missed or extra word costs one. Fewest unmatched words wins.
        let n = ref.count, m = got.count
        let inf = Int.max / 4
        var cost = Array(repeating: Array(repeating: inf, count: m + 1), count: n + 1)
        enum Move { case none, miss, extra, match(Int, Int) }
        var move = Array(repeating: Array(repeating: Move.none, count: m + 1), count: n + 1)
        func isMatch(_ move: Move) -> Bool { if case .match = move { return true } else { return false } }
        cost[0][0] = 0
        for i in 0...n {
            for j in 0...m {
                let here = cost[i][j]
                guard here < inf else { continue }
                if i < n, here + 1 < cost[i + 1][j] { cost[i + 1][j] = here + 1; move[i + 1][j] = .miss }
                if j < m, here + 1 < cost[i][j + 1] { cost[i][j + 1] = here + 1; move[i][j + 1] = .extra }
                for (a, b) in [(1, 1), (1, 2), (1, 3), (2, 1), (3, 1)] where i + a <= n && j + b <= m {
                    let refPart = refKeys[i..<(i + a)], gotPart = gotKeys[j..<(j + b)]
                    let same: Bool
                    if a == 1 && b == 1 {
                        same = matches(ref[i].core, got[j].core)
                    } else {
                        same = refPart.joined() == gotPart.joined()
                    }
                    if same, here <= cost[i + a][j + b] {
                        // `<=` prefers a match over an equal-cost miss + extra path.
                        if here < cost[i + a][j + b] || !isMatch(move[i + a][j + b]) {
                            cost[i + a][j + b] = here
                            move[i + a][j + b] = .match(a, b)
                        }
                    }
                }
            }
        }

        // Walk back into a list of steps, then forward: the misses and extras between two matches
        // are one run, and each missed word gets what was heard in its place.
        enum Step { case match(Range<Int>, Range<Int>), miss(Int), extra(Int) }
        var steps: [Step] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            switch move[i][j] {
            case .match(let a, let b):
                steps.append(.match((i - a)..<i, (j - b)..<j))
                i -= a; j -= b
            case .miss:
                steps.append(.miss(i - 1)); i -= 1
            case .extra:
                steps.append(.extra(j - 1)); j -= 1
            case .none:
                i = 0; j = 0
            }
        }
        steps.reverse()

        var words = ref.enumerated().map { k, w in
            ReadAloudWord(id: k, text: w.core, leading: w.leading, trailing: w.trailing, understood: false)
        }
        var gotMatched = Array(repeating: false, count: m)
        var run: [Int] = [], strays: [Int] = []
        func flush() {
            assign(run: run.sorted(), strays: strays.sorted(), got: got, words: &words)
            run.removeAll(); strays.removeAll()
        }
        for step in steps {
            switch step {
            case .match(let r, let g):
                flush()
                for k in r { words[k].understood = true }
                for k in g { gotMatched[k] = true }
            case .miss(let k): run.append(k)
            case .extra(let k): strays.append(k)
            }
        }
        flush()

        let heardOut = got.enumerated().map { k, w in
            ReadAloudHeardWord(id: k, text: w.leading + w.core + w.trailing, matched: gotMatched[k])
        }
        return ReadAloudResult(words: words, heard: heardOut)
    }

    /// Gives each missed word of a run what was heard in its place.
    private static func assign(run: [Int], strays: [Int], got: [DiktatScorer.Word], words: inout [ReadAloudWord]) {
        guard !run.isEmpty, !strays.isEmpty else { return }
        let texts = strays.map { got[$0].core }
        if run.count == 1 {
            words[run[0]].heardAs = texts.joined(separator: " ")
        } else if texts.count == 1 {
            // One heard word for several missed ones: the most alike gets it.
            let heardKey = DiktatScorer.foldKey(texts[0])
            let best = run.max { a, b in
                likeness(DiktatScorer.foldKey(words[a].text), heardKey) < likeness(DiktatScorer.foldKey(words[b].text), heardKey)
            } ?? run[0]
            words[best].heardAs = texts[0]
        } else {
            // In order; what's left over goes with the last.
            for (k, r) in run.enumerated() where k < texts.count {
                words[r].heardAs = k == run.count - 1 ? texts[k...].joined(separator: " ") : texts[k]
            }
        }
    }

    /// Letters two words share from the start (ties: the earlier word wins).
    private static func likeness(_ a: String, _ b: String) -> Int {
        zip(a, b).prefix { $0 == $1 }.count
    }

    // MARK: - Words

    /// The recognizer's words, fillers dropped, a currency sign split off its number.
    static func heardWords(_ text: String) -> [DiktatScorer.Word] {
        var out: [DiktatScorer.Word] = []
        for word in DiktatScorer.words(text) {
            if fillers.contains(word.core.lowercased()) { continue }
            let core = word.core
            if core.count > 1, let last = core.last, "€$%".contains(last), core.dropLast().allSatisfy({ $0.isNumber || $0 == "," || $0 == "." }) {
                out.append(DiktatScorer.Word(core: String(core.dropLast()), leading: word.leading, trailing: ""))
                out.append(DiktatScorer.Word(core: String(last), leading: "", trailing: word.trailing))
            } else {
                out.append(word)
            }
        }
        return out
    }

    /// The key two words are compared on: lowercase, ß as ss, no hyphens or apostrophes, symbols
    /// as words. Umlauts stay.
    static func key(_ word: String) -> String {
        let lower = word.lowercased()
        switch lower {
        case "€": return "euro"
        case "%": return "prozent"
        case "&": return "und"
        default: break
        }
        var out = ""
        for ch in lower {
            switch ch {
            case "ß": out += "ss"
            case "-", "‐", "'", "’": continue
            default: out.append(ch)
            }
        }
        return out
    }

    /// The same word: the same key, or the same number written as digits on one side.
    static func matches(_ reference: String, _ heard: String) -> Bool {
        if key(reference) == key(heard) { return true }
        let a = numberValues(reference), b = numberValues(heard)
        return !a.isEmpty && !b.isEmpty && !a.isDisjoint(with: b)
    }

    /// The numbers a word can stand for: digits („50“, „1.000“), a German number word
    /// (fünfzig, neunzehnhundertachtzig), an ordinal (dritten), or a form of „ein“. Empty for
    /// any other word.
    static func numberValues(_ word: String) -> Set<Int> {
        let w = key(word)
        if let first = w.first, first.isNumber {
            // Thousands written with a dot (1.000) or a thin space are one number.
            let digits = w.filter { $0 != "." && $0 != "\u{202F}" && $0 != "\u{2009}" }
            guard digits.allSatisfy(\.isNumber), let value = Int(digits) else { return [] }
            return [value]
        }
        return numberWords[w] ?? []
    }

    /// Spelled numbers (folded keys) → values: 0…2100 as cardinals, the years 1100–1999, the
    /// ordinals 1…100 with their endings, and „ein“ in every form. Built once.
    static let numberWords: [String: Set<Int>] = {
        var map: [String: Set<Int>] = [:]
        func add(_ word: String, _ value: Int) { map[key(word), default: []].insert(value) }
        for n in 0...2100 {
            add(GermanNumberSpeller.cardinal(n), n)
            add(GermanNumberSpeller.cardinal(n, standalone: false), n)
        }
        for y in 1100...1999 { add(GermanNumberSpeller.year(y), y) }
        for n in 1...100 {
            let stem = GermanNumberSpeller.ordinalStem(n)
            for ending in ["e", "en", "em", "er", "es"] { add(stem + ending, n) }
        }
        for form in ["ein", "eine", "einen", "einem", "einer", "eines", "eins"] { add(form, 1) }
        return map
    }()
}
