//
//  NomenVerbCheck.swift
//  german-ai-flashcards
//
//  The gate for the bundled noun + verb pairs (docs/NOMEN_VERB.md ▸ The pipeline, step 5): stable
//  `nv.*` codes per entry and `nv.composition.*` over the whole list. Foundation only: the app
//  asserts it at load in DEBUG, `kasus-cli audit-nomenverb` runs it on a file before a merge, and
//  NomenVerbCheckTests plants one error per code.
//
//  What it can't see, the pipeline checks against the corpora before an entry gets here: that the
//  pair is attested (Tatoeba) and that no trap is (`nv.trap.attested`, `nv.unattested` in
//  training/scripts/nomen_verb_build.py). And no tool sees whether a pair is natural: a person
//  reads the review.
//

import Foundation

nonisolated enum NomenVerbCheckCode: String, CaseIterable, Hashable {
    case id = "nv.id"
    case level = "nv.level"
    case nounUnknown = "nv.noun.unknown"
    case nounGenus = "nv.noun.genus"
    case chunkNoun = "nv.chunk.noun"
    case verbUnknown = "nv.verb.unknown"
    case trapNone = "nv.trap.none"
    case trapIsAlternative = "nv.trap.isAlternative"
    case object = "nv.object"
    case forms = "nv.forms"
    case exampleMissingNoun = "nv.example.missingNoun"
    case exampleMissingVerbForm = "nv.example.missingVerbForm"
    case englishEmpty = "nv.english.empty"
    case plainVerbUnknown = "nv.plainVerb.unknown"
    /// The dictionary gives the noun no gender or several. Recorded, not rejecting.
    case genusUnverified = "nv.noun.genusUnverified"
    /// No example sentence. Recorded: a pair can ship without one, it just shows none.
    case exampleNone = "nv.example.none"

    case duplicate = "nv.duplicate"
    case compositionLevels = "nv.composition.levels"
    case compositionVerbShare = "nv.composition.verbShare"

    var rejects: Bool {
        switch self {
        case .genusUnverified, .exampleNone: false
        default: true
        }
    }
}

nonisolated struct NomenVerbProblem: Hashable {
    let code: NomenVerbCheckCode
    let detail: String
    var line: String { "\(code.rawValue): \(detail)" }
}

nonisolated struct NomenVerbCheckResult {
    let entry: NomenVerbEntry
    let problems: [NomenVerbProblem]

    var codes: [NomenVerbCheckCode] { problems.map(\.code) }
    var passes: Bool { !problems.contains { $0.code.rejects } }
    var errors: [String] { problems.filter { $0.code.rejects }.map(\.line) }
    var warnings: [String] { problems.filter { !$0.code.rejects }.map(\.line) }
}

nonisolated enum NomenVerbCheck {

    /// A verb may be the answer for at most this share of a list of 20 or more pairs, so a
    /// learner can't score by always picking *stellen*.
    static let maxVerbShare = 0.2

    static func run(_ entry: NomenVerbEntry, lexicon: some KasusLexicon) -> NomenVerbCheckResult {
        var problems: [NomenVerbProblem] = []
        func add(_ code: NomenVerbCheckCode, _ detail: String) { problems.append(NomenVerbProblem(code: code, detail: detail)) }

        if entry.id.isEmpty || entry.id.range(of: "^[a-z]+(-[a-z]+)*$", options: .regularExpression) == nil {
            add(.id, "„\(entry.id)“ is not a lowercase slug")
        }
        if !["B1", "B2"].contains(entry.level) { add(.level, "„\(entry.level)“") }

        // The noun.
        let pos = lexicon.partsOfSpeech(entry.noun)
        if let pos, !pos.contains("noun") {
            add(.nounUnknown, "„\(entry.noun)“ is not a noun in the dictionary")
        }
        switch lexicon.gender(forLemma: entry.noun) {
        case .verified(let gender):
            if gender.rawValue != entry.genus && gender != .plural {
                add(.nounGenus, "„\(entry.noun)“ is \(gender.rawValue), the entry says \(entry.genus)")
            }
        case .conflict(let genders):
            if !genders.map(\.rawValue).contains(entry.genus) {
                add(.nounGenus, "„\(entry.noun)“ is \(genders.map(\.rawValue).joined(separator: "/")), the entry says \(entry.genus)")
            } else {
                add(.genusUnverified, "the sources disagree on „\(entry.noun)“")
            }
        case .unverified:
            add(.genusUnverified, "no gender for „\(entry.noun)“")
        }
        if nounWord(in: entry.chunk, noun: entry.noun) == nil {
            add(.chunkNoun, "„\(entry.chunk)“ doesn't hold „\(entry.noun)“")
        }

        // The verbs.
        for (label, verb) in [("verb", entry.verb)] + entry.traps.map { ("trap", $0) } + entry.alternatives.map { ("alternative", $0) } {
            if let known = lexicon.partsOfSpeech(verb), !known.contains("verb") {
                add(.verbUnknown, "\(label) „\(verb)“ is not a verb in the dictionary")
            }
        }
        if entry.traps.isEmpty { add(.trapNone, "a pair with no trap teaches nothing English wouldn't") }
        for trap in entry.traps where trap == entry.verb || entry.alternatives.contains(trap) {
            add(.trapIsAlternative, "„\(trap)“ is both right and a trap")
        }
        if let plain = entry.plainVerb {
            for word in plain.split(separator: " ").map(String.init) where word != "sich" {
                if let known = lexicon.partsOfSpeech(word), !known.contains("verb") {
                    add(.plainVerbUnknown, "„\(plain)“")
                }
            }
        }
        if let object = entry.object {
            if !["akk", "dat"].contains(object.case) { add(.object, "case „\(object.case)“") }
            if let prep = object.prep, lexicon.prepositionCases(prep) == nil {
                add(.object, "„\(prep)“ is not a preposition")
            }
        }
        let f = entry.forms
        if f.thirdSingular.isEmpty || f.praeteritum.isEmpty || f.partizip.isEmpty || !["haben", "sein"].contains(f.auxiliary) {
            add(.forms, "\(f)")
        }

        if entry.english.trimmingCharacters(in: .whitespaces).isEmpty { add(.englishEmpty, entry.id) }

        // The example.
        if let example = entry.example {
            let words = Self.words(example.text)
            if !words.contains(where: { isNounForm($0, noun: entry.noun, chunk: entry.chunk) }) {
                add(.exampleMissingNoun, "„\(example.text)“")
            }
            if !words.contains(where: { isVerbForm($0, entry: entry) }) {
                add(.exampleMissingVerbForm, "„\(example.text)“")
            }
        } else {
            add(.exampleNone, entry.id)
        }
        return NomenVerbCheckResult(entry: entry, problems: problems)
    }

    /// Problems of the list as a whole: duplicates, both levels, no verb over its share.
    static func composition(_ entries: [NomenVerbEntry]) -> [NomenVerbProblem] {
        var problems: [NomenVerbProblem] = []
        var ids = Set<String>(), pairs = Set<String>()
        for e in entries {
            if !ids.insert(e.id).inserted { problems.append(.init(code: .duplicate, detail: "id \(e.id)")) }
            if !pairs.insert("\(e.chunk.lowercased())|\(e.verb)").inserted {
                problems.append(.init(code: .duplicate, detail: "pair „\(e.phrase)“"))
            }
        }
        let levels = Set(entries.map(\.level))
        if !entries.isEmpty, !levels.isSuperset(of: ["B1", "B2"]) {
            problems.append(.init(code: .compositionLevels, detail: "levels \(levels.sorted())"))
        }
        if entries.count >= 20 {
            let counts = Dictionary(grouping: entries, by: \.verb).mapValues(\.count)
            for (verb, n) in counts.sorted(by: { $0.key < $1.key }) where Double(n) / Double(entries.count) > maxVerbShare {
                problems.append(.init(code: .compositionVerbShare, detail: "„\(verb)“ answers \(n) of \(entries.count)"))
            }
        }
        return problems
    }

    // MARK: - Words

    static func words(_ text: String) -> [String] {
        text.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// The chunk's noun as written there („Zähne“ in „sich die Zähne“), or nil.
    static func nounWord(in chunk: String, noun: String) -> String? {
        words(chunk).first { isNounForm($0, noun: noun, chunk: nil) }
    }

    /// A form of the noun: the lemma, an inflected form (Entscheidungen, Gedanken), an umlaut
    /// plural (Zähne, Vorwürfe), or the very word the chunk uses.
    static func isNounForm(_ word: String, noun: String, chunk: String?) -> Bool {
        guard word.first?.isUppercase == true else { return false }
        if let chunk, words(chunk).contains(word) { return true }
        let stem = noun.count > 4 ? String(noun.dropLast()) : noun
        return word.hasPrefix(stem) || word.hasPrefix(umlauted(stem))
    }

    /// A form of the pair's verb: the infinitive's stem (treffen, treffe, trefft), the 3rd person
    /// singular's (trifft, triffst), the Präteritum's (traf, trafen), the participle, or the base
    /// verb of a separable one with its prefix elsewhere (nimmt … auf).
    static func isVerbForm(_ word: String, entry: NomenVerbEntry) -> Bool {
        let w = word.lowercased()
        let f = entry.forms
        var stems: [String] = []
        func stem(_ s: String) -> String {
            for suffix in ["en", "n", "t"] where s.hasSuffix(suffix) && s.count - suffix.count >= 3 {
                return String(s.dropLast(suffix.count))
            }
            return s
        }
        stems.append(stem(entry.verb))
        let present = f.thirdSingular.split(separator: " ").map(String.init)
        let past = f.praeteritum.split(separator: " ").map(String.init)
        if let first = present.first { stems.append(stem(first)) }
        if let first = past.first { stems.append(first) }
        if present.count > 1, let prefix = present.last, entry.verb.hasPrefix(prefix) {
            stems.append(stem(String(entry.verb.dropFirst(prefix.count))))     // nehmen in aufnehmen
        }
        if w == f.partizip.lowercased() { return true }
        // „aufzunehmen“: the infinitive with zu inside.
        if present.count > 1, let prefix = present.last, entry.verb.hasPrefix(prefix),
           w == prefix + "zu" + entry.verb.dropFirst(prefix.count) { return true }
        return stems.contains { $0.count >= 3 && w.hasPrefix($0.lowercased()) }
    }

    /// The stem with its last vowel umlauted, the way a plural does it: Zahn → Zähn, Vorwurf →
    /// Vorwürf, Raum → Räum.
    static func umlauted(_ stem: String) -> String {
        guard let index = stem.lastIndex(where: { "aouAOU".contains($0) }) else { return stem }
        let before = index > stem.startIndex ? stem[stem.index(before: index)] : nil
        if stem[index] == "u", before == "a" || before == "A" {      // au → äu
            let a = stem.index(before: index)
            return stem.replacingCharacters(in: a...a, with: before == "a" ? "ä" : "Ä")
        }
        let map: [Character: String] = ["a": "ä", "o": "ö", "u": "ü", "A": "Ä", "O": "Ö", "U": "Ü"]
        return stem.replacingCharacters(in: index...index, with: map[stem[index]] ?? String(stem[index]))
    }
}
