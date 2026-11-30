import Foundation
import Testing
@testable import DieKarteiCore

/// The shared rules behind the chat screens both apps run: a spoken turn (`SpeechTranscript`),
/// the saved-chats filter (`ConversationListFilter`) and Settings ▸ Conversation (`ChatPrefs`).
@MainActor
@Suite struct ChatSharedRulesTests {
    @Test("A spoken turn keeps each finished segment and replaces revised ones")
    func transcriptFolds() {
        var t = SpeechTranscript()
        t.ingest("Ich habe einen neue", isFinal: false)
        t.ingest("Ich habe einen neuen Hof", isFinal: false)
        t.ingest("Ich habe einen neuen Koffer", isFinal: true)
        #expect(t.text == "Ich habe einen neuen Koffer")
        t.ingest("der ist", isFinal: false)
        t.ingest("der ist rot", isFinal: false)
        #expect(t.text == "Ich habe einen neuen Koffer der ist rot")
        // A fresh segment without a final result banks the previous one.
        t.ingest("und groß", isFinal: false)
        #expect(t.text == "Ich habe einen neuen Koffer der ist rot und groß")
    }

    @Test("A mark replaces the recognizer's own and needs something said")
    func transcriptPunctuates() throws {
        #expect(SpeechTranscript().punctuated("?") == nil)
        var t = SpeechTranscript()
        t.ingest("Ich glaube.", isFinal: true)
        let next = try #require(t.punctuated(","))
        #expect(next.text == "Ich glaube,")
        var more = next
        more.ingest("dass es regnet", isFinal: true)
        #expect(more.text == "Ich glaube, dass es regnet")
    }

    struct Chat: FilterableChat {
        var mode: ConversationMode
        var jobCompany: String?
    }

    @Test("The chat filter narrows by type and employer, and offers only what's there")
    func filter() {
        let chats = [Chat(mode: .scenario, jobCompany: nil), Chat(mode: .interview, jobCompany: "Charité"),
                     Chat(mode: .interview, jobCompany: " charité "), Chat(mode: .interview, jobCompany: "Siemens"),
                     Chat(mode: .freestyle, jobCompany: nil)]
        #expect(ConversationListFilter.presentModes(chats) == ConversationMode.allCases.filter { [.scenario, .interview, .freestyle].contains($0) })
        #expect(ConversationListFilter.presentCompanies(chats) == ["Charité", "Siemens"])
        let byCompany = ConversationListFilter().toggling(company: "CHARITÉ")
        #expect(byCompany.mode == .interview)
        #expect(chats.filter { byCompany.matches($0) }.count == 2)
        let scenario = byCompany.toggling(mode: .scenario)
        #expect(scenario.company == nil)
        #expect(chats.filter { scenario.matches($0) }.count == 1)
        #expect(!scenario.toggling(mode: .scenario).isActive)
    }

    @Test("A new chat starts from Settings ▸ Conversation; a reopened one reads only this device's")
    func prefs() throws {
        let d = try #require(UserDefaults(suiteName: "chatprefs-\(UUID().uuidString)"))
        var fresh = ConversationConfig(model: MLXModel.allCases.first!)
        ChatPrefs.applyDefaults(to: &fresh, in: d)
        #expect(fresh.level == .a2 && fresh.formality == .du && fresh.inputMode == .speak && fresh.hintCount == 1)
        #expect(fresh.correctionsEnabled && fresh.autoPlay && !fresh.eagerAssist && fresh.genderColors)

        d.set("B1", forKey: ChatPrefs.levelKey)
        d.set(Formality.sie.rawValue, forKey: ChatPrefs.formalityKey)
        d.set(false, forKey: ChatPrefs.correctionsEnabledKey)
        d.set(ChatInputMode.type.rawValue, forKey: ChatPrefs.inputModeKey)
        d.set(3, forKey: ChatPrefs.hintCountKey)
        d.set("Kyle", forKey: ChatPrefs.learnerNameKey)
        var c = ConversationConfig(model: MLXModel.allCases.first!)
        ChatPrefs.applyDefaults(to: &c, in: d)
        #expect(c.level == .b1 && c.formality == .sie && !c.correctionsEnabled && c.inputMode == .type)
        #expect(c.hintCount == 3 && c.learnerName?.isEmpty == false)

        d.set(9, forKey: ChatPrefs.hintCountKey)
        var reopened = ConversationConfig(model: MLXModel.allCases.first!)
        reopened.level = .c1
        ChatPrefs.applyDeviceSettings(to: &reopened, in: d)
        #expect(reopened.hintCount == ChatPrefs.hintCountDefault, "out of range reads as the default")
        #expect(reopened.level == .c1, "a reopened chat keeps its own level")
    }

    @Test("An interview setup trims and caps the posting and details, and keeps round and format")
    func interviewSetup() throws {
        var c = ConversationConfig(model: .gemma4_E2B_german)
        c.mode = .interview
        let posting = "  " + String(repeating: "Aufgaben: Webservices. ", count: 400) + "\n"
        let cap = JobContextBudget.characters(for: .gemma4_E2B_german, memorySaver: false)
        #expect(cap == 4_500)
        #expect(JobContextBudget.characters(for: .gemma4_E2B_german, memorySaver: true) == JobContextBudget.saverCharacters)
        c.setInterview(title: "  Softwareentwickler (m/w/d) ", posting: posting, postingCap: cap,
                       company: " ", location: String(repeating: "x", count: 200),
                       round: .technical, format: .phone)
        #expect(c.jobTitle == "Softwareentwickler (m/w/d)")
        #expect(c.jobContext?.count == cap && c.jobContext?.hasPrefix("Aufgaben") == true)
        #expect(c.jobCompany == nil, "a blank detail is nil")
        #expect(c.jobLocation?.count == ConversationConfig.jobDetailCap)
        #expect(c.interviewRound == .technical && c.interviewFormat == .phone)
        #expect(c.displayTitle == "Softwareentwickler (m/w/d)")
        #expect(ConversationPrompts.systemPrompt(for: c).contains("Webservices"))

        var untitled = ConversationConfig(model: .gemma4_E2B_german)
        untitled.mode = .interview
        untitled.setInterview(title: "", posting: "Kurz.", postingCap: cap, company: "ACME", location: "",
                              round: .screening, format: .video)
        #expect(untitled.displayTitle == "Vorstellungsgespräch" && untitled.jobContext == "Kurz.")
        #expect(JobContextBudget.label(used: 12, cap: 3_000).hasSuffix("000"))
    }

    @Test("The setup's choices: Start needs a deck or a posting, decks become the chat's words, and Start remembers all but the level and an interview's Sie")
    func setupChoices() throws {
        let d = try #require(UserDefaults(suiteName: "setup-\(UUID().uuidString)"))
        d.set("B2", forKey: ChatPrefs.levelKey)
        d.set(true, forKey: ChatPrefs.autoHintsKey)
        var choices = ConversationSetupChoices.defaults(in: d)
        #expect(choices.level == .b2 && choices.autoHints && choices.formality == .du && choices.inputMode == .speak)
        #expect(choices.scenario != .custom, "Surprise me never picks the learner's own scene")

        choices.mode = .decks
        #expect(!choices.canStart(hasPosting: true), "a deck chat needs a deck")
        let reise = ChatDeckWords(id: UUID(), topic: "Reise", words: ["der Zug", "die Fahrkarte"])
        let essen = ChatDeckWords(id: UUID(), topic: "Essen", words: ["das Brot"])
        let other = ChatDeckWords(id: UUID(), topic: "Arbeit", words: ["der Chef"])
        choices.deckIDs = [reise.id, essen.id]
        #expect(choices.canStart(hasPosting: false))
        choices.focus = [.perfekt, .dativ]
        choices.level = .a1
        choices.inputMode = .type
        var c = ConversationConfig(model: .gemma4_E2B_german)
        ChatPrefs.applyDefaults(to: &c, in: d)
        choices.apply(to: &c, decks: [reise, other, essen])
        #expect(c.mode == .decks && c.deckIDs == [reise.id, essen.id] && c.deckLabel == "Reise, Essen")
        #expect(c.deckWords == ["der Zug", "die Fahrkarte", "das Brot"] && c.displayTitle == "Reise, Essen")
        #expect(c.scenario == nil, "only a scenario chat keeps its scenario")
        #expect(c.focusAreas == GrammarFocus.allCases.filter { [.perfekt, .dativ].contains($0) })
        #expect(c.level == .a1 && c.inputMode == .type && c.autoHints)
        #expect(ConversationPrompts.systemPrompt(for: c).contains("Fahrkarte"))

        choices.mode = .scenario
        choices.scenario = .bakery
        choices.apply(to: &c)
        #expect(c.scenario == .bakery && c.deckIDs.isEmpty && c.deckWords.isEmpty)

        choices.mode = .interview
        #expect(!choices.canStart(hasPosting: false) && choices.canStart(hasPosting: true))
        #expect(choices.canStart(hasPosting: false, hasResume: true), "with a résumé the posting is optional")
        choices.formality = ConversationSetupChoices.formality(afterSwitchingTo: .interview, was: .du)
        #expect(choices.formality == .sie)
        #expect(ConversationSetupChoices.formality(afterSwitchingTo: .freestyle, was: .sie) == .sie,
                "leaving an interview keeps what the learner sees")

        ChatPrefs.rememberSetup(choices, in: d)
        #expect(ChatPrefs.formality(in: d) == .du, "an interview's Sie isn't the learner's default")
        #expect(ChatPrefs.inputMode(in: d) == .type && ChatPrefs.level(in: d) == .b2)
        choices.mode = .freestyle
        ChatPrefs.rememberSetup(choices, in: d)
        #expect(ChatPrefs.formality(in: d) == .sie)
    }

    @Test("Stammtisch rides only on a free conversation, with the timer's seconds when it's on")
    func stammtischChoices() {
        var choices = ConversationSetupChoices()
        var c = ConversationConfig(model: .gemma4_E2B_german)
        choices.apply(to: &c)
        #expect(c.stammtisch == nil, "off by default")

        choices.stammtisch = true
        choices.stammtischSeconds = 30
        choices.stammtischNoise = true
        choices.apply(to: &c)
        #expect(c.stammtisch == StammtischOptions(topicEvery: 3, replySeconds: nil, backgroundNoise: true))
        choices.stammtischTimer = true
        choices.apply(to: &c)
        #expect(c.stammtisch?.replySeconds == 30)

        choices.mode = .scenario
        var other = ConversationConfig(model: .gemma4_E2B_german)
        choices.apply(to: &other)
        #expect(other.stammtisch == nil, "a scenario chat has no Stammtisch")
        // A new topic comes every three learner turns.
        #expect(ConversationPrompts.stammtischNote(for: c, learnerTurns: 3, seed: 0) != nil)
        #expect(ConversationPrompts.stammtischNote(for: c, learnerTurns: 2, seed: 0) == nil)
    }

    @Test("The report's deck builder: words per source, the tutor's lines, the suggestion, the cards")
    func reviewDeck() {
        let menu = UUID(), travel = UUID(), cafe = UUID()
        let chat = ChatReportFacts(
            title: "Im Café", createdAt: Date(timeIntervalSince1970: 0), durationSeconds: 125,
            scenario: nil, deckIDs: [menu], modelRaw: MLXModel.gemma4_E2B_german.rawValue,
            savedVocab: [SavedVocabItem(german: "die Gabel", english: "the fork")],
            turns: [
                .init(sortOrder: 1, isUser: true, text: "Ich möchte einen Kaffee.", targetWordsUsed: ["Kaffee", "bestellen"]),
                .init(sortOrder: 0, isUser: false, text: "Was darf es sein?"),
                .init(sortOrder: 2, isUser: true, text: "Und Kaffee.", targetWordsUsed: ["kaffee", "die Rechnung"]),
            ])
        #expect(chat.durationLabel == "2:05")
        #expect(chat.transcript == "PARTNER: Was darf es sein?\nSTUDENT: Ich möchte einen Kaffee.\nSTUDENT: Und Kaffee.",
                "sorted by turn")

        #expect(ReviewWordSource.available(hasSavedWords: false) == [.aiReview, .saidPlusAI, .saidOnly])
        #expect(ReviewWordSource.available(hasSavedWords: true).first == .saved)
        #expect(ChatReviewDeck.savedWords(chat.savedVocab).map(\.german) == ["die Gabel"])

        let said = ChatReviewDeck.saidWords(chat.turns, translations: ["kaffee": "coffee"])
        #expect(said.map(\.german) == ["Kaffee", "bestellen", "die Rechnung"], "each once, in order")
        #expect(said.map(\.english) == ["coffee", "", ""])

        let ai = ChatReviewDeck.parsePairs("""
            <think>hmm</think>
            1. die Rechnung = the bill
            - das Trinkgeld — the tip
            * KAFFEE = coffee
            nonsense line
            x = too short
            die Rechnung = again
            """, limit: 10)
        #expect(ai.map(\.german) == ["die Rechnung", "das Trinkgeld", "KAFFEE"])
        #expect(ai.map(\.english) == ["the bill", "the tip", "coffee"])
        #expect(ChatReviewDeck.parsePairs("a1 = b\nder Zug = the train\ndie Bahn = the railway", limit: 1).map(\.german) == ["der Zug"])
        #expect(ChatReviewDeck.merged(said: said, ai: ai).map(\.german)
                == ["Kaffee", "bestellen", "die Rechnung", "das Trinkgeld"])
        #expect(ChatReviewDeck.extractionPrompt(count: 5).contains("up to 5"))
        #expect(ChatReviewDeck.extractionTokens(count: 10) == 340)

        // The chat's own deck first (the biggest), else a topic sharing a word with the title.
        let decks = [ChatDeckChoice(id: travel, topic: "Reise", wordCount: 40),
                     ChatDeckChoice(id: cafe, topic: "Café und Restaurant", wordCount: 3),
                     ChatDeckChoice(id: menu, topic: "Speisekarte", wordCount: 12)]
        #expect(ChatReviewDeck.suggestedDeck(among: decks, for: chat)?.id == menu)
        var loose = chat
        loose.deckIDs = []
        #expect(ChatReviewDeck.suggestedDeck(among: decks, for: loose)?.id == cafe)
        loose.title = "Am Bahnhof"
        #expect(ChatReviewDeck.suggestedDeck(among: decks, for: loose) == nil)
        #expect(ChatReviewDeck.deckName("  ", title: "Im Café") == "Gespräch: Im Café")
        #expect(ChatReviewDeck.deckName(" Mein Café ", title: "x") == "Mein Café")

        // Merging skips what the deck has and numbers after its last card; nouns keep the article apart.
        let words = [ReviewWord(german: "die Rechnung", english: "the bill", selected: true),
                     ReviewWord(german: "Kaffee", english: "coffee", selected: true),
                     ReviewWord(german: "Wie viel kostet das?", english: "How much is it?", selected: true)]
        let added = ChatReviewDeck.cards(words, mergingInto: ["der Kaffee"], lastOrder: 7)
        #expect(added.map(\.german) == ["Rechnung", "Wie viel kostet das?"])
        #expect(added.map(\.sortOrder) == [8, 9])
        #expect(added.first?.article == "die" && added.last?.wordType == CardKind.phrase)
        #expect(ChatReviewDeck.addedSummary(0, deck: "Café") == "Those words are already in “Café”.")
        #expect(ChatReviewDeck.addedSummary(1, deck: "Café") == "Added 1 word to “Café”.")

        let made = ChatReviewDeck.newDeckRecords(words, name: "Gespräch: Im Café")
        #expect(made.deck.generatorRaw == "conversation" && DeckKind(generatorRaw: "conversation").isBrowsableContent)
        #expect(made.deck.wordCount == 3 && made.deck.includeGender && !made.deck.includeExamples)
        #expect(made.cards.map(\.sortOrder) == [0, 1, 2] && made.cards.allSatisfy { $0.deck == made.deck.id })
        #expect(made.cards[0].germanWord == "Rechnung" && made.cards[0].article == "die")
        #expect(ChatReviewDeck.createdSummary(3, deck: "X") == "Created “X” with 3 cards.")
    }

    @Test("A saved chat reads into the report's facts")
    func reportFactsFromRecords() {
        let id = UUID()
        var chat = ChatConversationRecord(id: id, modelRaw: MLXModel.gemma4_E2B_german.rawValue)
        chat.title = "Beim Bäcker"
        chat.durationSeconds = 61
        chat.scenarioRaw = ConversationScenario.bakery.rawValue
        let deck = UUID()
        chat.deckIDsRaw = [deck.uuidString, "not an id"]
        chat.savedVocab = try? SyncJSON(data: JSONEncoder().encode([SavedVocabItem(german: "das Brötchen", english: "the roll")]))
        var said = ChatMessageRecord(conversation: id, roleRaw: "user", text: "Zwei Brötchen, bitte.", sortOrder: 1)
        said.targetWordsUsed = ["Brötchen"]
        let asked = ChatMessageRecord(conversation: id, roleRaw: "assistant", text: "Was darf es sein?", sortOrder: 0)
        let facts = ChatReportFacts(record: chat, messages: [said, asked])
        #expect(facts.title == "Beim Bäcker" && facts.durationLabel == "1:01" && facts.scenario == .bakery)
        #expect(facts.deckIDs == [deck])
        #expect(facts.savedVocab.map(\.german) == ["das Brötchen"])
        #expect(facts.turns.map(\.isUser) == [false, true] && facts.turns[1].targetWordsUsed == ["Brötchen"])
    }
}
