//
//  DiktatScorer.swift
//  german-ai-flashcards
//
//  Grades a dictation word by word (docs/HOEREN.md ▸ Diktat). The point, from FSI lesson 8, is
//  that in an inflected language meaning sits at the ends of words, so a miss is split into
//  "ending only" (the stem was heard) and "word". Rules:
//
//  - Punctuation is shown, never scored. Extra words are shown, not counted against the score
//    ("write down everything you do understand", DLI-STRAT 1c).
//  - A missed noun capital counts as heard: capitals are spelling, not hearing. It is listed apart.
//    The first word's case is ignored entirely.
//  - Ä is not A and ß is not ss (the GameLetters rule): an umlaut or ß miss counts wrong, because
//    schon and schön are heard differently.
//  - A typo (Tippfehler) counts as heard and is listed apart, like a capital: one letter missing,
//    extra, changed or two neighbours swapped, in a word of 5+ letters, first letter right, when
//    it isn't already a capital, umlaut/ß or ending slip ("Auschreibung" for "Ausschreibung").
//    `strictSpelling` (the setting „Strenge Rechtschreibung“) counts it as a word miss, as before.
//
//  Stored rounds: a typo is written as `cls: "right", typo: true`, so an older app (or the other
//  platform before it updates) still decodes the round and reads the word as heard.
//

import Foundation

nonisolated enum DiktatClass: String, Codable, Hashable, Sendable, CaseIterable {
    case right
    /// Right word, wrong capital. Counts as right.
    case capital
    /// One letter off in a long word (Tippfehler). Counts as right unless spelling is strict.
    case typo
    /// Right word apart from ä/ö/ü/ß. Counts wrong.
    case umlautEszett
    /// Right stem, wrong ending. Counts wrong.
    case ending
    /// A different word, or a missing one.
    case word
    /// A word the learner wrote that the sentence does not have. Not in the score.
    case extra

    var countsRight: Bool { self == .right || self == .capital || self == .typo }

    /// Worse classes win when two apply.
    var severity: Int {
        switch self {
        case .right: 0
        case .capital, .typo: 1
        case .umlautEszett: 2
        case .ending: 3
        case .word, .extra: 4
        }
    }
}

nonisolated struct DiktatToken: Codable, Hashable, Sendable, Identifiable {
    var id: Int
    /// The sentence's word, without its punctuation. Nil for an extra word.
    var reference: String?
    /// What the learner wrote for it. Nil for a missing word.
    var typed: String?
    /// Punctuation after the reference word, for display ("Mann" + ".").
    var trailing: String = ""
    /// Punctuation before it („).
    var leading: String = ""
    var cls: DiktatClass
    /// The grammar point an ending miss belongs to, when one can be named.
    var focusRaw: String? = nil

    var focus: GrammarFocus? { focusRaw.flatMap(GrammarFocus.init(rawValue:)) }

    init(id: Int, reference: String?, typed: String?, trailing: String = "", leading: String = "",
         cls: DiktatClass, focusRaw: String? = nil) {
        self.id = id
        self.reference = reference
        self.typed = typed
        self.trailing = trailing
        self.leading = leading
        self.cls = cls
        self.focusRaw = focusRaw
    }

    // The stored shape is the synthesized one, plus `typo` only when set: a typo is stored as a
    // right word with `typo: true`, so apps that don't know the class still decode the round.
    private enum CodingKeys: String, CodingKey {
        case id, reference, typed, trailing, leading, cls, focusRaw, typo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        reference = try c.decodeIfPresent(String.self, forKey: .reference)
        typed = try c.decodeIfPresent(String.self, forKey: .typed)
        trailing = try c.decodeIfPresent(String.self, forKey: .trailing) ?? ""
        leading = try c.decodeIfPresent(String.self, forKey: .leading) ?? ""
        // A class this app doesn't know (a newer app's) reads as a missed word.
        let raw = try c.decode(String.self, forKey: .cls)
        var decoded = DiktatClass(rawValue: raw) ?? .word
        if decoded == .right, try c.decodeIfPresent(Bool.self, forKey: .typo) == true { decoded = .typo }
        cls = decoded
        focusRaw = try c.decodeIfPresent(String.self, forKey: .focusRaw)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(reference, forKey: .reference)
        try c.encodeIfPresent(typed, forKey: .typed)
        try c.encode(trailing, forKey: .trailing)
        try c.encode(leading, forKey: .leading)
        try c.encode(cls == .typo ? DiktatClass.right.rawValue : cls.rawValue, forKey: .cls)
        try c.encodeIfPresent(focusRaw, forKey: .focusRaw)
        if cls == .typo { try c.encode(true, forKey: .typo) }
    }
}

nonisolated struct DiktatResult: Codable, Hashable, Sendable {
    var tokens: [DiktatToken]

    var referenceCount: Int { tokens.filter { $0.reference != nil }.count }
    var rightCount: Int { tokens.filter { $0.reference != nil && $0.cls.countsRight }.count }
    var score: Double { referenceCount == 0 ? 0 : Double(rightCount) / Double(referenceCount) }
    var isPerfect: Bool { referenceCount > 0 && rightCount == referenceCount }

    func count(_ cls: DiktatClass) -> Int { tokens.filter { $0.cls == cls }.count }

    /// The misses whose stem was heard, with the grammar point when known.
    var endingMisses: [DiktatToken] { tokens.filter { $0.cls == .ending } }
    var wordMisses: [DiktatToken] { tokens.filter { $0.cls == .word && $0.reference != nil } }
    /// Words heard with a letter off (counted as heard).
    var typos: [DiktatToken] { tokens.filter { $0.cls == .typo } }
}

nonisolated enum DiktatScorer {

    /// Characters stripped off either end of a word and shown, not scored.
    static let punctuation: Set<Character> = Set("„“”\"‚‘’'.,;:!?()[]–—-«»…")

    struct Word: Hashable {
        let core: String
        let leading: String
        let trailing: String
    }

    static func words(_ text: String) -> [Word] {
        text.split(whereSeparator: { $0.isWhitespace }).compactMap { raw in
            var chars = Array(raw)
            var lead = "", trail = ""
            while let f = chars.first, punctuation.contains(f) { lead.append(f); chars.removeFirst() }
            while let l = chars.last, punctuation.contains(l) { trail.insert(l, at: trail.startIndex); chars.removeLast() }
            let core = String(chars)
            // A bare dash or quote between words is punctuation, not a word.
            guard !core.isEmpty else { return nil }
            return Word(core: core, leading: lead, trailing: trail)
        }
    }

    /// Lowercase with ä/ö/ü/ß folded: the key two words align on, so a missed capital or umlaut
    /// still lines up with its word.
    static func foldKey(_ s: String) -> String {
        var out = ""
        for ch in s.lowercased() {
            switch ch {
            case "ä": out += "a"
            case "ö": out += "o"
            case "ü": out += "u"
            case "ß": out += "ss"
            default: out.append(ch)
            }
        }
        return out
    }

    /// Folded further for "is this only an umlaut/ß slip": ae/oe/ue and a single s also count.
    /// Shared with the written-answer check (`WrittenAnswerCheck`).
    static func umlautKey(_ s: String) -> String {
        foldKey(s).replacingOccurrences(of: "ae", with: "a")
            .replacingOccurrences(of: "oe", with: "o")
            .replacingOccurrences(of: "ue", with: "u")
            .replacingOccurrences(of: "ss", with: "s")
    }

    /// Scores `typed` against `reference`. `focusByWord` maps a lowercased reference word to the
    /// grammar point it carries in this sentence (a Kasus target's case, a Perfekt participle);
    /// other ending misses are tagged from their position when that is safe.
    ///
    /// `firstWordCaseFree`: a sentence's first word may be written in either case. A dictated card
    /// (Diktat ▸ Wörter) passes false, so "haus" for "Haus" is listed as a capital slip.
    /// `strictSpelling`: a typo counts as a missed word (the setting „Strenge Rechtschreibung“).
    static func score(reference: String, typed: String, focusByWord: [String: GrammarFocus] = [:],
                      firstWordCaseFree: Bool = true, strictSpelling: Bool = false) -> DiktatResult {
        let ref = words(reference)
        let got = words(typed)
        let steps = WritingDiff.alignment(ref.map(\.core), got.map(\.core), key: foldKey)

        var tokens: [DiktatToken] = []
        var pendingRemoved: [Int] = [], pendingInserted: [Int] = []

        func flush() {
            // Removed and inserted words between two matches are substitutions, paired in order.
            let pairs = min(pendingRemoved.count, pendingInserted.count)
            for k in 0..<pairs { tokens.append(token(refIndex: pendingRemoved[k], typedIndex: pendingInserted[k])) }
            for r in pendingRemoved.dropFirst(pairs) { tokens.append(token(refIndex: r, typedIndex: nil)) }
            for t in pendingInserted.dropFirst(pairs) { tokens.append(token(refIndex: nil, typedIndex: t)) }
            pendingRemoved.removeAll(); pendingInserted.removeAll()
        }

        func token(refIndex: Int?, typedIndex: Int?) -> DiktatToken {
            let r = refIndex.map { ref[$0] }
            let t = typedIndex.map { got[$0].core }
            var tok = DiktatToken(id: tokens.count, reference: r?.core, typed: t,
                                  trailing: r?.trailing ?? "", leading: r?.leading ?? "", cls: .word)
            guard let r, let refIndex else { tok.cls = .extra; return tok }
            guard let t else { tok.cls = .word; return tok }
            tok.cls = classify(reference: r.core, typed: t, isFirst: firstWordCaseFree && refIndex == 0,
                               strictSpelling: strictSpelling)
            if tok.cls == .ending {
                tok.focusRaw = focus(at: refIndex, in: ref, focusByWord: focusByWord)?.rawValue
            }
            return tok
        }

        for step in steps {
            switch step {
            case .same(let i, let j):
                flush()
                tokens.append(token(refIndex: i, typedIndex: j))
            case .removed(let i):
                pendingRemoved.append(i)
            case .inserted(let j):
                pendingInserted.append(j)
            }
        }
        flush()
        return DiktatResult(tokens: tokens)
    }

    /// Ink that stays is checked by the learner (nothing reads handwriting): every word of the
    /// reference is right except the ones they marked missed (by index among `words(reference)`).
    static func selfChecked(reference: String, missed: Set<Int>) -> DiktatResult {
        DiktatResult(tokens: words(reference).enumerated().map { i, w in
            DiktatToken(id: i, reference: w.core, typed: missed.contains(i) ? nil : w.core,
                        trailing: w.trailing, leading: w.leading, cls: missed.contains(i) ? .word : .right)
        })
    }

    static func classify(reference r: String, typed t: String, isFirst: Bool,
                         strictSpelling: Bool = false) -> DiktatClass {
        if r == t { return .right }
        if r.lowercased() == t.lowercased() { return isFirst ? .right : .capital }
        // Only a word with an umlaut or ß on one side is an umlaut slip: umlautKey also folds
        // ss → s and ue → u, which would call "Auschreibung" or "Maur" one.
        if umlautKey(r) == umlautKey(t), hasUmlautOrEszett(r) || hasUmlautOrEszett(t) { return .umlautEszett }
        if isEndingOnly(foldKey(r), foldKey(t)) || endingDiffers(foldKey(r), foldKey(t)) { return .ending }
        if isTypo(reference: r, typed: t) { return strictSpelling ? .word : .typo }
        return .word
    }

    static func hasUmlautOrEszett(_ s: String) -> Bool {
        s.contains { "äöüßÄÖÜẞ".contains($0) }
    }

    // MARK: - Typos

    /// The shortest word a letter can be off in. Below it, one letter makes another word
    /// (Haus/Maus, Tisch/Fisch).
    static let typoMinimumLength = 5

    /// One letter off (missing, extra, changed, or two neighbours swapped), ignoring case, in a
    /// reference of 5+ letters whose first letter was heard. Two determiners never count (meinen
    /// for deinen is another word).
    static func isTypo(reference r: String, typed t: String) -> Bool {
        let a = Array(r.lowercased()), b = Array(t.lowercased())
        guard a.count >= typoMinimumLength, a != b, abs(a.count - b.count) <= 1,
              let fa = a.first, let fb = b.first, fa == fb else { return false }
        if isDeterminer(r) && isDeterminer(t) { return false }
        return typoSpans(a, b) != nil
    }

    /// Where a typo sits, in characters: the reference's letters that differ, and the typed word's.
    /// An empty range is a letter left out (reference) or added (typed). Nil when the two words
    /// aren't one edit apart.
    static func typoSpans(reference r: String, typed t: String) -> (reference: Range<Int>, typed: Range<Int>)? {
        typoSpans(Array(r.lowercased()), Array(t.lowercased()))
    }

    private static func typoSpans(_ a: [Character], _ b: [Character]) -> (reference: Range<Int>, typed: Range<Int>)? {
        guard a != b else { return nil }
        var p = 0
        while p < a.count, p < b.count, a[p] == b[p] { p += 1 }
        if a.count == b.count {
            // Changed: the rest matches after one letter.
            if a[(p + 1)...] == b[(p + 1)...] { return (p..<(p + 1), p..<(p + 1)) }
            // Swapped neighbours.
            if p + 1 < a.count, a[p] == b[p + 1], a[p + 1] == b[p], a[(p + 2)...] == b[(p + 2)...] {
                return (p..<(p + 2), p..<(p + 2))
            }
            return nil
        }
        if a.count == b.count + 1 {
            // A letter left out: the reference's letter at p.
            return a[(p + 1)...].elementsEqual(b[p...]) ? (p..<(p + 1), p..<p) : nil
        }
        if b.count == a.count + 1 {
            // A letter added: the typed word's letter at p.
            return a[p...].elementsEqual(b[(p + 1)...]) ? (p..<p, p..<(p + 1)) : nil
        }
        return nil
    }

    // MARK: - Endings

    /// Determiner stems and the endings each takes; the tail after the stem must be one of them.
    private static let determinerStems: [(stem: String, tails: Set<String>)] = [
        ("d", ["er", "ie", "as", "en", "em", "es"]),
        ("kein", ["", "e", "en", "em", "er", "es"]),
        ("ein", ["", "e", "en", "em", "er", "es"]),
        ("mein", ["", "e", "en", "em", "er", "es"]), ("dein", ["", "e", "en", "em", "er", "es"]),
        ("sein", ["", "e", "en", "em", "er", "es"]), ("ihr", ["", "e", "en", "em", "er", "es"]),
        ("unser", ["", "e", "en", "em", "er", "es"]), ("eur", ["e", "en", "em", "er", "es"]),
        ("euer", [""]), ("dies", ["e", "en", "em", "er", "es"]), ("jed", ["e", "en", "em", "er", "es"]),
        ("welch", ["e", "en", "em", "er", "es"]), ("jen", ["e", "en", "em", "er", "es"]),
        ("manch", ["e", "en", "em", "er", "es"]), ("all", ["e", "en", "em", "er", "es"]),
    ]

    /// Pronouns whose case forms differ by their ending.
    private static let pronounSets: [Set<String>] = [
        ["ihn", "ihm"], ["mich", "mir"], ["dich", "dir"], ["er", "ihn", "ihm"], ["sie", "ihr", "ihnen"],
    ]

    private static let endingTails: Set<String> = ["", "e", "en", "em", "er", "es", "n", "s", "st", "t",
                                                   "et", "te", "ten", "est", "ern", "ens"]

    static func determinerStem(_ word: String) -> String? {
        let w = foldKey(word)
        // Longest stem first, so "kein" is not read as "k" + "ein".
        for entry in determinerStems.sorted(by: { $0.stem.count > $1.stem.count }) where w.hasPrefix(entry.stem) {
            let tail = String(w.dropFirst(entry.stem.count))
            if entry.tails.contains(tail) { return entry.stem }
        }
        return nil
    }

    static func isDeterminer(_ word: String) -> Bool { determinerStem(word) != nil }

    /// Same stem, different ending. Both inputs already folded.
    static func isEndingOnly(_ a: String, _ b: String) -> Bool {
        guard a != b else { return false }
        if let sa = determinerStem(a), let sb = determinerStem(b), sa == sb { return true }
        if pronounSets.contains(where: { $0.contains(a) && $0.contains(b) }) { return true }
        let shared = zip(a, b).prefix { $0 == $1 }.count
        guard shared >= 3 else { return false }
        let ta = String(a.dropFirst(shared)), tb = String(b.dropFirst(shared))
        return endingTails.contains(ta) && endingTails.contains(tb)
    }

    /// Like `isEndingOnly`, with the stem taken shorter than the shared start: "kleinen" and
    /// "kleinem" share "kleine", but their endings are -en and -em. Diktat only (the written-answer
    /// check keeps `isEndingOnly`). Both inputs already folded.
    static func endingDiffers(_ a: String, _ b: String) -> Bool {
        guard a != b else { return false }
        let shared = zip(a, b).prefix { $0 == $1 }.count
        var k = shared - 1
        while k >= 3 && shared - k <= 2 {
            let ta = String(a.dropFirst(k)), tb = String(b.dropFirst(k))
            if endingTails.contains(ta) && endingTails.contains(tb) { return true }
            k -= 1
        }
        return false
    }

    /// The grammar point of an ending miss at `index`: what the sentence says the word carries,
    /// else a determiner (Artikel), else an adjective between a determiner and a capitalised noun
    /// (Adjektivendungen). Nil when nothing can be named safely.
    static func focus(at index: Int, in ref: [Word], focusByWord: [String: GrammarFocus]) -> GrammarFocus? {
        let word = ref[index].core
        if let tagged = focusByWord[word.lowercased()] { return tagged }
        if isDeterminer(word) { return .artikel }
        if index > 0, index + 1 < ref.count, isDeterminer(ref[index - 1].core),
           let next = ref[index + 1].core.first, next.isUppercase,
           let own = word.first, own.isLowercase {
            return .adjektivendungen
        }
        return nil
    }
}
