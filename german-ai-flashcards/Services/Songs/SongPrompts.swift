//
//  SongPrompts.swift
//  german-ai-flashcards
//
//  What the tutor is asked about a song (docs/SONGS.md ▸ Zeile für Zeile): its lines in English,
//  numbered so each answer lands on its line, one line or a few lines explained, and the
//  learner's own question about the song. Pure, so the prompts and the parsing are tested.
//

import Foundation

nonisolated enum SongPrompts {
    static let translateSystem = """
    You translate German song lyrics into English for a learner of German. You only translate: \
    you never continue, answer, or comment on the lyrics.
    """

    /// Lines per request: short enough that a small tutor keeps its numbering.
    static let batchSize = 8

    static func translateUser(_ lines: [String], title: String, artist: String) -> String {
        let song = artist.isEmpty ? "„\(title)“" : "„\(title)“ by \(artist)"
        return """
        These are lines from the German song \(song). Translate each numbered line into natural \
        English that keeps its meaning. Songs shorten words („hab'“ is „habe“, „nix“ is \
        „nichts“): translate what is meant. Write every line in English; never repeat or correct \
        the German. Reply with exactly \(lines.count) lines, each starting with its number and a \
        period, in the same order. Output nothing else.

        Example: „1. Ich hab' nix mehr zu sagen“ becomes „1. I have nothing left to say“.

        \(lines.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))
        """
    }

    static func translateTokens(for lines: [String]) -> Int { 40 + lines.count * 48 }

    /// One line asked again after its batch came back in German: the German and an „English:“
    /// slot to fill, which a German-trained tutor keeps to better than a numbered list.
    static func translateOneUser(_ line: String, title: String, artist: String) -> String {
        let song = artist.isEmpty ? "„\(title)“" : "„\(title)“ by \(artist)"
        return """
        Translate this line from the German song \(song) into English. Reply with the English \
        only, one line, no quotation marks. Do not write German.

        German: Ich hab' dich gestern noch geseh'n
        English: I saw you just yesterday

        German: \(line)
        English:
        """
    }

    /// The answer to `translateOneUser`, without a repeated „English:“ label.
    static func single(_ raw: String) -> String {
        var text = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        for label in ["English:", "Englisch:", "Translation:"] where text.hasPrefix(label) {
            text = String(text.dropFirst(label.count))
        }
        return text.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”„ ").union(.whitespaces))
    }

    /// The tutor handed the German back (often tidied: a comma added, „garnicht“ split) instead
    /// of translating it. True when most of the answer's words are the line's own words. A line
    /// of sung sounds or names („Oh, oh, lalala“, „Pocahontas“) may stay as it is.
    static func isEcho(german: String, english: String) -> Bool {
        func words(_ s: String) -> [String] {
            s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        }
        let source = words(german)
        let answer = words(english)
        guard !answer.isEmpty else { return false }
        // Two or more words that could be translated: sung sounds and lone names stay as they are.
        let translatable = source.filter { $0.count > 2 && !$0.allSatisfy(\.isNumber) && !SongVocab.isFiller($0) }
        guard translatable.count >= 2 else { return false }
        let sourceSet = Set(source)
        let shared = answer.filter { sourceSet.contains($0) }.count
        return Double(shared) / Double(answer.count) >= 0.6
    }

    /// The numbered answer, in order, or nil unless every line came back.
    static func numbered(_ raw: String, count: Int) -> [String]? {
        var byNumber: [Int: String] = [:]
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let match = trimmed.range(of: #"^(\d+)[.):]\s*"#, options: .regularExpression),
                  let number = Int(trimmed[match].trimmingCharacters(in: CharacterSet(charactersIn: ".): "))) else { continue }
            var text = String(trimmed[match.upperBound...]).trimmingCharacters(in: .whitespaces)
            // „1. . Standing at…“: a model that doubles the period after the number.
            while let first = text.first, ".):-".contains(first) {
                text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            // A model that echoes „German = English“ or „German → English“.
            for separator in [" → ", " -> ", " = "] {
                if let range = text.range(of: separator) { text = String(text[range.upperBound...]) }
            }
            text = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”„ ").union(.whitespaces))
            if !text.isEmpty, byNumber[number] == nil { byNumber[number] = text }
        }
        let ordered = (1...max(count, 1)).compactMap { byNumber[$0] }
        return count > 0 && ordered.count == count ? ordered : nil
    }

    // MARK: One line explained

    static let explainSystem = """
    You are a friendly German teacher. You explain a line of a German song to a learner in plain \
    English. You are brief and concrete, and you never invent facts about the song or the artist.
    """

    static func explainUser(line: String, before: String?, after: String?, title: String, artist: String, english: String?) -> String {
        var context = ""
        if let before, !before.isEmpty { context += "Line before: \(before)\n" }
        context += "THE LINE: \(line)\n"
        if let after, !after.isEmpty { context += "Line after: \(after)\n" }
        let known = english.map { "\nIts English: \($0)" } ?? ""
        let song = artist.isEmpty ? "„\(title)“" : "„\(title)“ by \(artist)"
        return """
        From the German song \(song):
        \(context)\(known)

        Explain THE LINE in at most three short sentences: what it means, any shortened or spoken \
        forms in it and their written German, and one word or grammar point worth noticing. Plain \
        English, no lists, no heading.
        """
    }

    static let explainTokens = 220

    /// The answer, tidied: think blocks and a leading label dropped, at most four sentences.
    static func cleanedExplanation(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for label in ["Explanation:", "Answer:", "THE LINE:"] where text.hasPrefix(label) {
            text = String(text.dropFirst(label.count)).trimmingCharacters(in: .whitespaces)
        }
        text = text.replacingOccurrences(of: "**", with: "")
        return text
    }

    // MARK: A few lines explained together

    /// The most lines explained in one go: a small tutor stays on topic for about a verse.
    static let passageLimit = 8

    static func explainPassageUser(lines: [String], english: [String?], before: String?, after: String?,
                                   title: String, artist: String) -> String {
        let song = artist.isEmpty ? "„\(title)“" : "„\(title)“ by \(artist)"
        var text = ""
        if let before, !before.isEmpty { text += "Line before: \(before)\n" }
        text += "THE LINES:\n"
        for (index, line) in lines.enumerated() {
            text += "\(line)\n"
            if index < english.count, let gloss = english[index], !gloss.isEmpty { text += "   (English: \(gloss))\n" }
        }
        if let after, !after.isEmpty { text += "Line after: \(after)\n" }
        return """
        From the German song \(song):
        \(text)
        Explain THE LINES together in at most five short sentences: what they say together, any \
        shortened or spoken forms and their written German, and one word or grammar point worth \
        noticing. Plain English, no lists, no heading.
        """
    }

    static let explainPassageTokens = 360

    // MARK: A question about the song

    static let askSystem = """
    You are a friendly German teacher. A learner is reading the lyrics of a German song and asks \
    you about it. You answer from the lyrics in plain English, briefly and concretely. When you \
    mean a line, quote its German. If the lyrics don't tell, say so: you never invent facts about \
    the song, the singer or the band.
    """

    /// Questions a learner can tap instead of typing.
    static let suggestedQuestions = [
        "What is this song about?",
        "Who is singing to whom?",
        "Which words here are slang or spoken German?",
        "What does the chorus mean?",
    ]

    /// The lyrics sent with a question: each line once (a chorus once), at most this many
    /// characters, so the question fits the tutor's window with room for the answer.
    static let askLyricsLimit = 2_400

    static func askUser(question: String, lines: [String], title: String, artist: String,
                        earlier: [(question: String, answer: String)] = []) -> String {
        let song = artist.isEmpty ? "„\(title)“" : "„\(title)“ by \(artist)"
        var lyrics = ""
        for line in lines {
            guard lyrics.count + line.count + 1 <= askLyricsLimit else {
                lyrics += "…\n"
                break
            }
            lyrics += line + "\n"
        }
        var before = ""
        for pair in earlier.suffix(2) {
            before += "Earlier question: \(pair.question)\nYour answer: \(pair.answer)\n\n"
        }
        return """
        The lyrics of the German song \(song), each line once:
        \(lyrics)
        \(before)The learner asks: \(question.trimmingCharacters(in: .whitespacesAndNewlines))

        Answer in at most five short sentences, in plain English. No lists, no heading.
        """
    }

    static let askTokens = 360
}
