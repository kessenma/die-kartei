import Foundation
import Testing
@testable import DieKarteiCore

/// What the Library's rows say, for both apps (`DeckRowFacts`, `DeckResultFacts`,
/// `ConversationRowFacts`): iOS's wording, from Android's records.
@MainActor
struct LibraryRowFactsTests {
    @Test func lastLineAndDuration() {
        let id = UUID()
        var result = DeckResultFacts(id: id, date: Date(), correctCount: 12, totalCards: 17,
                                     durationSeconds: 102, mode: .anki)
        #expect(result.scorePercentage == 70)
        #expect(result.lastLine == "Last: 12/17 — 70% — 1m 42s")
        #expect(result.incorrectCount == 5)
        result.durationSeconds = 0
        #expect(result.lastLine == "Last: 12/17 — 70%")
        #expect(DeckResultFacts.formattedDuration(42) == "42s")
        #expect(DeckResultFacts.scorePercentage(correct: 3, total: 0) == 0)
    }

    @Test func generationTime() {
        var facts = DeckRowFacts(topic: "Küche", cardCount: 20, createdAt: Date(), generationTimeSeconds: 50)
        #expect(facts.generationTimeLabel == "50s (2.5s/card)")
        facts.generationTimeSeconds = 102
        #expect(facts.generationTimeLabel == "1m 42s")
    }

    @Test func deckRecordRow() {
        var deck = DeckRecord(id: UUID(), topic: "Reisen", createdAt: Date(timeIntervalSince1970: 0))
        deck.generatorRaw = MLXModel.gemma4_E2B_german.rawValue
        deck.wordTypeFilterRaw = WordTypeFilter.verbs.rawValue
        deck.includeExamples = true
        var result = QuizResultRecord(id: UUID(), deck: deck.id, date: Date())
        result.totalCards = 10
        result.correctCount = 9
        result.studyModeRaw = FlashcardStyle.leitner.rawValue
        let facts = deck.rowFacts(cardCount: 10, latest: result)
        #expect(facts.logoName == "logo-gemma")
        #expect(facts.kindSymbol == nil)
        #expect(facts.showsVerbs)
        #expect(facts.includeExamples)
        #expect(facts.latest?.mode == .leitner)
        #expect(facts.latest?.lastLine == "Last: 9/10 — 90%")

        // All word types isn't a verb deck; a phrase deck shows its symbol, not a logo.
        deck.wordTypeFilterRaw = WordTypeFilter.all.rawValue
        deck.generatorRaw = "phrase"
        let phrase = deck.rowFacts(cardCount: 3, latest: nil)
        #expect(!phrase.showsVerbs)
        #expect(phrase.logoName == nil)
        #expect(phrase.kindSymbol == "ear.badge.waveform")
        #expect(DeckRowFacts.logoName(generatorRaw: MLXModel.appleIntelligence.rawValue) == nil)
    }

    @Test func conversationSubtitle() {
        let interview = ConversationRowFacts.subtitle(
            mode: .interview, scenario: nil, interviewRound: .technical, company: " Siemens ", location: "",
            level: .b1, focusAreas: [])
        #expect(interview == "\(ConversationMode.interview.libraryLabel) · \(InterviewRound.technical.label) · Siemens · B1")
        let free = ConversationRowFacts.subtitle(mode: .freestyle, scenario: nil, interviewRound: nil, company: nil,
                                                 location: nil, level: .a2, focusAreas: [])
        #expect(free == "\(ConversationMode.freestyle.rawValue) · A2")
        #expect(ConversationRowFacts.durationLabel(125) == "2:05")
    }

    @Test func chatRecordRow() {
        var chat = ChatConversationRecord(id: UUID(), modelRaw: MLXModel.gemma4_E2B_german.rawValue, createdAt: Date())
        chat.durationSeconds = 65
        chat.inputModeRaw = ChatInputMode.type.rawValue
        var hint = ChatMessageRecord(conversation: chat.id, roleRaw: "user", text: "Hallo", sortOrder: 0)
        hint.usedHint = true
        var reply = ChatMessageRecord(conversation: chat.id, roleRaw: "assistant", text: "Hi", sortOrder: 1)
        reply.translationText = "Hi"
        let facts = chat.rowFacts(messages: [hint, reply])
        #expect(facts.durationLabel == "1:05")
        #expect(facts.typed)
        #expect(facts.hintsUsed == 1)
        #expect(facts.translationsUsed == 1)
        #expect(!facts.hasReport)
        #expect(facts.model == .gemma4_E2B_german)
        #expect(facts.symbolName == ConversationMode.freestyle.systemImage)
    }
}
