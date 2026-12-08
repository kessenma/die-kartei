//
//  MixedLanguageSpeech.swift
//  german-ai-flashcards
//
//  When the tutor answers in English (an explanation) with German words or phrases inside, the
//  German parts are read in the German voice and the English in an English voice
//  (docs/SPRECHSPIELE.md ▸ B). This file only decides which stretch is which language; it never
//  changes the text. Foundation only, shared with Android (DieKarteiCore).
//
//  How German is found inside English, most certain first:
//  1. Quoted or emphasised stretches („…“, “…”, "…", «…», »…«, *…*, **…**, _…_) are German unless
//     they read as English themselves (a gloss: „warten“ means “to wait”).
//  2. A clause of its own that reads as German (after a colon: „You could say: Ich habe Hunger.“).
//  3. Single words with ä ö ü ß, or a capitalised mid-sentence word with a German ending.
//  A reply that isn't mostly English stays one German segment: today's behaviour.
//

import Foundation

nonisolated enum SpokenLanguage: String, Equatable, Sendable {
    case german, english
}

/// One stretch of a reply in one language. `range` is its UTF-16 range in the full reply, so a
/// voice's word ranges (relative to `text`) can be shifted back for the read-along highlight.
nonisolated struct SpokenSegment: Equatable, Sendable {
    let text: String
    let language: SpokenLanguage
    let range: NSRange
}

/// A voice that can read a reply in two languages (iOS: `AppSpeechOutput` over `SpeechService`'s
/// segment queue; Android: `GermanVoicePlayer`). `onWord` ranges are in full-reply coordinates.
@MainActor
protocol MixedLanguageSpeaking: AnyObject {
    /// An English voice is on the device. Without one, replies are read as today (all German).
    var canSpeakEnglish: Bool { get }
    func speak(segments: [SpokenSegment], slow: Bool, onWord: @escaping (NSRange) -> Void,
               onFinish: @escaping () -> Void)
}

nonisolated enum MixedLanguageSegmenter {

    // MARK: Word lists

    /// Function words that only English has (no German word is spelled the same; „was“, „will“,
    /// „an“, „in“, „so“, „also“, „man“, „die“, „hat“ are left out on purpose).
    static let englishWords: Set<String> = [
        "the", "a", "and", "is", "are", "were", "you", "your", "it", "it's", "its", "this", "that",
        "that's", "these", "those", "of", "to", "for", "with", "means", "mean", "meaning", "can",
        "say", "said", "would", "could", "should", "use", "used", "when", "what", "which", "how",
        "word", "words", "sentence", "because", "not", "do", "does", "don't", "doesn't", "here",
        "there", "be", "been", "have", "has", "i", "i'm", "me", "my", "we", "they", "them", "if",
        "or", "but", "like", "just", "great", "good", "nice", "question", "answer", "about",
        "from", "by", "at", "on", "one", "some", "more", "very", "you're", "let's", "try",
        "again", "translates", "literally", "german", "english", "verb", "noun", "case", "ending",
        "example", "another", "way", "other", "than", "then", "yes", "no", "right",
        "correct", "where", "why", "who", "our", "their", "his", "her", "she", "he", "him",
    ]

    /// Function words that only German has.
    static let germanWords: Set<String> = [
        "der", "die", "das", "den", "dem", "des", "und", "ist", "nicht", "ich", "du", "wir", "ihr",
        "ein", "eine", "einen", "einem", "einer", "eines", "mit", "auf", "für", "von", "zu", "zum",
        "zur", "sich", "auch", "noch", "schon", "aber", "oder", "wenn", "dass", "weil", "es", "er",
        "sie", "bin", "bist", "sind", "seid", "habe", "hast", "haben", "habt", "wird", "werden",
        "kann", "kannst", "können", "möchte", "mich", "mir", "dich", "dir", "uns", "euch", "mein",
        "meine", "dein", "deine", "sein", "seine", "gern", "gerne", "sehr", "heute", "morgen",
        "ja", "nein", "bitte", "danke", "wie", "wo", "warum", "wer", "im", "am", "vom", "beim",
        "ins", "nach", "bei", "aus", "über", "unter", "gibt", "geht", "gut", "kein", "keine",
        "jetzt", "hier", "dort", "immer", "nur", "viel", "mal", "doch", "denn", "etwas", "machen",
        "macht", "gehen", "einmal", "euer", "unser", "wann", "welche", "welcher", "dieser",
        "diese", "dieses", "hallo", "tschüss", "guten", "tag", "abend", "willkommen",
    ]

    /// Words before a quoted gloss: „warten“ means “to wait”.
    static let glossLeads: Set<String> = ["means", "mean", "meaning", "translates", "as", "or", "="]

    // MARK: Scoring

    /// The letters of a word, lowercased, without surrounding punctuation.
    static func bare(_ word: Substring) -> String {
        String(word).lowercased().trimmingCharacters(in: CharacterSet.letters.inverted
            .subtracting(CharacterSet(charactersIn: "'’")))
            .replacingOccurrences(of: "’", with: "'")
    }

    static func hasUmlaut(_ word: String) -> Bool {
        word.contains { "äöüÄÖÜß".contains($0) }
    }

    /// A word that is German on its own: an umlaut or ß, or a German-only function word, or a
    /// typically German ending or cluster.
    static func germanEvidence(_ raw: Substring) -> Int {
        let w = bare(raw)
        guard !w.isEmpty else { return 0 }
        if hasUmlaut(w) { return 2 }
        if germanWords.contains(w) { return 1 }
        if w.count >= 5, ["ung", "keit", "heit", "lich", "chen", "isch", "schaft"].contains(where: { w.hasSuffix($0) }) {
            return 1
        }
        if ["school", "schedule", "scheme", "schema", "scholar"].contains(w) { return 0 }
        if w.contains("sch") || w.contains("tz") || w.hasPrefix("ge") && w.hasSuffix("t") && w.count >= 6 {
            return 1
        }
        return 0
    }

    static func englishEvidence(_ raw: Substring) -> Int {
        let w = bare(raw)
        guard !w.isEmpty, !hasUmlaut(w) else { return 0 }
        if englishWords.contains(w) { return 1 }
        if w.count >= 5, ["ing", "tion", "ly", "ght"].contains(where: { w.hasSuffix($0) }) { return 1 }
        if w.hasPrefix("th") || w.hasPrefix("wh") { return 1 }
        return 0
    }

    static func words(_ s: Substring) -> [Substring] {
        s.split(whereSeparator: { $0.isWhitespace })
    }

    static func scores(_ s: Substring) -> (german: Int, english: Int) {
        var g = 0, e = 0
        for w in words(s) {
            g += germanEvidence(w)
            e += englishEvidence(w)
        }
        return (g, e)
    }

    /// The reply has English in it, so German may sit *inside* English: at least one clause
    /// (outside quotes) reads as English. The tutors' German replies have none.
    static func isMostlyEnglish(_ text: String) -> Bool {
        let chars = Array(text)
        let quoted = quotedSpans(in: chars)
        var outside = ""
        var i = 0
        for span in quoted {
            if span.open > i { outside += String(chars[i..<span.open]) }
            // A quoted English gloss („to wait for“) is English text too; quoted German isn't.
            let inner = scores(Substring(String(chars[span.inner])))
            outside += inner.english > inner.german ? " " + String(chars[span.inner]) + " " : " "
            i = span.close + span.closeLength
        }
        if i < chars.count { outside += String(chars[i...]) }
        let clauses = outside.split(whereSeparator: { ".!?:;\n—–()".contains($0) })
        return clauses.contains { clause in
            let s = scores(clause)
            return s.english >= 2 && s.english > s.german
        }
    }

    // MARK: Quotes

    struct QuotedSpan: Equatable {
        /// Index of the opening mark.
        let open: Int
        let openLength: Int
        /// Index of the closing mark.
        let close: Int
        let closeLength: Int
        var inner: Range<Int> { (open + openLength)..<close }
    }

    /// Opening mark → closing marks it may end with.
    static let quotePairs: [(open: String, close: [String])] = [
        ("**", ["**"]), ("„", ["“", "\"", "”"]), ("“", ["”", "\""]), ("\"", ["\"", "”"]),
        ("«", ["»"]), ("»", ["«"]), ("‚", ["‘", "’"]), ("*", ["*"]), ("_", ["_"]),
    ]

    static func matches(_ chars: [Character], _ mark: String, at i: Int) -> Bool {
        let m = Array(mark)
        guard i + m.count <= chars.count else { return false }
        return Array(chars[i..<(i + m.count)]) == m
    }

    /// Quoted or emphasised stretches on one line, at most 120 characters long, not empty.
    /// Emphasis marks (*, _) must hug their text, as Markdown has it.
    static func quotedSpans(in chars: [Character]) -> [QuotedSpan] {
        var spans: [QuotedSpan] = []
        var i = 0
        outer: while i < chars.count {
            for pair in quotePairs where matches(chars, pair.open, at: i) {
                let openLen = pair.open.count
                let emphasis = pair.open.first == "*" || pair.open == "_"
                let start = i + openLen
                if emphasis {
                    guard start < chars.count, !chars[start].isWhitespace else { continue }
                    // `_` inside a word (snake_case) isn't emphasis.
                    if pair.open == "_", i > 0, chars[i - 1].isLetter { continue }
                }
                var j = start
                while j < chars.count, j - start <= 120, chars[j] != "\n" {
                    if let close = pair.close.first(where: { matches(chars, $0, at: j) }) {
                        let emptyOrSpaced = j == start || (emphasis && chars[j - 1].isWhitespace)
                        if !emptyOrSpaced {
                            spans.append(QuotedSpan(open: i, openLength: openLen, close: j, closeLength: close.count))
                            i = j + close.count
                            continue outer
                        }
                        break
                    }
                    j += 1
                }
            }
            i += 1
        }
        return spans
    }

    /// The language of a quoted stretch in an English reply: German unless it reads as English,
    /// or it is a gloss without any German evidence (after „means“, „or“, „=“).
    static func quotedLanguage(_ inner: Substring, after previousWord: String?) -> SpokenLanguage {
        let s = scores(inner)
        if s.german > s.english { return .german }
        if s.english > s.german { return .english }
        if s.german == 0, let previousWord, glossLeads.contains(previousWord) { return .english }
        return .german
    }

    // MARK: Segments

    /// The reply as stretches of German and English. A reply without an English clause is one
    /// German segment covering all of it, as replies are read today.
    static func segments(of text: String) -> [SpokenSegment] {
        let whole = [SpokenSegment(text: text, language: .german,
                                   range: NSRange(location: 0, length: (text as NSString).length))]
        guard isMostlyEnglish(text) else { return whole }
        let chars = Array(text)
        // nil = a quote mark (spoken by no one)
        var labels = [SpokenLanguage?](repeating: .english, count: chars.count)
        var inQuote = [Bool](repeating: false, count: chars.count)

        for span in quotedSpans(in: chars) {
            let before = chars[0..<span.open]
            let previous = words(Substring(String(before))).last.map { bare($0) }
            let lang = quotedLanguage(Substring(String(chars[span.inner])), after: previous)
            for k in span.open..<(span.open + span.openLength) { labels[k] = nil; inQuote[k] = true }
            for k in span.inner { labels[k] = lang; inQuote[k] = true }
            for k in span.close..<(span.close + span.closeLength) { labels[k] = nil; inQuote[k] = true }
        }

        // Clauses outside quotes: split at sentence marks, colons, dashes, brackets, new lines.
        let breaks: Set<Character> = [".", "!", "?", ":", ";", "\n", "—", "–", "(", ")"]
        var start = 0
        func classify(_ range: Range<Int>) {
            let indices = range.filter { !inQuote[$0] }
            guard !indices.isEmpty else { return }
            let clause = String(indices.map { chars[$0] })
            let s = scores(Substring(clause))
            if s.german >= 2 && s.german > s.english {
                for k in indices { labels[k] = .german }
                return
            }
            // English clause: German single words become islands.
            var k = range.lowerBound
            var firstWord = true
            while k < range.upperBound {
                if inQuote[k] || chars[k].isWhitespace { k += 1; continue }
                var end = k
                while end < range.upperBound, !chars[end].isWhitespace, !inQuote[end] { end += 1 }
                let word = Substring(String(chars[k..<end]))
                let b = bare(word)
                let capitalised = word.first(where: { $0.isLetter })?.isUppercase == true
                let island = hasUmlaut(b)
                    || (!firstWord && capitalised && b != "i" && germanEvidence(word) > 0 && englishEvidence(word) == 0)
                if island {
                    // The word's letters only: trailing punctuation stays with the English.
                    var letterEnd = end
                    while letterEnd > k, !chars[letterEnd - 1].isLetter { letterEnd -= 1 }
                    var letterStart = k
                    while letterStart < letterEnd, !chars[letterStart].isLetter { letterStart += 1 }
                    for m in letterStart..<letterEnd { labels[m] = .german }
                }
                firstWord = false
                k = end
            }
        }
        for (i, c) in chars.enumerated() where breaks.contains(c) && !inQuote[i] {
            classify(start..<(i + 1))
            start = i + 1
        }
        if start < chars.count { classify(start..<chars.count) }

        // Whitespace between two German words of an island run joins them („Guten Morgen“).
        for i in chars.indices where chars[i].isWhitespace && labels[i] == .english && !inQuote[i] {
            var p = i - 1
            while p >= 0, chars[p].isWhitespace { p -= 1 }
            var n = i + 1
            while n < chars.count, chars[n].isWhitespace { n += 1 }
            if p >= 0, n < chars.count, labels[p] == .german, labels[n] == .german, !inQuote[p], !inQuote[n] {
                labels[i] = .german
            }
        }

        // Runs → segments, with UTF-16 offsets. Quote marks end a run but are spoken by no one.
        var offsets = [Int](repeating: 0, count: chars.count + 1)
        for (i, c) in chars.enumerated() { offsets[i + 1] = offsets[i] + String(c).utf16.count }
        var result: [SpokenSegment] = []
        var runStart: Int?
        var runLang: SpokenLanguage = .english
        var lastEnd = 0
        func flush(_ end: Int) {
            guard let s = runStart else { return }
            runStart = nil
            var a = s, b = end
            while a < b, chars[a].isWhitespace { a += 1 }
            while b > a, chars[b - 1].isWhitespace { b -= 1 }
            guard a < b, chars[a..<b].contains(where: { $0.isLetter || $0.isNumber }) else { return }
            let piece = String(chars[a..<b])
            let range = NSRange(location: offsets[a], length: offsets[b] - offsets[a])
            if let last = result.last, last.language == runLang,
               chars[lastEnd..<a].allSatisfy({ $0.isWhitespace || "„“”\"«»‚‘’*_".contains($0) }) {
                // Same language again right after (two quoted German words): one segment.
                let merged = NSRange(location: last.range.location, length: range.location + range.length - last.range.location)
                result[result.count - 1] = SpokenSegment(text: (text as NSString).substring(with: merged),
                                                         language: runLang, range: merged)
            } else {
                result.append(SpokenSegment(text: piece, language: runLang, range: range))
            }
            lastEnd = b
        }
        for i in chars.indices {
            guard let lang = labels[i] else { flush(i); continue }
            if runStart == nil {
                runStart = i
                runLang = lang
            } else if lang != runLang {
                flush(i)
                runStart = i
                runLang = lang
            }
        }
        flush(chars.count)

        guard result.contains(where: { $0.language == .german }),
              result.contains(where: { $0.language == .english }) else {
            // All one language after all: an all-English reply still reads in English.
            if result.allSatisfy({ $0.language == .english }), !result.isEmpty {
                return [SpokenSegment(text: text, language: .english, range: whole[0].range)]
            }
            return whole
        }
        return result
    }
}
