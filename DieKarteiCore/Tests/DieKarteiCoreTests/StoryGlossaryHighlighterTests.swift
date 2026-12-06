import Foundation
import Testing
@testable import DieKarteiCore

/// The glossary matcher (StoryGlossaryHighlighter.swift) on Android's words (no lemmas): Hören's
/// predicted-word hits and the glossary's surface forms.
@MainActor
@Suite struct StoryGlossaryHighlighterTests {
    let text = "Die Katzen gehen nach Hause. Er geht zur Hausaufgabe. Wie geht's?"

    @Test func predictionsFindInflectedForms() {
        let hits = StoryGlossaryHighlighter.hits(for: ["Katze", "gehen", "Haus", "Hund"], in: text)
        #expect(hits["Katze"] == ["katzen"])
        #expect(hits["gehen"] == ["gehen", "geht"])
        #expect(hits["Haus"] == ["hause"])
        #expect(hits["Hund"] == nil)
    }

    @Test func wordsKeepApostrophesAndHyphens() {
        let words = StoryWordLemmas.words(in: "Wie geht's dem E-Mail-Team?").map(\.word)
        #expect(words == ["Wie", "geht's", "dem", "E-Mail-Team"])
    }
}
