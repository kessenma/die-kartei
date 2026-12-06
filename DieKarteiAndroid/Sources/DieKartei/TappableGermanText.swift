@testable import DieKarteiCore
import SwiftUI

/// Android's reading surface for German text, the part of iOS's `SelectableGermanText` (a UIKit
/// text view, iOS-only) that works word by word: each word is its own small text in a wrapping
/// line, so a double-tap (or a single tap, where the screen asks for one) hands that word over.
/// It draws iOS's marks the way SkipUI can: words saved to the deck in the accent colour on a faint
/// wash (as iOS), words looked up here underlined in red, glossary words underlined in grey, picked
/// words on a yellow wash, and the spoken word (read-along) in the accent on a stronger wash.
///
/// Used by the story reader, the job-ad reader and the handout reader, with the shared word
/// inspector (`WordInspectorModel` / `WordInspectorSheet`, iOS's WordInspector.swift). Not here
/// (iOS has them): selecting a phrase across words, and pictures flowing around the text.
struct TappableGermanText: View {
    let text: String
    var font: Font = .body
    /// Taps that hand a word over: 2 (inspect) by default, 1 where a screen picks words.
    var tapsToInspect: Int = 2
    /// Keys (`CardKind.matchKey`) of words saved to the deck.
    var savedWords: Set<String> = []
    /// Lowercased words looked up in this text.
    var lookedUpWords: Set<String> = []
    /// Lowercased words the glossary below explains.
    var glossaryWords: Set<String> = []
    /// Lowercased words picked to make cards of (Collect).
    var markedWords: Set<String> = []
    /// The spoken word, in this text's UTF-16 coordinates.
    var highlightRange: NSRange? = nil
    var accent: Color = .accentColor
    var onTapWord: (String) -> Void

    var body: some View {
        WrapLayout(spacing: 4) {
            ForEach(Array(Self.tokens(text).enumerated()), id: \.offset) { item in
                word(item.element)
            }
        }
    }

    func word(_ token: Token) -> some View {
        let clean = SingleWordTranslator.cleanWord(token.text)
        let lower = clean.lowercased()
        let saved = !clean.isEmpty && savedWords.contains(CardKind.matchKey(clean))
        let spoken = highlightRange.map { NSIntersectionRange($0, token.range).length > 0 } ?? false
        let lookedUp = lookedUpWords.contains(lower)
        let glossary = !lookedUp && glossaryWords.contains(lower)
        let marked = markedWords.contains(lower)
        // Nothing here changes a word's width: the wrapping layout keeps the sizes it measured,
        // so a word turned bold after a save was cut off.
        let wash: Color = marked ? Color.yellow.opacity(0.55)
            : (saved || spoken) ? accent.opacity(spoken ? 0.22 : 0.14) : Color.clear
        return Text(token.text)
            .font(font)
            .underline(lookedUp || glossary, color: lookedUp ? .red : .secondary)
            .foregroundStyle(saved || spoken ? accent : .primary)
            .background(wash, in: RoundedRectangle(cornerRadius: 3))
            .onTapGesture(count: tapsToInspect) {
                if !clean.isEmpty { onTapWord(clean) }
            }
    }

    /// One word as written (punctuation kept) and where it sits in the text (UTF-16).
    struct Token {
        let text: String
        let range: NSRange
    }

    /// The text split at whitespace; line breaks inside a paragraph read as spaces.
    static func tokens(_ text: String) -> [Token] {
        var out: [Token] = []
        var start: Int? = nil
        var offset = 0
        var current = ""
        for scalar in text.unicodeScalars {
            let width = String(scalar).utf16.count
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if let s = start {
                    out.append(Token(text: current, range: NSRange(location: s, length: offset - s)))
                    start = nil
                    current = ""
                }
            } else {
                if start == nil { start = offset }
                current.unicodeScalars.append(scalar)
            }
            offset += width
        }
        if let s = start {
            out.append(Token(text: current, range: NSRange(location: s, length: offset - s)))
        }
        return out
    }
}
