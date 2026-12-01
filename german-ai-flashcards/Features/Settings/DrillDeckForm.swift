import SwiftUI

/// Turn the coach's memory into a flashcard deck: pick from the words you're building and the
/// slip-ups it's watching, then start a new deck or merge into an existing one. Fully offline —
/// the memory is already structured, so no model is needed. Closes the loop from conversation
/// mistakes back into spaced review.
///
/// Shared with the Android app (linked into its SharedViews). Each app's `DrillDeckView` hands in
/// the coach's words and slips and its `ReviewDeckStore` (iOS SwiftData, Android `DeckLibrary`).
struct DrillDeckForm: View {
    let vocab: [VocabTouch]
    let slips: [LexicalSlip]
    let store: any ReviewDeckStore

    @Environment(\.dismiss) var dismiss

    @State var source: DrillSource = .both
    @State var words: [ReviewWord] = []
    @State var selectedDeckID: UUID?      // nil == new deck
    @State var newDeckName = "Meine Schwachstellen"
    @State var savedSummary: String?
    @State var didInit = false
    /// The learner's decks, read as the screen opens.
    @State var existingDecks: [ChatDeckChoice]

    init(vocab: [VocabTouch], slips: [LexicalSlip], store: any ReviewDeckStore) {
        self.vocab = vocab
        self.slips = slips
        self.store = store
        // Before the first draw: a Picker whose ForEach grows after it first drew crashed Android.
        _existingDecks = State(initialValue: store.reviewDeckChoices())
    }

    /// The deck a drill deck is made by (`SavedDeck.generatorRaw`).
    static let generator = "coach-drill"

    enum DrillSource: String, CaseIterable, Identifiable {
        case words = "Words"
        case slips = "Slip-ups"
        case both  = "Both"
        var id: String { rawValue }
        var subtitle: String {
            switch self {
            case .words: "The words you're building"
            case .slips: "The correct forms of your repeated slip-ups"
            case .both:  "Your words and your slip-ups together"
            }
        }
    }

    private var hasVocab: Bool { !vocab.isEmpty }
    private var hasSlips: Bool { !slips.isEmpty }

    /// Only offer sources that actually have content.
    private var availableSources: [DrillSource] {
        DrillSource.allCases.filter {
            switch $0 {
            case .words: hasVocab
            case .slips: hasSlips
            case .both:  hasVocab && hasSlips
            }
        }
    }

    private var selectedCount: Int { words.filter(\.selected).count }
    private var allSelected: Bool { !words.isEmpty && words.allSatisfy(\.selected) }

    var body: some View {
        Form {
            if let savedSummary {
                Section {
                    Label(savedSummary, decorativeSystemImage: "checkmark.circle.fill").foregroundStyle(.green)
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
        .navigationTitle("Drill deck")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: initOnce)
        .onChange(of: source) { _, _ in rebuild() }
    }

    // MARK: - Sections

    private var sourceSection: some View {
        Section {
            if availableSources.count > 1 {
                Picker("Source", selection: $source) {
                    ForEach(availableSources) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Text(source.subtitle).font(.caption).foregroundStyle(.secondary)
        } header: {
            Text("What to drill").themedSectionHeader()
        }
    }

    @ViewBuilder private var wordsSection: some View {
        Section {
            if words.isEmpty {
                Text("Nothing to drill yet — have a few conversations and the coach will collect words and slip-ups here.")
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
                Text("Cards (\(selectedCount) selected)")
                Spacer()
                if !words.isEmpty {
                    Button(allSelected ? "Deselect all" : "Select all") { toggleAll() }
                        .font(.caption).textCase(nil)
                }
            }
            .themedSectionHeader()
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
        } header: {
            Text("Destination").themedSectionHeader()
        } footer: {
            Text("Merging skips words already in the deck.")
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

    // MARK: - Candidate building

    private func initOnce() {
        guard !didInit else { return }
        didInit = true
        // Default to the richest available source.
        source = availableSources.first(where: { $0 == .both })
            ?? availableSources.first
            ?? .words
        rebuild()
    }

    private func rebuild() {
        words = Self.candidates(source: source, vocab: vocab, slips: slips)
    }

    /// The source's words, each German form once (words first, then slips), all ticked.
    static func candidates(source: DrillSource, vocab: [VocabTouch], slips: [LexicalSlip]) -> [ReviewWord] {
        var result: [ReviewWord] = []
        var seen = Set<String>()
        func add(_ list: [ReviewWord]) {
            for w in list where !seen.contains(w.german.lowercased()) {
                seen.insert(w.german.lowercased())
                result.append(w)
            }
        }
        if source == .words || source == .both {
            add(vocab
                .sorted { $0.lastSeen > $1.lastSeen }
                .map { ReviewWord(german: $0.german, english: $0.english, selected: true) })
        }
        if source == .slips || source == .both {
            add(slips
                .sorted { $0.timesSeen > $1.timesSeen }
                .map { slip in
                    let hint = slip.note.isEmpty ? "correct form — you wrote «\(slip.wrong)»" : slip.note
                    return ReviewWord(german: slip.right, english: hint, selected: true)
                })
        }
        return result
    }

    private func toggle(_ id: UUID) {
        guard let index = words.firstIndex(where: { $0.id == id }) else { return }
        words[index].selected.toggle()
    }

    private func toggleAll() {
        let target = !allSelected
        for i in words.indices { words[i].selected = target }
    }

    // MARK: - Saving

    private func save() {
        let chosen = words.filter(\.selected)
        guard !chosen.isEmpty else { return }

        if let deckID = selectedDeckID, let result = store.addCards(chosen, toDeck: deckID) {
            savedSummary = result.added == 0
                ? "Those cards are already in “\(result.topic)”."
                : "Added \(result.added) card\(result.added == 1 ? "" : "s") to “\(result.topic)”."
        } else {
            let name = newDeckName.trimmingCharacters(in: .whitespaces)
            let made = store.createDeck(named: name.isEmpty ? "Meine Schwachstellen" : name,
                                        words: chosen, generator: Self.generator)
            savedSummary = "Created “\(made.topic)” with \(made.count) card\(made.count == 1 ? "" : "s")."
        }
    }
}
