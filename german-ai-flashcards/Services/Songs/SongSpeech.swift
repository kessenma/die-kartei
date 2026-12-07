//
//  SongSpeech.swift
//  german-ai-flashcards
//
//  Spoken German in lyrics (docs/SONGS.md ▸ Umgangssprache): songs drop letters and run words
//  together — „hab'“ for habe, „gibt's“ for gibt es, „auf'm“ for auf dem, „haste“ for hast du.
//  A learner looking „hab“ up in a dictionary finds nothing, so the reader marks these forms,
//  answers a tap on them without the tutor, lists them under the song, and counts „hab'“ as
//  „habe“ when it works out how much of the song the learner's cards cover.
//
//  Matching is on the word as the text spells it, apostrophes straightened. Forms that are also
//  ordinary German (the imperative „geh!“, „ihr könnt“) are only matched with their apostrophe
//  („geh'“, „könnt'“), which is what the generic rule below does.
//

import Foundation

nonisolated struct SongSpeechForm: Hashable, Sendable, Identifiable {
    enum Kind: String, Sendable {
        /// A letter left off: „hab'“, „nich'“.
        case dropped
        /// Two words run together: „gibt's“, „auf'm“, „haste“.
        case joined
        /// Regional: „net“ (south), „icke“ (Berlin).
        case regional
        /// Written German too, but easy to miss: „aufs“, „unterm“.
        case contraction
    }

    /// As sung, lowercased, straight apostrophe: „hab'“.
    let spoken: String
    /// The written form: „habe“, „gibt es“.
    let standard: String
    /// English for the inspector, or "" when only the written form is known (the generic rule).
    let english: String
    let kind: Kind

    var id: String { spoken }

    /// „„hab'“ is „habe“ with the final e left off.“
    var explanation: String {
        switch kind {
        case .dropped: "„\(spoken)“ is „\(standard)“ with a letter left off, the way it is spoken."
        case .joined: "„\(spoken)“ runs „\(standard)“ together into one word."
        case .regional: "„\(spoken)“ is regional German for „\(standard)“."
        case .contraction: "„\(spoken)“ is short for „\(standard)“; you will see this one in writing too."
        }
    }
}

/// A spoken form found in a text, with the span as written there.
nonisolated struct SongSpeechMatch: Hashable, Sendable {
    let form: SongSpeechForm
    /// As the text spells it (case and apostrophe kept): „Hab'“, „gibt’s“.
    let span: String
    let count: Int
}

nonisolated enum SongSpeech {
    static let table: [SongSpeechForm] = {
        func f(_ spoken: String, _ standard: String, _ english: String, _ kind: SongSpeechForm.Kind) -> SongSpeechForm {
            SongSpeechForm(spoken: spoken, standard: standard, english: english, kind: kind)
        }
        return [
            // A letter left off.
            f("hab", "habe", "(I) have", .dropped), f("hab'", "habe", "(I) have", .dropped),
            f("is", "ist", "is", .dropped), f("is'", "ist", "is", .dropped),
            f("nich", "nicht", "not", .dropped), f("nich'", "nicht", "not", .dropped),
            f("nix", "nichts", "nothing", .dropped),
            f("grad", "gerade", "just, right now", .dropped), f("grad'", "gerade", "just, right now", .dropped),
            f("grade", "gerade", "just, right now", .dropped),
            f("jetz", "jetzt", "now", .dropped), f("jetz'", "jetzt", "now", .dropped),
            f("un'", "und", "and", .dropped),
            f("heut", "heute", "today", .dropped), f("heut'", "heute", "today", .dropped),
            f("wär", "wäre", "would be", .dropped), f("wär'", "wäre", "would be", .dropped),
            f("hätt", "hätte", "would have", .dropped), f("hätt'", "hätte", "would have", .dropped),
            f("würd", "würde", "would", .dropped), f("würd'", "würde", "would", .dropped),
            f("ham", "haben", "(we / they) have", .dropped), f("hamm", "haben", "(we / they) have", .dropped),
            f("'ne", "eine", "a, an", .dropped), f("ne", "eine", "a, an (or „…, ne?“: right?)", .dropped),
            f("'nen", "einen", "a, an", .dropped), f("nen", "einen", "a, an", .dropped),
            f("'nem", "einem", "a, an (to a)", .dropped), f("nem", "einem", "a, an (to a)", .dropped),
            f("'ner", "einer", "a, an (of / to a)", .dropped),
            f("'n", "ein / einen", "a, an", .dropped),
            f("'s", "es", "it", .dropped),
            // Two words run together.
            f("gibt's", "gibt es", "there is, there are", .joined),
            f("geht's", "geht es", "it goes; how is it going", .joined),
            f("hat's", "hat es", "it has, has it", .joined),
            f("war's", "war es", "it was, was it", .joined),
            f("wär's", "wäre es", "it would be", .joined),
            f("ist's", "ist es", "it is", .joined),
            f("isses", "ist es", "it is, is it", .joined),
            f("wie's", "wie es", "how it", .joined),
            f("haste", "hast du", "you have, have you", .joined),
            f("biste", "bist du", "you are, are you", .joined),
            f("kannste", "kannst du", "you can, can you", .joined),
            f("weißte", "weißt du", "you know", .joined),
            f("willste", "willst du", "you want, do you want", .joined),
            f("siehste", "siehst du", "you see", .joined),
            f("haste'", "hast du", "you have, have you", .joined),
            f("simma", "sind wir", "we are, are we", .regional),
            f("samma", "sind wir", "we are, are we", .regional),
            f("auf'm", "auf dem", "on the", .joined), f("aufm", "auf dem", "on the", .joined),
            f("mit'm", "mit dem", "with the", .joined), f("mitm", "mit dem", "with the", .joined),
            f("in'n", "in den", "into the", .joined),
            f("an'n", "an den", "to the", .joined),
            // Regional.
            f("net", "nicht", "not", .regional),
            f("ned", "nicht", "not", .regional),
            f("nee", "nein", "no", .regional),
            f("icke", "ich", "I", .regional),
            f("ick", "ich", "I", .regional),
            f("wat", "was", "what", .regional),
            f("dat", "das", "that, the", .regional),
            f("bisserl", "bisschen", "a little", .regional),
            // Contractions you also read.
            f("aufs", "auf das", "onto the, on the", .contraction),
            f("fürs", "für das", "for the", .contraction),
            f("ums", "um das", "around the", .contraction),
            f("durchs", "durch das", "through the", .contraction),
            f("übers", "über das", "over the, about the", .contraction),
            f("unterm", "unter dem", "under the", .contraction),
            f("überm", "über dem", "above the", .contraction),
            f("hinterm", "hinter dem", "behind the", .contraction),
            f("vorm", "vor dem", "in front of the, before the", .contraction),
            f("hinters", "hinter das", "behind the", .contraction),
            f("vors", "vor das", "in front of the", .contraction),
            // her-/hin- and da- words, short.
            f("rum", "herum", "around", .dropped),
            f("raus", "heraus / hinaus", "out", .dropped),
            f("runter", "herunter / hinunter", "down", .dropped),
            f("rüber", "herüber / hinüber", "over, across", .dropped),
            f("drauf", "darauf", "on it", .dropped),
            f("drin", "darin", "in it, inside", .dropped),
            f("dran", "daran", "on it, at it", .dropped),
            f("drüber", "darüber", "over it, about it", .dropped),
        ]
    }()

    static let byKey: [String: SongSpeechForm] = Dictionary(table.map { ($0.spoken, $0) }, uniquingKeysWith: { a, _ in a })

    static func straighten(_ s: String) -> String {
        s.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'").replacingOccurrences(of: "´", with: "'")
    }

    /// The spoken form a word is, if it is one. `word` as the text spells it, with any apostrophe
    /// that touches it („hab'“, „'ne“, „gibt’s“).
    static func form(of word: String) -> SongSpeechForm? {
        let key = straighten(word).lowercased()
        if let known = byKey[key] { return known }
        let letters = key.filter(\.isLetter)
        guard letters.count >= 3 else { return nil }
        // „geh'“, „seh'“, „Leut'“: the final e left off.
        if key.hasSuffix("'"), !key.dropLast().contains("'"), let last = key.dropLast().last, last != "e" {
            let stem = String(key.dropLast())
            return SongSpeechForm(spoken: key, standard: stem + "e", english: "", kind: .dropped)
        }
        // „geh'n“, „fahr'n“, „geseh'n“: the e of -en left off.
        if key.hasSuffix("'n"), key.count > 4, !key.dropLast(2).contains("'") {
            return SongSpeechForm(spoken: key, standard: String(key.dropLast(2)) + "en", english: "", kind: .dropped)
        }
        // „find's“, „mach's“: es run on.
        if key.hasSuffix("'s"), key.count > 4, !key.dropLast(2).contains("'") {
            let verb = String(key.dropLast(2))
            return SongSpeechForm(spoken: key, standard: verb + " es", english: "", kind: .joined)
        }
        return nil
    }

    /// Words with the apostrophes that touch them, in order: the spans the forms are matched on.
    /// „gibt’s“ and „hab'“ stay whole; an apostrophe used as a quotation mark around a word
    /// („'ja'“) is not part of it.
    static func spans(in text: String) -> [(text: String, range: Range<String.Index>)] {
        var out: [(String, Range<String.Index>)] = []
        var start: String.Index?
        var index = text.startIndex
        func isApostrophe(_ c: Character) -> Bool { c == "'" || c == "’" || c == "‘" || c == "´" }
        while index < text.endIndex {
            let c = text[index]
            if c.isLetter || isApostrophe(c) || (c == "-" && start != nil) {
                if start == nil { start = index }
            } else if let s = start {
                out.append((String(text[s..<index]), s..<index))
                start = nil
            }
            index = text.index(after: index)
        }
        if let s = start { out.append((String(text[s..<text.endIndex]), s..<text.endIndex)) }
        // Trim what isn't part of a contraction: a lone apostrophe, or apostrophes on both ends.
        return out.compactMap { span, range in
            var t = span
            var r = range
            if t.allSatisfy(isApostrophe) { return nil }
            if let first = t.first, let last = t.last, isApostrophe(first), isApostrophe(last), t.count > 2 {
                t = String(t.dropFirst().dropLast())
                r = text.index(after: r.lowerBound)..<text.index(before: r.upperBound)
            }
            while let last = t.last, isApostrophe(last), t.count >= 2, isApostrophe(t[t.index(t.endIndex, offsetBy: -2)]) {
                t.removeLast(); r = r.lowerBound..<text.index(before: r.upperBound)
            }
            return (t, r)
        }
    }

    /// Every spoken form in the text, in order of first use, with how often it comes.
    static func matches(in text: String) -> [SongSpeechMatch] {
        var order: [String] = []
        var found: [String: (form: SongSpeechForm, span: String, count: Int)] = [:]
        for (span, _) in spans(in: text) {
            guard let form = form(of: span) else { continue }
            if var existing = found[form.spoken] {
                existing.count += 1
                found[form.spoken] = existing
            } else {
                order.append(form.spoken)
                found[form.spoken] = (form, span, 1)
            }
        }
        return order.compactMap { key in found[key].map { SongSpeechMatch(form: $0.form, span: $0.span, count: $0.count) } }
    }

    /// The text with each spoken form written out („Ich hab' nix“ → „Ich habe nichts“), for
    /// counting words: the learner's „habe“ card covers „hab'“.
    static func written(_ text: String) -> String {
        var out = text
        for (span, range) in spans(in: text).reversed() {
            guard let form = form(of: span) else { continue }
            var standard = form.standard.components(separatedBy: " / ").first ?? form.standard
            if span.first?.isUppercase == true { standard = standard.prefix(1).uppercased() + standard.dropFirst() }
            out.replaceSubrange(range, with: standard)
        }
        return out
    }

    /// The dotted marking for the reader: a word the text view sees as one word („hab“, „gibt's“,
    /// „nix“) is marked as a word; a form that only counts with its apostrophe at the edge
    /// („geh'“, „'ne“) as a literal span, so „Geh!“ stays unmarked.
    @MainActor
    static func highlight(in text: String) -> GlossaryHighlight {
        var highlight = GlossaryHighlight()
        for (span, _) in spans(in: text) {
            guard let form = form(of: span) else { continue }
            let entry = GlossaryEntry(german: form.standard, english: form.english.isEmpty ? "= \(form.standard)" : form.english)
            let edgeApostrophe = straighten(span).hasPrefix("'") || straighten(span).hasSuffix("'")
            if edgeApostrophe {
                let key = span.lowercased()
                if highlight.phraseEntries[key] == nil {
                    highlight.phrases.append(span)
                    highlight.phraseEntries[key] = entry
                }
            } else {
                highlight.words[span.lowercased()] = entry
                highlight.words[straighten(span).lowercased()] = entry
            }
        }
        return highlight
    }

    /// Answers for a tap, by the word the text view hands over (no edge apostrophes): only forms
    /// that are unambiguous without their apostrophe, and only with English to give.
    @MainActor
    static func knownTranslations(in text: String) -> [String: KnownTranslation] {
        var known: [String: KnownTranslation] = [:]
        for (span, _) in spans(in: text) {
            guard let form = form(of: span), !form.english.isEmpty else { continue }
            let bare = straighten(span).lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "'"))
            // „hab'“ arrives as „hab“: answer it only when „hab“ alone is a form too.
            guard bare == straighten(span).lowercased() || byKey[bare] != nil else { continue }
            let answer = KnownTranslation(german: form.standard, english: form.english)
            known[bare] = answer
            known[bare.replacingOccurrences(of: "'", with: "’")] = answer
        }
        return known
    }
}
