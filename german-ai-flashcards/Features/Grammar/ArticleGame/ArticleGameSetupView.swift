//
//  ArticleGameSetupView.swift
//  german-ai-flashcards
//
//  The der/die/das launcher: pick where the nouns come from — bundled Goethe lists, a random
//  shuffle of the on-device dictionary, words the coach knows you're learning, your own saved
//  decks, or an AI-generated topic — and start a round through the shared `ActivityRouter`.
//  The progress strip on top reads the persisted `ArticleRound` / `ArticleWordStat` history,
//  and the toolbar's question mark opens the gender-rules cheat sheet. The sections are shared
//  with the Android app (ArticleGameSetupSections.swift); this view reads SwiftData and adds the
//  AI topic.
//

import SwiftUI
import SwiftData

struct ArticleGameSetupView: View {
    var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    @Query(sort: \SavedDeck.createdAt, order: .reverse) private var decks: [SavedDeck]
    @Query(sort: \ArticleRound.date, order: .reverse) private var rounds: [ArticleRound]
    @Query private var wordStats: [ArticleWordStat]
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext

    @AppStorage("articleGame.questionCount") private var questionCount = 10
    @AppStorage("articleGame.trickyFirst") private var trickyFirst = true

    @FocusState private var isTopicFieldFocused: Bool
    @State private var topicText = ""
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var showRules = false

    /// Sources resolved once per appearance (dictionary lookups + deck decodes off the hot path).
    @State private var learnerQuestions: [ArticleQuestion] = []
    @State private var deckPools: [ArticleDeckPool] = []
    @State private var sourcesResolved = false

    private var trickyCount: Int { wordStats.filter(\.isTricky).count }

    var body: some View {
        List {
            if !rounds.isEmpty {
                ArticleProgressSection(
                    rounds: rounds.count,
                    accuracy: ArticleRoundRules.recentAccuracy(rounds),
                    trickyCount: trickyCount,
                    onDrillTricky: {
                        let pool = ArticleGameService.trickyQuestions(in: modelContext)
                        launch(topic: "Tricky Nouns", pool: pool, trickyBias: false)
                    }
                )
                .themedListRow()
            }
            ArticleOptionsSection(questionCount: $questionCount, trickyFirst: $trickyFirst).themedListRow()
            ArticleGoetheSection { level in
                launch(topic: "Goethe \(level.rawValue)", pool: ArticleGameService.goetheQuestions(level: level))
            }
            .themedListRow()
            ArticleDictionarySection {
                // Oversample so the round stays fresh; tricky bias mixes your misses back in.
                let pool = ArticleGameService.wiktionaryQuestions(count: questionCount * 2)
                    + (trickyFirst ? ArticleGameService.trickyQuestions(in: modelContext) : [])
                launch(topic: "Dictionary Shuffle", pool: pool)
            }
            .themedListRow()
            if !learnerQuestions.isEmpty {
                ArticleLearnerSection(nounCount: learnerQuestions.count) {
                    launch(topic: "Your Words", pool: learnerQuestions)
                }
                .themedListRow()
            }
            if !deckPools.isEmpty {
                ArticleDeckSection(pools: deckPools) { pool in
                    launch(topic: pool.topic, pool: pool.questions)
                }
                .themedListRow()
            }
            aiSection.themedListRow()

            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Der · Die · Das")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showRules = true
                } label: {
                    Image(systemName: "questionmark.circle")
                }
            }
        }
        .sheet(isPresented: $showRules) {
            ArticleRulesSheet()
        }
        .task {
            guard !sourcesResolved else { return }
            learnerQuestions = ArticleGameService.learnerWordQuestions(in: modelContext)
            deckPools = decks
                .filter { $0.isBrowsableContent && $0.cards.count >= ArticleGameService.minQuestions }
                .compactMap { deck in
                    let questions = ArticleGameService.deckQuestions(from: deck)
                    guard questions.count >= ArticleGameService.minQuestions else { return nil }
                    return ArticleDeckPool(id: deck.id, topic: deck.topic, questions: questions)
                }
            sourcesResolved = true
        }
    }

    // MARK: - AI topic

    private var trimmedTopic: String {
        topicText.trimmingCharacters(in: .whitespaces)
    }

    private var aiSection: some View {
        Section {
            ModelPickerButton(
                selection: Binding(
                    get: { modelManager.selectedMLXModel },
                    set: { modelManager.selectedMLXModel = $0 }
                ),
                modelManager: modelManager,
                mlxService: mlxService
            )

            TextField("e.g. kitchen, animals, my office…", text: $topicText)
                .focused($isTopicFieldFocused)
                .onSubmit { isTopicFieldFocused = false }

            if isGenerating {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Collecting nouns…")
                            .font(.subheadline.weight(.medium))
                        if mlxService.streamingTokenCount > 0 {
                            Text("\(mlxService.streamingTokenCount) tokens")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Stop") {
                        mlxService.isStopRequested = true
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                }
                .padding(.vertical, 4)
            } else {
                Button(action: generate) {
                    Label("Generate a \(questionCount)-Noun Round", systemImage: "sparkles")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .disabled(trimmedTopic.isEmpty || !mlxService.isModelLoaded)
            }
        } header: {
            Text("Make Your Own Topic")
        } footer: {
            if !mlxService.isModelLoaded {
                Text("Select and load a model above to generate topic nouns.")
            } else {
                Text("The AI picks nouns for your topic; every article is checked against the dictionary before play.")
            }
        }
    }

    private func generate() {
        isTopicFieldFocused = false
        errorMessage = nil
        isGenerating = true
        let model = modelManager.selectedMLXModel
        let topic = trimmedTopic
        let count = questionCount

        Task {
            // Auto-load on a model switch (mirrors GenerationCoordinator.generateWithMLX).
            if !mlxService.isModelLoaded || mlxService.currentModel != model {
                await mlxService.loadModel(model)
                guard mlxService.isModelLoaded else {
                    errorMessage = mlxService.loadError ?? "Failed to load model."
                    isGenerating = false
                    return
                }
            }
            do {
                let questions = try await mlxService.generateArticleNouns(
                    topic: topic,
                    count: count,
                    model: model
                )
                isGenerating = false
                guard questions.count >= ArticleGameService.minQuestions else {
                    errorMessage = "The model couldn't produce enough usable nouns — try again or pick a different topic."
                    return
                }
                launch(topic: topic, pool: questions, trickyBias: false)
            } catch {
                isGenerating = false
                errorMessage = "Generation failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Launch

    private func launch(topic: String, pool: [ArticleQuestion], trickyBias: Bool? = nil) {
        guard let session = ArticleGameService.session(
            topic: topic,
            pool: pool,
            count: questionCount,
            trickyFirst: trickyBias ?? trickyFirst,
            in: modelContext
        ) else {
            errorMessage = "Not enough nouns with articles in this source for a round."
            return
        }
        errorMessage = nil
        router.launch(.articleGame(session))
    }
}
