//
//  ConversationSetupChoices.swift
//  german-ai-flashcards
//
//  The per-chat choices of the "New Conversation" screen and the rules both apps apply to them:
//  when Start is allowed, what a choice does to the chat's `ConversationConfig`, and which
//  choices become the next chat's defaults. Foundation only and shared with the Android app
//  (DieKarteiCore): iOS's `ConversationSetupView` and Android's `GespraechView` both go through it.
//

import Foundation

/// A deck a From Decks chat can practise, as the setup's deck row shows it (iOS `SavedDeck`,
/// Android `DeckRecord`).
struct ChatDeckChoice: Identifiable, Hashable {
    var id: UUID
    var topic: String
    var wordCount: Int
    /// The logo of the model that made the deck (`DeckRowFacts.logoName`).
    var logoName: String? = nil
}

/// A chosen deck's words, which the tutor weaves into a From Decks chat.
struct ChatDeckWords: Equatable {
    var id: UUID
    var topic: String
    var words: [String]
}

/// What the learner picked for this one chat, before Start.
struct ConversationSetupChoices: Equatable {
    var mode: ConversationMode = .freestyle
    var deckIDs: Set<UUID> = []
    var scenario: ConversationScenario = .smallTalk
    var customScenario = ""
    var focus: Set<GrammarFocus> = []
    var level: CEFRLevel = .a2
    var formality: Formality = .du
    var inputMode: ChatInputMode = .speak
    var autoHints = false
    /// Stammtisch (a free conversation only): quick turns and app-driven topic changes, with an
    /// optional reply timer and background noise under the tutor's voice.
    var stammtisch = false
    var stammtischTimer = false
    var stammtischSeconds = 20
    var stammtischNoise = false

    /// A new setup screen's starting point: the learner's level, du/Sie, Speak/Type and hints
    /// from Settings, and a random scenario (iOS `loadDefaults`).
    static func defaults(in d: UserDefaults = SharedDefaults.store) -> ConversationSetupChoices {
        var c = ConversationSetupChoices()
        c.level = ChatPrefs.level(in: d)
        c.formality = ChatPrefs.formality(in: d)
        c.inputMode = ChatPrefs.inputMode(in: d)
        c.autoHints = ChatPrefs.bool(ChatPrefs.autoHintsKey, ChatPrefs.autoHintsDefault, in: d)
        c.scenario = ConversationScenario.random()
        return c
    }

    /// Start needs a deck for a deck chat, and a posting (or, on iOS, the résumé) for an interview.
    func canStart(hasPosting: Bool, hasResume: Bool = false) -> Bool {
        switch mode {
        case .decks: return !deckIDs.isEmpty
        case .interview: return hasPosting || hasResume
        default: return true
        }
    }

    /// The du/Sie to show after the type changes: interviews are formal by convention (the
    /// learner can still switch back).
    static func formality(afterSwitchingTo mode: ConversationMode, was current: Formality) -> Formality {
        mode == .interview ? .sie : current
    }

    /// Whether Start keeps this chat's du/Sie as the next chat's default. An interview's Sie is
    /// the convention, not the learner's choice, so it isn't.
    var remembersFormality: Bool { mode != .interview }

    /// These choices onto a config that already holds Settings ▸ Conversation
    /// (`ChatPrefs.applyDefaults`). `decks` are the chosen decks in the order the list showed
    /// them; any not in `deckIDs` are left out. The interview's posting and the phrases are each
    /// set by their own step.
    func apply(to c: inout ConversationConfig, decks: [ChatDeckWords] = []) {
        c.mode = mode
        let chosen = decks.filter { deckIDs.contains($0.id) }
        c.deckIDs = chosen.map { $0.id }
        c.deckLabel = chosen.map { $0.topic }.joined(separator: ", ")
        c.deckWords = chosen.flatMap { $0.words }
        c.scenario = mode == .scenario ? scenario : nil
        c.customScenario = customScenario
        c.focusAreas = GrammarFocus.allCases.filter { focus.contains($0) }
        c.level = level
        c.formality = formality
        c.inputMode = inputMode
        c.autoHints = autoHints
        if let options = stammtischOptions { c.stammtisch = options }
    }

    /// Stammtisch's options for the chat: a new topic every three learner turns, the timer's
    /// seconds when it's on. Nil unless it's a free conversation with Stammtisch on.
    var stammtischOptions: StammtischOptions? {
        guard mode == .freestyle, stammtisch else { return nil }
        return StammtischOptions(topicEvery: 3, replySeconds: stammtischTimer ? stammtischSeconds : nil,
                                 backgroundNoise: stammtischNoise)
    }
}

extension ChatPrefs {
    /// What Start writes back as the next chat's defaults: hints, Speak/Type and (except for an
    /// interview) du/Sie. The level is deliberately not among them: it's the app-wide anchor
    /// (Settings ▸ Your Level, the placement check), and one easier chat mustn't demote the
    /// learner everywhere.
    static func rememberSetup(_ choices: ConversationSetupChoices, in d: UserDefaults = SharedDefaults.store) {
        d.set(choices.autoHints, forKey: autoHintsKey)
        d.set(choices.inputMode.rawValue, forKey: inputModeKey)
        if choices.remembersFormality {
            d.set(choices.formality.rawValue, forKey: formalityKey)
        }
    }
}
