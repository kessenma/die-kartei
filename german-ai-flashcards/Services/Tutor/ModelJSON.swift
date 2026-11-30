//
//  ModelJSON.swift
//  german-ai-flashcards
//
//  Getting JSON out of a small model's answer: think blocks and code fences stripped, the usual
//  character slips fixed, the first complete object cut out, and a truncated array closed after
//  its last whole item. Moved out of `MLXGenerationService` unchanged so the story steps (and
//  Android's tutor) parse answers the same way. Foundation only (DieKarteiCore).
//

import Foundation

nonisolated enum ModelJSON {

    /// Fix common character substitutions that small models produce.
    /// The Qwen3 model sometimes outputs CJK or fullwidth characters instead of ASCII punctuation.
    static func sanitize(_ text: String) -> String {
        var s = text

        // Fix fullwidth/CJK character substitutions
        let replacements: [(String, String)] = [
            ("：", ":"),   // fullwidth colon
            ("，", ","),   // fullwidth comma
            ("｛", "{"),   // fullwidth left brace
            ("｝", "}"),   // fullwidth right brace
            ("［", "["),   // fullwidth left bracket
            ("］", "]"),   // fullwidth right bracket
            ("（", "("),   // fullwidth left paren
            ("）", ")"),   // fullwidth right paren
            ("\u{201C}", "\""), // left double quotation mark
            ("\u{201D}", "\""), // right double quotation mark
            ("\u{2018}", "'"),  // left single quotation mark
            ("\u{2019}", "'"),  // right single quotation mark
            ("'", "'"),   // fullwidth apostrophe alternative
        ]
        for (from, to) in replacements {
            s = s.replacingOccurrences(of: from, with: to)
        }

        // Remove stray CJK / Japanese / Korean characters that appear as model noise.
        // The model often inserts these inside or adjacent to quoted strings,
        // e.g. "filmen"打ち" → after removal becomes "filmen"" which is still broken.
        // So we also clean up resulting double-quote artifacts afterward.
        s = s.replacingPattern(
            of: #"[\u{3000}-\u{303F}\u{3040}-\u{309F}\u{30A0}-\u{30FF}\u{3400}-\u{4DBF}\u{4E00}-\u{9FFF}\u{AC00}-\u{D7AF}\u{F900}-\u{FAFF}]+"#,
            with: ""
        )

        // Fix double-quote artifacts left after CJK removal: "value"" -> "value"
        // Pattern: a quote followed immediately by another quote where the second
        // is followed by a structural character (comma, brace, bracket, end)
        s = s.replacingPattern(
            of: #"""([,\]\}\s])"#,
            with: #""$1"#
        )

        // Fix missing colon between key and value: "key" "value" -> "key": "value"
        // Pattern: quote-word-quote whitespace quote -> add colon
        s = s.replacingPattern(
            of: #"("\w+")\s*("[^"]*")"#,
            with: #"$1: $2"#
        )

        // Fix "key". "value" -> "key": "value" (period instead of colon)
        s = s.replacingPattern(
            of: #"("\w+")\.\s*"#,
            with: #"$1: "#
        )

        // Fix missing commas between key-value pairs: "value" "key" -> "value", "key"
        // Look for patterns like: "value" \n "nextKey"
        s = s.replacingPattern(
            of: #"("(?:[^"\\]|\\.)*")\s*\n\s*""#,
            with: #"$1, ""#
        )

        return s
    }

    /// Extract the first complete JSON object from raw text using brace matching.
    /// Strips thinking blocks, markdown fences, and other wrapper text first.
    /// If the JSON is truncated (e.g. token limit), attempts to repair it —
    /// `arrayKey` names the top-level array ("cards", "exercises", "questions") the repair scans for.
    /// Internal so other generation services (story questions) can reuse the salvage chain.
    static func extract(from text: String, arrayKey: String = "cards") -> String? {
        var cleaned = text

        // Strip all <think>...</think> blocks (Qwen3 may emit multiple in one response)
        var thinkBlockCount = 0
        var thinkCharsStripped = 0
        while let thinkRange = cleaned.range(of: #"<think>[\s\S]*?</think>"#, options: .regularExpression) {
            thinkCharsStripped += cleaned.distance(from: thinkRange.lowerBound, to: thinkRange.upperBound)
            cleaned.removeSubrange(thinkRange)
            thinkBlockCount += 1
        }
        if thinkBlockCount > 0 {
            print("[MLX] Stripped \(thinkBlockCount) <think> block(s), \(thinkCharsStripped) chars removed")
        } else if text.contains("<think>") {
            print("[MLX] WARNING: <think> tag found but no complete </think> — block NOT stripped (truncated?)")
        }

        // Strip markdown code fences (```json ... ``` or ''' variants)
        cleaned = cleaned.replacingOccurrences(
            of: #"(?:```|''')json?\s*"#, with: "", options: .regularExpression
        )
        cleaned = cleaned.replacingOccurrences(
            of: #"(?:```|''')\s*"#, with: "", options: .regularExpression
        )

        // Fix common character substitutions from the model
        cleaned = sanitize(cleaned)

        guard let startIndex = cleaned.firstIndex(of: "{") else { return nil }

        var braceCount = 0
        var bracketCount = 0
        var endIndex: String.Index?

        for index in cleaned.indices[startIndex...] {
            let char = cleaned[index]
            if char == "{" { braceCount += 1 }
            if char == "}" { braceCount -= 1 }
            if char == "[" { bracketCount += 1 }
            if char == "]" { bracketCount -= 1 }
            if braceCount == 0 {
                endIndex = index
                break
            }
        }

        if let end = endIndex {
            return String(cleaned[startIndex...end])
        }

        // JSON is truncated — try to repair by finding the last complete card object
        return repairTruncated(String(cleaned[startIndex...]), arrayKey: arrayKey)
    }

    /// Attempt to repair truncated JSON like `{"cards":[{...},{...},{incomplete`
    /// by finding the last complete card and closing the structure.
    static func repairTruncated(_ json: String, arrayKey: String = "cards") -> String? {
        // Find the last complete "}" that closes a card object inside the cards array.
        // Strategy: find last occurrence of "},{"  or the pattern "}]}" which would be the end.
        // If we find "},", we can cut there, close the array and object.

        // Look for the last complete card boundary: "},{"
        // or a complete card ending with just "}"
        guard let cardsStart = json.range(of: "\"\(arrayKey)\"\\s*:\\s*\\[", options: .regularExpression) else {
            return nil
        }

        let afterCardsStart = cardsStart.upperBound
        let cardsContent = String(json[afterCardsStart...])

        // Walk through finding complete card objects using brace matching
        var lastCompleteCardEnd: String.Index?
        var i = cardsContent.startIndex
        while i < cardsContent.endIndex {
            let char = cardsContent[i]
            if char == "{" {
                // Try to find the matching close brace
                var depth = 1
                var j = cardsContent.index(after: i)
                while j < cardsContent.endIndex && depth > 0 {
                    if cardsContent[j] == "{" { depth += 1 }
                    if cardsContent[j] == "}" { depth -= 1 }
                    j = cardsContent.index(after: j)
                }
                if depth == 0 {
                    // Found a complete card object
                    lastCompleteCardEnd = cardsContent.index(before: j)
                    i = j
                    continue
                } else {
                    break  // Incomplete card, stop here
                }
            }
            i = cardsContent.index(after: i)
        }

        guard let cardEnd = lastCompleteCardEnd else { return nil }

        // Rebuild: everything from original start up to the last complete card, then close ]}
        let completeCards = cardsContent[cardsContent.startIndex...cardEnd]

        let repaired = String(json[json.startIndex..<cardsStart.upperBound])
            + String(completeCards)
            + "]}"

        print("--- Repaired truncated JSON (kept cards up to index \(cardEnd)) ---")
        return repaired
    }
}

private extension String {
    /// `replacingOccurrences(of:with:options: .regularExpression)`, leaving the text as it is when
    /// the pattern doesn't compile. That is what Apple's Foundation does; Android's returns an
    /// empty string, which wiped every tutor answer there. (The CJK step's `\u{…}` pattern is one
    /// that doesn't compile, so on both platforms that step changes nothing.)
    func replacingPattern(of pattern: String, with template: String) -> String {
        guard (try? NSRegularExpression(pattern: pattern)) != nil else { return self }
        return replacingOccurrences(of: pattern, with: template, options: .regularExpression)
    }
}
