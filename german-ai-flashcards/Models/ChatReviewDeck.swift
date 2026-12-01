//
//  ChatReviewDeck.swift
//  german-ai-flashcards
//
//  The chat report's "Build a flashcard deck from this chat" (`ReviewDeckView`): where the words
//  come from, what each source gives, the tutor's pick (its prompt and parser), the deck the words
//  seem to belong to, and the cards a save makes. Foundation only and shared with the Android app
//  (DieKarteiCore): both apps run the same `ReviewDeckView` file over it, each with its own deck
//  store (`ReviewDeckStore`).
//

import Foundation

/// A finished chat as its report and the deck builder read it: iOS's `ChatConversation`, Android's
/// saved `ChatConversationRecord` with its messages.
struct ChatReportFacts {
    struct Turn: Equatable {
        var sortOrder: Int
        var isUser: Bool
        var text: String
        /// The chat's deck words this turn used (`targetWordsUsed`).
        var targetWordsUsed: [String] = []
    }

    var title: String
    var createdAt: Date
    var durationSeconds: Int
    var scenario: ConversationScenario?
    /// The decks a From Decks chat practised.
    var deckIDs: Set<UUID>
    /// `MLXModel.rawValue` of the tutor the chat ran on.
    var modelRaw: String
    var savedVocab: [SavedVocabItem]
    /// Every turn, in order.
    var turns: [Turn]

    /// "m:ss", as the list rows show it.
    var durationLabel: String { ConversationRowFacts.durationLabel(durationSeconds) }
    var model: MLXModel? { MLXModel(rawValue: modelRaw) }
    /// The chat as the tutor reads it ("STUDENT: …", "PARTNER: …").
    var transcript: String {
        ConversationPrompts.transcript(lines: turns.map { (sortOrder: $0.sortOrder, isUser: $0.isUser, text: $0.text) })
    }
}

extension ChatReportFacts {
    /// Android: a saved chat and its messages (`ChatHistory`).
    init(record: ChatConversationRecord, messages: [ChatMessageRecord]) {
        let vocab = (try? record.savedVocab?.decoded(as: [SavedVocabItem].self)) ?? []
        self.init(
            title: record.title,
            createdAt: record.createdAt,
            durationSeconds: record.durationSeconds,
            scenario: record.scenarioRaw.flatMap { ConversationScenario(rawValue: $0) },
            deckIDs: Set(record.deckIDsRaw.compactMap { UUID(uuidString: $0) }),
            modelRaw: record.modelRaw,
            savedVocab: vocab,
            turns: messages.sorted { $0.sortOrder < $1.sortOrder }.map {
                Turn(sortOrder: $0.sortOrder, isUser: $0.roleRaw == ChatRole.user.rawValue, text: $0.text,
                     targetWordsUsed: $0.targetWordsUsed)
            }
        )
    }
}

/// A candidate word for the review deck.
struct ReviewWord: Identifiable {
    let id = UUID()
    let german: String
    let english: String
    var selected: Bool
}

/// Where the deck builder's words come from (the picker's segments).
enum ReviewWordSource: String, CaseIterable, Identifiable {
    case saved      = "I saved"
    case aiReview   = "AI picks"
    case saidPlusAI = "Said + AI"
    case saidOnly   = "I said"
    var id: String { rawValue }
    var usesAI: Bool { self == .aiReview || self == .saidPlusAI }
    var subtitle: String {
        switch self {
        case .saved:      "Words you tapped and saved during the chat"
        case .aiReview:   "The model picks useful words from the whole chat"
        case .saidPlusAI: "Words you used, plus the model's picks"
        case .saidOnly:   "Only deck words you actually used"
        }
    }

    /// "I saved" only when the chat has saved words.
    static func available(hasSavedWords: Bool) -> [ReviewWordSource] {
        allCases.filter { $0 != .saved || hasSavedWords }
    }
}

/// The learner's decks as the deck builder reads and fills them: iOS's SwiftData decks, Android's
/// `DeckLibrary`.
@MainActor
protocol ReviewDeckStore: AnyObject {
    /// The decks words can go into (`isBrowsableContent`), newest first, with their card counts.
    func reviewDeckChoices() -> [ChatDeckChoice]
    /// German (lowercased) → English over every deck's cards, newest deck first; the first wins.
    func reviewDeckTranslations() -> [String: String]
    /// The chosen words onto the end of a deck, skipping any it has: how many went in and the
    /// deck's topic. Nil when the deck is gone.
    func addCards(_ words: [ReviewWord], toDeck id: UUID) -> (added: Int, topic: String)?
    /// A new deck made by `generator` holding the chosen words: its card count and topic.
    func createDeck(named topic: String, words: [ReviewWord], generator: String) -> (count: Int, topic: String)
}

extension ReviewDeckStore {
    /// The chosen words onto the end of a deck, skipping any it has; the summary line. Nil when
    /// the deck is gone.
    func addReviewWords(_ words: [ReviewWord], toDeck id: UUID) -> String? {
        addCards(words, toDeck: id).map { ChatReviewDeck.addedSummary($0.added, deck: $0.topic) }
    }

    /// A new deck ("conversation") holding the chosen words; the summary line.
    func createReviewDeck(named topic: String, words: [ReviewWord]) -> String {
        let made = createDeck(named: topic, words: words, generator: ChatReviewDeck.generator)
        return ChatReviewDeck.createdSummary(made.count, deck: made.topic)
    }
}

enum ChatReviewDeck {
    /// The generator of a deck made from a chat (`DeckKind.conversation`).
    static let generator = "conversation"
    /// What the AI-pick segments offer.
    static let suggestionCounts = [5, 10, 15, 20]

    /// A card the save makes: the German split as `CardKind` stores it.
    struct Card: Equatable {
        var german: String
        var english: String
        var wordType: String?
        var article: String?
        var sortOrder: Int
    }

    // MARK: Words

    /// The words the learner tapped and saved during the chat, all ticked.
    static func savedWords(_ vocab: [SavedVocabItem]) -> [ReviewWord] {
        vocab.map { ReviewWord(german: $0.german, english: $0.english, selected: true) }
    }

    /// The deck words the learner used, in the order they came up, each once, with the English
    /// from `translations` (lowercased German → English) when a deck has the word.
    static func saidWords(_ turns: [ChatReportFacts.Turn], translations: [String: String]) -> [ReviewWord] {
        var seen = Set<String>()
        var result: [ReviewWord] = []
        for turn in turns {
            for word in turn.targetWordsUsed {
                let key = word.lowercased()
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                result.append(ReviewWord(german: word, english: translations[key] ?? "", selected: true))
            }
        }
        return result
    }

    /// "Said + AI": the said words, then the tutor's picks the learner didn't say.
    static func merged(said: [ReviewWord], ai: [ReviewWord]) -> [ReviewWord] {
        var merged = said
        let have = Set(said.map { $0.german.lowercased() })
        for word in ai where !have.contains(word.german.lowercased()) { merged.append(word) }
        return merged
    }

    // MARK: The tutor's pick

    static func extractionPrompt(count: Int) -> String {
        """
        Extract up to \(count) useful German words or short phrases from this conversation transcript that the STUDENT should review. \
        Prefer words the student struggled with or that were new to them. For each, give the German word and a natural English translation. \
        Reply with ONE per line in EXACTLY this format and nothing else:
        german = english
        """
    }

    static func extractionTokens(count: Int) -> Int { 60 + count * 28 }

    /// "german = english" lines (also " - " or " — "), list marks trimmed, each German once.
    static func parsePairs(_ raw: String, limit: Int) -> [ReviewWord] {
        let cleaned = ConversationPrompts.stripThinkBlocks(raw)
        var result: [ReviewWord] = []
        var seen = Set<String>()
        for line in cleaned.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let sep = trimmed.range(of: "=") ?? trimmed.range(of: " - ") ?? trimmed.range(of: " — ") else { continue }
            var german = String(trimmed[..<sep.lowerBound]).trimmingCharacters(in: .whitespaces)
            german = german.trimmingCharacters(in: CharacterSet(charactersIn: "-•*0123456789. )"))
            let english = String(trimmed[sep.upperBound...]).trimmingCharacters(in: .whitespaces)
            guard german.count >= 2, !english.isEmpty else { continue }
            let key = german.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(ReviewWord(german: german, english: english, selected: true))
            if result.count >= limit { break }
        }
        return result
    }

    // MARK: Where the words go

    /// A deck the words likely belong to: the biggest of the chat's own decks, else one whose
    /// topic shares a word (four letters or more) with the chat's title or scenario.
    static func suggestedDeck(among decks: [ChatDeckChoice], for chat: ChatReportFacts) -> ChatDeckChoice? {
        let sourceDecks = decks.filter { chat.deckIDs.contains($0.id) }
        if let best = sourceDecks.max(by: { $0.wordCount < $1.wordCount }) { return best }

        let keywords = Set(
            keywords(of: chat.title)
            + keywords(of: chat.scenario?.germanTitle ?? "")
            + keywords(of: chat.scenario?.englishDescription ?? "")
        )
        guard !keywords.isEmpty else { return nil }
        return decks.first { !Set(Self.keywords(of: $0.topic)).isDisjoint(with: keywords) }
    }

    static func keywords(of s: String) -> [String] {
        s.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count >= 4 }
    }

    /// The name field's starting text.
    static func defaultDeckName(title: String) -> String { "Gespräch: \(title)" }

    /// The typed name, or the default when it's blank.
    static func deckName(_ typed: String, title: String) -> String {
        let name = typed.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? defaultDeckName(title: title) : name
    }

    // MARK: Cards

    /// A new deck's cards: every chosen word, in order.
    static func newDeckCards(_ words: [ReviewWord]) -> [Card] {
        words.enumerated().map { card($0.element, order: $0.offset) }
    }

    /// Merging into a deck: the chosen words it doesn't have (by `CardKind.matchKey`), numbered
    /// after its last card.
    static func cards(_ words: [ReviewWord], mergingInto existing: [String], lastOrder: Int?) -> [Card] {
        let have = Set(existing.map(CardKind.matchKey))
        var order = (lastOrder ?? -1) + 1
        var cards: [Card] = []
        for word in words where !have.contains(CardKind.matchKey(word.german)) {
            cards.append(card(word, order: order))
            order += 1
        }
        return cards
    }

    static func addedSummary(_ added: Int, deck: String) -> String {
        added == 0
            ? "Those words are already in “\(deck)”."
            : "Added \(added) word\(added == 1 ? "" : "s") to “\(deck)”."
    }

    static func createdSummary(_ count: Int, deck: String) -> String {
        "Created “\(deck)” with \(count) card\(count == 1 ? "" : "s")."
    }

    private static func card(_ word: ReviewWord, order: Int) -> Card {
        let split = CardKind.split(word.german)
        return Card(german: split.word, english: word.english, wordType: split.wordType, article: split.article,
                    sortOrder: order)
    }

    /// Android: the records of a new deck made from a chat (iOS `SavedDeck(… vocabCards:)`,
    /// generator "conversation", gender shown when any card has an article).
    static func newDeckRecords(_ words: [ReviewWord], name: String, generator: String = ChatReviewDeck.generator,
                               createdAt: Date = Date(), id: UUID = UUID()) -> (deck: DeckRecord, cards: [CardRecord]) {
        let cards = newDeckCards(words)
        var deck = DeckRecord(id: id, topic: name, generatorRaw: generator, createdAt: createdAt)
        deck.wordCount = cards.count
        deck.includeExamples = false
        deck.includeGender = cards.contains { $0.article != nil }
        return (deck, cards.map { record($0, deck: id) })
    }

    static func record(_ card: Card, deck: UUID, id: UUID = UUID()) -> CardRecord {
        var record = CardRecord(id: id, deck: deck, germanWord: card.german, englishTranslation: card.english,
                                sortOrder: card.sortOrder)
        record.wordType = card.wordType
        record.article = card.article
        return record
    }
}
