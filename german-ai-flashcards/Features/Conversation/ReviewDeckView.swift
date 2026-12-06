import SwiftUI

/// Build a flashcard deck from a conversation: choose where the words come from, pick which
/// to keep and how many, then start a new deck or merge into an existing one (smartly suggested).
///
/// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). The
/// rules are the core's `ChatReviewDeck`; the tutor is the shared `TutorGenerating`; the decks come
/// from each app's `ReviewDeckStore` (iOS SwiftData, Android `DeckLibrary`), handed in by
/// `ReviewDeckDestination` in `ConversationSummaryView+Platform.swift`.
struct ReviewDeckView: View {
    let conversation: ChatReportFacts
    /// The tutor that picks words; nil when there's none to ask.
    var tutor: (any TutorGenerating)?
    /// The model it picks with.
    var model: MLXModel?
    let store: any ReviewDeckStore

    @Environment(\.dismiss) var dismiss

    @State var source: ReviewWordSource = .aiReview
    @State var count: Int = 10
    @State var words: [ReviewWord] = []
    @State var loading = false
    @State var errorText: String?
    @State var selectedDeckID: UUID?          // nil == new deck
    @State var newDeckName: String = ""
    @State var savedSummary: String?
    @State var didInit = false
    /// The learner's decks, read as the screen opens.
    @State var existingDecks: [ChatDeckChoice]

    init(conversation: ChatReportFacts, tutor: (any TutorGenerating)? = nil, model: MLXModel? = nil,
         store: any ReviewDeckStore) {
        self.conversation = conversation
        self.tutor = tutor
        self.model = model
        self.store = store
        // Before the first draw: a Picker whose ForEach grows after it first drew crashed Android
        // (index out of range in SkipUI's picker content).
        _existingDecks = State(initialValue: store.reviewDeckChoices())
    }

    /// Hide the "saved" option unless the chat actually has saved words.
    private var availableSources: [ReviewWordSource] {
        ReviewWordSource.available(hasSavedWords: !conversation.savedVocab.isEmpty)
    }

    private var selectedCount: Int { words.filter(\.selected).count }

    var body: some View {
        Form {
            if let savedSummary {
                Section {
                    Label(savedSummary, decorativeSystemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Button("Done") { dismiss() }
                }
                .themedListRow()
            } else {
                sourceSection.themedListRow()
                wordsSection.themedListRow()
                destinationSection.themedListRow()
                saveSection.themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Review deck")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(source.rawValue)-\(count)") {
            await rebuild()
        }
        .onAppear(perform: initDefaultsOnce)
    }

    // MARK: - Sections

    private var sourceSection: some View {
        Section {
            Picker("Source", selection: $source) {
                ForEach(availableSources) { s in Text(s.rawValue).tag(s) }
            }
            .reviewSourcePickerStyle()

            Text(source.subtitle).font(.caption).foregroundStyle(.secondary)

            if source.usesAI {
                Picker("How many to suggest", selection: $count) {
                    ForEach(ChatReviewDeck.suggestionCounts, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
        } header: {
            Text("Where words come from").themedSectionHeader()
        }
    }

    @ViewBuilder private var wordsSection: some View {
        Section {
            if loading {
                HStack(spacing: 8) { ProgressView(); Text("Finding words…").foregroundStyle(.secondary) }
            } else if let errorText {
                Label(errorText, decorativeSystemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            } else if words.isEmpty {
                Text("No words found for this option — try a different source or a longer chat.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(words) { word in
                    Button {
                        toggle(word.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: word.selected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(word.selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(word.german).foregroundStyle(.primary)
                                if !word.english.isEmpty {
                                    Text(word.english).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(word.selected ? .isSelected : .noTraits)
                }
            }
        } header: {
            HStack {
                Text("Words (\(selectedCount) selected)").themedSectionHeader()
                Spacer()
                if !words.isEmpty {
                    Button(allSelected ? "Deselect all" : "Select all") { toggleAll() }
                        .font(.caption)
                        .textCase(nil)
                }
            }
        }
    }

    private var destinationSection: some View {
        Section {
            Picker("Add to", selection: $selectedDeckID) {
                Text("New deck").tag(UUID?.none)
                ForEach(existingDecks) { deck in
                    Text("\(deck.topic) (\(deck.wordCount))").tag(Optional(deck.id))
                }
            }

            if selectedDeckID == nil {
                TextField("Deck name", text: $newDeckName)
            }

            if let suggested = suggestedDeck {
                if selectedDeckID == suggested.id {
                    Label("These words look like they fit your “\(suggested.topic)” deck.", decorativeSystemImage: "sparkles")
                        .font(.caption).foregroundStyle(.secondary)
                } else if selectedDeckID == nil && selectedCount < 4 {
                    Label("Tip: just a few words — consider adding them to “\(suggested.topic)” instead of a tiny new deck.", decorativeSystemImage: "lightbulb")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Destination").themedSectionHeader()
        } footer: {
            Text("Merging skips words already in the deck. Growing existing decks keeps your library tidy.")
                .font(.caption2)
        }
    }

    private var saveSection: some View {
        Section {
            Button {
                save()
            } label: {
                Label(selectedDeckID == nil ? "Create deck" : "Add to deck", decorativeSystemImage: "tray.and.arrow.down.fill")
            }
            .disabled(selectedCount == 0 || (selectedDeckID == nil && newDeckName.trimmingCharacters(in: .whitespaces).isEmpty))
        }
    }

    // MARK: - Suggestion logic

    /// Suggest a deck these words likely belong to: the chat's source decks, else a topic-keyword match.
    private var suggestedDeck: ChatDeckChoice? {
        ChatReviewDeck.suggestedDeck(among: existingDecks, for: conversation)
    }

    // MARK: - Building the candidate list

    private func initDefaultsOnce() {
        guard !didInit else { return }
        didInit = true
        // Default to the words the learner explicitly saved, if any.
        if !conversation.savedVocab.isEmpty { source = .saved }
        selectedDeckID = suggestedDeck?.id
        newDeckName = ChatReviewDeck.defaultDeckName(title: conversation.title)
    }

    private var allSelected: Bool { !words.isEmpty && words.allSatisfy(\.selected) }

    private func toggle(_ id: UUID) {
        guard let index = words.firstIndex(where: { $0.id == id }) else { return }
        words[index].selected.toggle()
    }

    private func toggleAll() {
        let target = !allSelected
        for i in words.indices { words[i].selected = target }
    }

    private func rebuild() async {
        errorText = nil

        if source == .saved {
            words = ChatReviewDeck.savedWords(conversation.savedVocab)
            return
        }

        let said = ChatReviewDeck.saidWords(conversation.turns, translations: store.reviewDeckTranslations())

        if source == .saidOnly {
            words = said
            return
        }

        guard let tutor, let model else {
            words = said
            if source == .aiReview { errorText = "The model isn’t available right now." }
            return
        }

        loading = true
        defer { loading = false }

        if tutor.readyModel != model {
            await tutor.loadTutor(model)
        }
        guard tutor.readyModel == model else {
            errorText = tutor.loadFailure ?? "Couldn’t load the model."
            words = (source == .saidPlusAI) ? said : []
            return
        }

        let ai = await extractAIWords(count: count, model: model, tutor: tutor)

        switch source {
        case .aiReview:
            if ai.isEmpty { errorText = "Couldn’t find clear vocabulary — try a longer chat." }
            words = ai
        case .saidPlusAI:
            words = ChatReviewDeck.merged(said: said, ai: ai)
        case .saidOnly:
            words = said
        case .saved:
            words = ChatReviewDeck.savedWords(conversation.savedVocab)  // handled earlier; here for exhaustiveness
        }
    }

    private func extractAIWords(count: Int, model: MLXModel, tutor: any TutorGenerating) async -> [ReviewWord] {
        do {
            let raw = try await tutor.complete(system: ChatReviewDeck.extractionPrompt(count: count),
                                               user: conversation.transcript, model: model,
                                               maxTokens: ChatReviewDeck.extractionTokens(count: count))
            return ChatReviewDeck.parsePairs(raw, limit: count)
        } catch {
            if !(error is CancellationError) { errorText = error.localizedDescription }
            return []
        }
    }

    // MARK: - Saving

    private func save() {
        let chosen = words.filter(\.selected)
        guard !chosen.isEmpty else { return }

        if let deckID = selectedDeckID, existingDecks.contains(where: { $0.id == deckID }),
           let summary = store.addReviewWords(chosen, toDeck: deckID) {
            savedSummary = summary
        } else {
            let name = ChatReviewDeck.deckName(newDeckName, title: conversation.title)
            savedSummary = store.createReviewDeck(named: name, words: chosen)
        }
    }
}
