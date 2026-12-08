import SwiftUI
import GermanVoice
@testable import DieKarteiCore
@testable import KarteiStore

// The Library's deck list is in LibraryView.swift (`LibraryDecksList`, iOS's rows).

extension DeckRecord: Identifiable {}

// MARK: - Import

/// A `.kartei` file waiting to come in (iOS `DeckImportSheet`): what it holds, then Add, or
/// Replace / Keep both when the deck is already here.
struct DeckImportSheet: View {
    let request: DeckLibrary.PendingImport
    @Environment(\.dismiss) var dismiss

    var deck: DeckTransferEnvelope.Deck { request.envelope.deck }

    var body: some View {
        List {
            Section {
                LabeledContent("Topic", value: deck.topic)
                LabeledContent("Cards", value: "\(deck.cards.count)")
                if request.envelope.includesProgress {
                    LabeledContent("Progress") {
                        Label("Included", decorativeSystemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    }
                }
                LabeledContent("Shared", value: request.envelope.exportedAt.formatted(date: .abbreviated, time: .omitted))
            } header: {
                BiText("Deck importieren · Import deck")
            }
            if !request.envelope.includesImages && !deck.cards.isEmpty {
                Section {
                    Label("Card pictures stay on the device that drew them.", decorativeSystemImage: "photo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if request.existing != nil {
                Section {
                    Button { take(.replace) } label: {
                        Label("Replace my copy", decorativeSystemImage: "arrow.triangle.2.circlepath")
                    }
                    Button { take(.keepBoth) } label: {
                        Label("Keep both", decorativeSystemImage: "rectangle.stack.badge.plus")
                    }
                } header: {
                    Text("You already have this deck")
                } footer: {
                    Text("Replacing takes the arriving deck's cards and progress. Keeping both leaves your copy untouched and adds a second one.")
                }
            } else {
                Section {
                    Button { take(.keepBoth) } label: {
                        Label("Add to my decks", decorativeSystemImage: "tray.and.arrow.down")
                    }
                }
            }
        }
        .navigationTitle("Import")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    DeckLibrary.shared.pending = nil
                    dismiss()
                }
            }
        }
    }

    func take(_ mode: DeckTransferRecords.Mode) {
        DeckLibrary.shared.importPending(mode)
        dismiss()
    }
}

// MARK: - Studying

/// One session over a deck (iOS `CardDeckView` in the activity cover): the start screen, then
/// the cards, in the study style Settings ▸ Flashcards picks (Default unless changed).
struct DeckSessionView: View {
    let deck: DeckRecord
    @Environment(\.dismiss) var dismiss
    @State var player: CardPlayerDeck?

    var body: some View {
        Group {
            if let player {
                CardPlayerView(deck: player) { dismiss() }
            }
        }
        // Fresh per presentation: Skip keeps a cover's state between presentations.
        .onAppear { player = .library(deck) }
        .onDisappear { player = nil }
    }
}

/// A card's face, as iOS's ruled `FlashCardView` reads: the side's label, the word (German with
/// its article in gender colour, or the English), the speaker on the German side, and "Tap to see
/// Answer". With Settings ▸ Flashcards ▸ Ask der / die / das first on, a noun's German front
/// shows the bare word under „der · die · das?“, with no gender colour, and the speaker reads the
/// bare word; the flip shows the article in its colour. `CardPlayerView` draws one per side in a
/// `FlipCard` and owns `revealed` (both faces are on screen during a flip).
struct StudyCardFace: View {
    let word: String
    let article: String?
    let translation: String?
    var forms: String? = nil
    var germanFirst = true
    let flipped: Bool
    @Environment(\.colorScheme) var scheme
    /// The article has been checked on this card already (the player sets it on the first flip).
    var revealed = false
    @AppStorage(CardStudyPrefs.articleQuizKey) var articleQuiz = true

    var hasGender: Bool { article.flatMap { Gender(article: $0) } != nil }
    var isShowingGerman: Bool { germanFirst != flipped }

    var articleHidden: Bool {
        ArticleQuiz.withholds(quizOn: articleQuiz, germanSideUp: germanFirst, flipped: flipped, revealed: revealed,
                              hasGender: hasGender)
    }

    /// With German first, the flip is the only place to check the gender just guessed.
    var revealsGenderOnBack: Bool { articleQuiz && germanFirst && flipped && hasGender }

    /// The gender tab down the card's edge: German side only, and not while it's the question.
    var tab: Color? {
        guard isShowingGerman, !articleHidden, let gender = article.flatMap({ Gender(article: $0) }) else { return nil }
        return AndroidPalette.gender(gender, dark: scheme == .dark)
    }

    var spoken: String {
        articleHidden ? ArticleQuiz.bareNoun(word) : [article, word].compactMap { $0 }.joined(separator: " ")
    }

    var paper: Color {
        scheme == .dark ? Color(red: 0.18, green: 0.18, blue: 0.20) : Color(red: 0.98, green: 0.96, blue: 0.93)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(isShowingGerman ? "GERMAN" : "ENGLISH")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.top, 20)
            Spacer()
            if articleHidden {
                Text("der · die · das?")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                    .accessibilityLabel("Which article?")
                    .padding(.bottom, 8)
            }
            HStack(spacing: 10) {
                Group {
                    if !isShowingGerman {
                        Text(translation ?? "–")
                    } else if articleHidden {
                        Text(ArticleQuiz.bareNoun(word))
                    } else {
                        GenderedWord(word: word, article: article)
                    }
                }
                .font(.system(size: 34, weight: .bold, design: .serif))
                .multilineTextAlignment(.center)
                if isShowingGerman {
                    Button {
                        GermanVoice.shared.speak(spoken, slow: false)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill").font(.title3).spokenAs("Anhören")
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            if isShowingGerman, !articleHidden, let forms, !forms.isEmpty {
                Text(forms)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
            }
            // The answer to „der · die · das?“, where the flip lands.
            if revealsGenderOnBack {
                GenderedWord(word: ArticleQuiz.bareNoun(word), article: article)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
            Spacer()
            Text(flipped ? "Tap to see Question" : "Tap to see Answer")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 280)
        .background(RoundedRectangle(cornerRadius: 16).fill(paper))
        .overlay(alignment: .leading) {
            if let tab {
                Rectangle().fill(tab).frame(width: 6).accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.gray.opacity(scheme == .dark ? 0.5 : 0.3), lineWidth: 1))
        // The shadow sits on the paper alone: SkipUI's `.shadow` draws its content twice.
        .background(RoundedRectangle(cornerRadius: 16).fill(paper).shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4))
    }
}

// MARK: - Phrases to flashcards

/// Saved phrases as flashcards (iOS `PhraseToDeckSheet`): pick phrases, then a new deck or one of
/// the learner's; the cards are `PhraseCards`' (shared).
struct PhraseDeckSheet: View {
    let phrases: [LearnedPhraseRecord]
    @Environment(\.dismiss) var dismiss
    @State var selected: Set<UUID> = []
    @State var deckID: UUID?
    @State var newDeckName = PhraseCards.newDeckName
    @State var summary: String?

    var decks: [DeckRecord] { DeckLibrary.shared.decks }
    var allSelected: Bool { !phrases.isEmpty && selected.count == phrases.count }

    var body: some View {
        Form {
            if let summary {
                Section {
                    Label(summary, decorativeSystemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    Button("Done") { dismiss() }
                }
            } else {
                Section {
                    ForEach(phrases, id: \.id) { phrase in
                        Button { toggle(phrase.id) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selected.contains(phrase.id) ? "checkmark.circle.fill" : "circle")
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(phrase.german).foregroundStyle(Color.primary)
                                    if !phrase.english.isEmpty {
                                        Text(phrase.english).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.borderless)
                        // The tick is hidden from TalkBack; the state is said as "selected".
                        .accessibilityAddTraits(selected.contains(phrase.id) ? .isSelected : .isButton)
                    }
                } header: {
                    HStack {
                        Text("Phrases (\(selected.count) selected)")
                        Spacer()
                        Button(allSelected ? "Deselect all" : "Select all") {
                            selected = allSelected ? [] : Set(phrases.map(\.id))
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Section {
                    Picker("Add to", selection: $deckID) {
                        Text("New deck").tag(UUID?.none)
                        ForEach(decks, id: \.id) { deck in
                            Text("\(deck.topic) (\(DeckLibrary.shared.cards(of: deck).count))").tag(Optional(deck.id))
                        }
                    }
                    if deckID == nil {
                        TextField("Deck name", text: $newDeckName)
                    }
                } header: {
                    Text("Destination")
                } footer: {
                    Text("Each phrase becomes one card. Merging skips phrases already in the deck.")
                }
                Section {
                    Button { save() } label: {
                        Label(deckID == nil ? "Create deck" : "Add to deck", decorativeSystemImage: "rectangle.stack.badge.plus")
                    }
                    .disabled(selected.isEmpty || (deckID == nil && newDeckName.trimmingCharacters(in: .whitespaces).isEmpty))
                }
            }
        }
        .navigationTitle("Add to flashcards")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
        // A fresh start each time: Skip keeps a sheet's state between presentations.
        .onAppear {
            summary = nil
            deckID = nil
            newDeckName = PhraseCards.newDeckName
            selected = Set(phrases.map(\.id))
        }
    }

    func toggle(_ id: UUID) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    func save() {
        let chosen = phrases.filter { selected.contains($0.id) }
            .map { PhraseCards.Phrase(german: $0.german, english: $0.english) }
        guard !chosen.isEmpty else { return }
        if let deckID, let deck = decks.first(where: { $0.id == deckID }) {
            summary = DeckLibrary.shared.addPhrases(chosen, to: deck)
        } else {
            summary = DeckLibrary.shared.newPhraseDeck(chosen, name: newDeckName)
        }
    }
}
