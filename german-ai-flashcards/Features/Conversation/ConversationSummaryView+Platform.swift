import SwiftUI
import SwiftData

// iOS's half of the shared chat report (`ConversationSummaryView`, `ReviewDeckView`): the report's
// old initializer over a SwiftData chat, the deck builder on this app's tutor and SwiftData decks.
// Android's file of the same name has its own `ReviewDeckDestination`.

extension ConversationSummaryView {
    init(conversation: ChatConversation, summary: ConversationSummary, mlxService: MLXGenerationService?,
         modelManager: MLXModelManager?, onDone: @escaping () -> Void) {
        let facts = conversation.reportFacts
        self.init(conversation: facts, summary: summary,
                  deckBuilder: ReviewDeckDestination(conversation: facts, mlxService: mlxService, modelManager: modelManager),
                  onDone: onDone)
    }
}

/// "Build a flashcard deck from this chat": the shared `ReviewDeckView` on the MLX tutor and the
/// SwiftData decks.
struct ReviewDeckDestination: View {
    let conversation: ChatReportFacts
    var mlxService: MLXGenerationService?
    var modelManager: MLXModelManager?

    @Environment(\.modelContext) private var modelContext

    var isAvailable: Bool { mlxService != nil }

    var body: some View {
        // The chat may have synced from a device with a tutor this one hasn't got.
        let model = ModelHandoff.current(original: conversation.model,
                                         pick: modelManager?.selectedChatModel ?? .hero).model
        ReviewDeckView(conversation: conversation, tutor: mlxService, model: model,
                       store: SwiftDataReviewDeckStore(context: modelContext))
    }
}

extension View {
    /// The deck builder's source picker: segments on iOS.
    func reviewSourcePickerStyle() -> some View {
        pickerStyle(.segmented)
    }
}

extension ChatConversation {
    /// What the report and the deck builder read of this chat.
    var reportFacts: ChatReportFacts {
        ChatReportFacts(
            title: title,
            createdAt: createdAt,
            durationSeconds: durationSeconds,
            scenario: scenario,
            deckIDs: Set(deckIDsRaw.compactMap { UUID(uuidString: $0) }),
            modelRaw: modelRaw,
            savedVocab: savedVocab,
            turns: sortedMessages.map {
                ChatReportFacts.Turn(sortOrder: $0.sortOrder, isUser: $0.isUser, text: $0.text,
                                     targetWordsUsed: $0.targetWordsUsed)
            }
        )
    }
}

/// The deck builder's decks on iOS: SwiftData `SavedDeck`s, newest first (what its `@Query` read).
@MainActor
final class SwiftDataReviewDeckStore: ReviewDeckStore {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    private func allDecks() -> [SavedDeck] {
        let descriptor = FetchDescriptor<SavedDeck>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func reviewDeckChoices() -> [ChatDeckChoice] {
        allDecks().filter(\.isBrowsableContent).map {
            ChatDeckChoice(id: $0.id, topic: $0.topic, wordCount: $0.cards.count)
        }
    }

    func reviewDeckTranslations() -> [String: String] {
        var dict: [String: String] = [:]
        for deck in allDecks() {
            for card in deck.cards where dict[card.germanWord.lowercased()] == nil {
                dict[card.germanWord.lowercased()] = card.englishTranslation
            }
        }
        return dict
    }

    func addReviewWords(_ words: [ReviewWord], toDeck id: UUID) -> String? {
        guard let deck = allDecks().first(where: { $0.id == id && $0.isBrowsableContent }) else { return nil }
        let cards = ChatReviewDeck.cards(words, mergingInto: deck.cards.map(\.germanWord),
                                         lastOrder: deck.cards.map(\.sortOrder).max())
        for made in cards {
            let card = SavedCard(
                germanWord: made.german,
                englishTranslation: made.english,
                wordType: made.wordType,
                article: made.article,
                sortOrder: made.sortOrder
            )
            card.deck = deck
            deck.cards.append(card)
            context.insert(card)
        }
        deck.wordCount = deck.cards.count
        try? context.save()
        return ChatReviewDeck.addedSummary(cards.count, deck: deck.topic)
    }

    func createReviewDeck(named topic: String, words: [ReviewWord]) -> String {
        let vocab = ChatReviewDeck.newDeckCards(words).map { made in
            VocabCard(
                germanWord: made.german,
                englishTranslation: made.english,
                wordType: made.wordType,
                article: made.article,
                exampleSentence: nil,
                conjugations: nil
            )
        }
        let deck = SavedDeck(
            topic: topic,
            wordCount: vocab.count,
            includeExamples: false,
            includeGender: vocab.contains { $0.article != nil },
            vocabCards: vocab
        )
        deck.generatorRaw = ChatReviewDeck.generator
        context.insert(deck)
        try? context.save()
        return ChatReviewDeck.createdSummary(vocab.count, deck: deck.topic)
    }
}

#Preview("Report · record streak") {
    let config = ConversationConfig(model: .hero)
    let summary = ConversationSummary(
        strengths: ["Natural word order in main clauses", "Good use of scenario vocabulary"],
        improvements: ["Watch the case after \"mit\""],
        patternNote: "Dative endings slip when the sentence gets long.",
        wordsPracticed: ["die Gabel", "bestellen"],
        correctionCount: 2,
        selfCorrections: 1,
        hintsUsed: 1,
        translationsUsed: 0,
        phraseHelperUsed: 0,
        spacedReviews: nil,
        bestUnaidedStreak: 4,
        unaidedStreakIsRecord: true,
        turnCount: 9,
        generatedAt: .now,
        rawText: nil
    )
    return ConversationSummaryView(
        conversation: ChatConversation(config: config),
        summary: summary,
        mlxService: nil,
        modelManager: nil,
        onDone: {}
    )
    .inMemoryModelContainer(for: [ChatConversation.self])
}
