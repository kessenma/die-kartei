import Foundation
import SwiftUI
@testable import DieKarteiCore

// Job prep (iOS Features/JobPrep): the hub, a pasted posting, the reader with Collect and the
// Formeln, the save sheet, Häufige Wörter and the Lebenslauf. The rows and the Home tile are
// iOS's files (JobPrepRows.swift, JobPrepTile.swift); the counting, the formulas, the known
// English, the tutor's batch translation and the basket are the core's (JobVocab*). Not here:
// the link clipper and PDF/photo import (they need text intake) and the
// Pencil.

// MARK: - Hub (iOS JobPrepHubView)

struct JobPrepHubView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    /// Meins ▸ + ▸ Stellenanzeige: the paste sheet comes up once the hub is on screen.
    var startsAdding = false
    @State var library = JobPrepLibrary.shared
    @State var history = ChatHistory.shared
    @State var showPaste = false
    @State var openedPostingID: UUID?
    @State var startingInterview = false
    @State var openedChat: ChatConversationRecord?
    @State var studying: DeckRecord?

    var interviews: [ChatConversationRecord] {
        history.chats.filter { $0.modeRaw == ConversationMode.interview.rawValue }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        List {
            practiceSection
            postingsSection
            if !library.jobDecks.isEmpty {
                decksSection
            }
            interviewsSection
        }
        .themedListScreen()
        .navigationTitle("Job prep")
        .navigationBarTitleDisplayMode(.inline)
        .startsOnce(startsAdding) { showPaste = true }
        .onAppear {
            library.reload()
            history.reload()
        }
        .sheet(isPresented: $showPaste) {
            JobPostingPasteSheet { id in
                // Let the sheet finish closing before the push (as iOS).
                DispatchQueue.main.async { openedPostingID = id }
            }
        }
        .navigationDestination(isPresented: Binding(get: { openedPostingID != nil }, set: { if !$0 { openedPostingID = nil } })) {
            if let id = openedPostingID { JobPostingReaderView(postingID: id) }
        }
        .navigationDestination(isPresented: $startingInterview) {
            GespraechView(fixedInterview: true)
        }
        .navigationDestination(isPresented: Binding(get: { openedChat != nil }, set: { if !$0 { openedChat = nil } })) {
            if let openedChat { GespraechView(resume: openedChat) }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
    }

    var practiceSection: some View {
        Section {
            Button {
                startingInterview = true
            } label: {
                JobPrepHeroRow(title: "Interview practice",
                               subtitle: "Rehearse with an AI recruiter for a real posting, in German.",
                               systemImage: "briefcase.fill", accent: JobPrepTile.tint)
            }
            .buttonStyle(.plain)
            Button {
                showPaste = true
            } label: {
                JobPrepHeroRow(title: "Study a job ad",
                               subtitle: "Read a posting line by line. Tap the words you don't know and add them to a deck in one go.",
                               systemImage: "doc.text.magnifyingglass", accent: JobPrepTile.tint)
            }
            .buttonStyle(.plain)
            NavigationLink {
                JobVocabAnalysisView()
            } label: {
                JobPrepHeroRow(title: BilingualLabel.text("Häufige Wörter · Word count", mode: labelMode),
                               subtitle: "Count the words across several ads. See which ones they share, tick the ones you don't know, add them all to a deck.",
                               systemImage: "chart.bar.doc.horizontal", accent: JobPrepTile.tint, showsChevron: false)
            }
            NavigationLink {
                ResumeView()
            } label: {
                JobPrepHeroRow(title: BilingualLabel.text("Lebenslauf · Your résumé", mode: labelMode),
                               subtitle: "So the recruiter asks about your own career. Stays on this device.",
                               systemImage: "person.text.rectangle", accent: JobPrepTile.tint, showsChevron: false)
            }
        } header: {
            Text("Practice").themedSectionHeader()
        } footer: {
            Text("Bring a posting over as pasted text. Links and PDFs aren't on this phone yet.")
                .font(.caption2)
        }
        .themedListRow()
    }

    var postingsSection: some View {
        Section {
            if library.postings.isEmpty {
                Text("No postings yet. Study a job ad to start one.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(library.postings, id: \.id) { posting in
                    NavigationLink {
                        JobPostingReaderView(postingID: posting.id)
                    } label: {
                        JobPostingRow(posting: posting, deckCardCount: library.deck(for: posting).map { library.cards(of: $0.id).count })
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { library.postings[$0].id }
                    for id in ids { library.delete(id) }
                }
            }
        } header: {
            Text("Job postings").themedSectionHeader()
        }
        .themedListRow()
    }

    var decksSection: some View {
        Section {
            ForEach(library.jobDecks, id: \.deck.id) { item in
                Button {
                    studying = item.deck
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.stack.fill")
                            .accessibilityHidden(true)
                            .font(.title3)
                            .foregroundStyle(.tint)
                            .frame(width: 32, height: 32)
                            .background(Color.accentColor.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.deck.topic.replacingOccurrences(of: "Job: ", with: ""))
                                .font(.body)
                                .lineLimit(1)
                            Text("\(item.count) cards")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "play.circle.fill")
                            .accessibilityHidden(true)
                            .foregroundStyle(.tint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(item.count == 0)
            }
        } header: {
            Text("Job decks").themedSectionHeader()
        } footer: {
            Text("Words saved while reading a posting. Also under Library ▸ Decks.")
                .font(.caption2)
        }
        .themedListRow()
    }

    var interviewsSection: some View {
        Section {
            if interviews.isEmpty {
                Text("No interviews yet. Start one above.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(interviews, id: \.id) { chat in
                    Button { openedChat = chat } label: {
                        ConversationRowContent(facts: history.rows[chat.id] ?? chat.rowFacts())
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text("Past interviews").themedSectionHeader()
        } footer: {
            if !interviews.isEmpty {
                Text("Tap to pick up where you left off. Also under Library ▸ Chats.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }
}

// MARK: - Paste (iOS JobPostingPasteView + JobPostingReviewView)

/// Paste ▸ Next ▸ check the title and details ▸ „Study this posting“.
struct JobPostingPasteSheet: View {
    let onSaved: (UUID) -> Void
    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @State var reviewing = false
    @State var title = ""
    @State var company = ""
    @State var location = ""

    var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleaned: String { ClassNotesText.cleaned(trimmed) }

    var body: some View {
        NavigationStack {
            Group {
                if reviewing { review } else { paste }
            }
            .themedListScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button(reviewing ? "Back" : "Cancel") {
                        if reviewing { reviewing = false } else { dismiss() }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if reviewing {
                        Button("Study") { save() }.fontWeight(.semibold)
                    } else {
                        Button("Next") {
                            title = Self.firstLine(of: trimmed)
                            reviewing = true
                        }
                        .fontWeight(.semibold)
                        .disabled(trimmed.count < 40)
                    }
                }
            }
        }
    }

    var paste: some View {
        List {
            Section {
                TextField("Paste the job ad here…", text: $text, axis: .vertical)
                    .lineLimit(14)
            } header: {
                Text("Posting text").themedSectionHeader()
            } footer: {
                Text("Paste the whole ad. German is what the reader is for; English parts are fine to leave in.")
                    .font(.caption2)
            }
            .themedListRow()
        }
        .navigationTitle("Paste text")
    }

    var review: some View {
        List {
            Section {
                TextField("Job title", text: $title)
                TextField("Company", text: $company)
                TextField("Location", text: $location)
            } header: {
                Text("Details").themedSectionHeader()
            } footer: {
                Text("The title names the posting and its flashcard deck.")
                    .font(.caption2)
            }
            .themedListRow()
            Section {
                Text(cleaned)
                    .font(.callout)
                    .lineLimit(12)
                    .foregroundStyle(.secondary)
            } header: {
                HStack {
                    Text("Posting").themedSectionHeader()
                    Spacer()
                    Text("\(cleaned.split { $0 == " " || $0 == "\n" }.count) Wörter")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
            .themedListRow()
            Section {
                Button {
                    save()
                } label: {
                    Text("Study this posting")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
            }
            .themedListRow()
        }
        .navigationTitle("Check the posting")
    }

    func save() {
        guard let posting = JobPrepLibrary.shared.addPasted(title: title, company: company, location: location, text: cleaned) else { return }
        dismiss()
        onSaved(posting.id)
    }

    /// The first short line usually is the job title; anything longer is left for the learner.
    static func firstLine(of text: String) -> String {
        let line = text.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        return line.count <= ConversationConfig.jobTitleCap ? line : ""
    }
}

// MARK: - Reader (iOS JobPostingDetailView, the text surface)

struct JobPostingReaderView: View {
    let postingID: UUID
    @State var library = JobPrepLibrary.shared
    @State var history = ChatHistory.shared
    @State var basket = JobVocabBasket()
    @State var collecting = false
    @State var showSaveSheet = false
    @State var collectNote: String?
    @State var formulas: [JobAdFormula] = []
    @State var glossaryWords: Set<String> = []
    @State var coverage: JobVocabCoverage?
    @State var addedCount: Int?
    @State var readingTimer = StoryReadingTimer()
    @State var studying: DeckRecord?
    @State var practising = false
    @State var openedChat: ChatConversationRecord?
    @State var savedWords: Set<String> = []
    /// Double-tap lookups (iOS's `JobWordInspector`, the shared inspector sheet).
    @State var inspector: WordInspectorModel?
    @Environment(\.scenePhase) var scenePhase

    var posting: JobPostingRecord? { library.posting(postingID) }

    var paragraphs: [String] {
        (posting?.text ?? "").components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        List {
            if let posting {
                headerSection(posting).themedListRow()
                readSection
                lookupSection(posting)
                formulaSection(posting)
                deckSection(posting)
                wordListSection(posting)
                interviewSection(posting)
            }
        }
        .themedListScreen()
        .navigationTitle(posting?.title ?? "Job posting")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    collecting.toggle()
                } label: {
                    Image(systemName: collecting ? "checklist.checked" : "checklist")
                        .spokenAs(collecting ? "Stop collecting words" : "Collect words")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if collecting || collectNote != nil { collectTray }
        }
        .sheet(isPresented: Binding(
            get: { inspector?.inspectedWord != nil },
            set: { if !$0 { inspector?.dismissInspector() } }
        )) {
            if let inspector {
                WordInspectorSheet(source: inspector,
                                   footer: "Saved words go into this posting's deck — find it under Library ▸ Decks.")
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            JobVocabSaveSheet(picks: basket.picks, postingID: postingID) { added, deckTitle, keys in
                basket.remove(keys: keys)
                refresh()
                flashCollectNote(added == 0 ? "Already in \(deckTitle)" : "Added \(added) to \(deckTitle)")
            }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .navigationDestination(isPresented: $practising) {
            GespraechView(fixedInterview: true, posting: posting)
        }
        .navigationDestination(isPresented: Binding(get: { openedChat != nil }, set: { if !$0 { openedChat = nil } })) {
            if let openedChat { GespraechView(resume: openedChat) }
        }
        .onAppear {
            setUp()
            readingTimer.start()
            if inspector == nil {
                inspector = JobWordInspector.make(postingID: postingID) { refresh() }
            }
        }
        .onDisappear {
            flushReading()
            inspector?.tearDown()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readingTimer.start() } else { flushReading() }
        }
    }

    // MARK: Sections

    func headerSection(_ posting: JobPostingRecord) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label(posting.sourceKind.label, decorativeSystemImage: posting.sourceKind.systemImage)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.14), in: Capsule())
                    Spacer()
                }
                if !posting.detailLine.isEmpty {
                    Text(posting.detailLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Label("\(posting.wordCount) Wörter", decorativeSystemImage: "text.alignleft")
                    Label(StoryProgressService.formatClock(posting.readingSeconds + readingTimer.seconds), decorativeSystemImage: "timer")
                        .monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    var readSection: some View {
        Section {
            // Keyed per section: the lookups below are offset-keyed too, and one List keys all its
            // rows together, so a posting with a lookup crashed Compose with a duplicate key.
            ForEach(ListRowKey.keyed(paragraphs, "paragraph"), id: \.id) { item in
                if collecting {
                    WrapLayout(spacing: 4) {
                        ForEach(Array(JobVocabAnalyzer.tokens(in: item.value).enumerated()), id: \.offset) { token in
                            wordChip(token.element.text)
                        }
                    }
                    .padding(.vertical, 2)
                } else {
                    TappableGermanText(text: item.value, savedWords: savedWords,
                                       lookedUpWords: Set((posting?.lookups ?? []).map { $0.german.lowercased() }),
                                       glossaryWords: glossaryWords) { word in
                        inspector?.inspect(word)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } header: {
            Text("Stellenanzeige").themedSectionHeader()
        } footer: {
            Text(collecting
                 ? "Collecting: tap the words you don't know. Picked words are marked yellow; add them all from the bar below."
                 : "Double-tap a word for its English and to save it. Saved words are in color, looked-up words underlined in red, the usual job-ad phrases in grey. To pick many words at once, turn on Collect (the list button above).")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// One word in Collect mode: a tap puts it in the basket or takes it out (iOS `pick`).
    func wordChip(_ word: String) -> some View {
        let picked = basket.markedWords.contains(word.lowercased())
        return Button {
            pick(word)
        } label: {
            Text(word)
                .font(.body)
                .foregroundStyle(.primary)
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(picked ? Color.yellow.opacity(0.55) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    func lookupSection(_ posting: JobPostingRecord) -> some View {
        Section {
            let entries = posting.lookups
            if entries.isEmpty {
                Text("Nothing looked up here yet. Words looked up on another device show here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(ListRowKey.keyed(entries, "lookup"), id: \.id) { item in
                    HStack(spacing: 10) {
                        Text(item.value.german).fontWeight(.medium)
                        Spacer()
                        Text(item.value.english)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        Button {
                            SpeechService.shared.speak(item.value.german)
                        } label: {
                            Image(systemName: "speaker.wave.2").spokenAs("Hear it")
                        }
                        .buttonStyle(.borderless)
                    }
                    .font(.subheadline)
                }
                .onDelete { library.removeLookups(at: $0, from: postingID) }
                let unsaved = entries.filter { !savedWords.contains(CardKind.matchKey($0.german)) }.count
                Button {
                    addedCount = library.saveAllLookups(of: postingID)
                    refresh()
                    Task {
                        try? await Task.sleep(nanoseconds: 1_600_000_000)
                        addedCount = nil
                    }
                } label: {
                    Label(addedCount.map { "Added \($0) to the deck" }
                          ?? (unsaved == 0 ? "All in the deck" : "Add all \(unsaved) to the deck"),
                          decorativeSystemImage: addedCount != nil ? "checkmark.circle.fill" : "rectangle.stack.badge.plus")
                }
                .disabled(unsaved == 0 || addedCount != nil)
            }
        } header: {
            Text("Unbekannte Wörter").themedSectionHeader()
        }
        .themedListRow()
    }

    @ViewBuilder
    func formulaSection(_ posting: JobPostingRecord) -> some View {
        if !formulas.isEmpty {
            Section {
                ForEach(formulas, id: \.id) { formula in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(formula.german).font(.subheadline.weight(.medium))
                            Text(formula.english).font(.subheadline).foregroundStyle(.secondary)
                            if let note = formula.note {
                                Text(note).font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                        Spacer(minLength: 6)
                        let picked = basket.contains(formula.german)
                        Button {
                            if picked {
                                basket.toggle(formula.german, example: nil)
                            } else {
                                basket.add(formula.german, example: formulaExample(formula, in: posting))
                            }
                        } label: {
                            Image(systemName: picked ? "checkmark.circle.fill" : "plus.circle")
                                .font(.title3)
                                .spokenAs(picked ? "Picked" : "Pick for the deck")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                let unpicked = formulas.filter { !basket.contains($0.german) }
                if unpicked.count > 1 {
                    Button {
                        for formula in unpicked { basket.add(formula.german, example: formulaExample(formula, in: posting)) }
                    } label: {
                        Label("Pick all \(unpicked.count)", decorativeSystemImage: "plus.circle.fill")
                    }
                }
            } header: {
                Text("Formeln").themedSectionHeader()
            } footer: {
                Text("The set phrases German job ads are written in, underlined in the text.")
                    .font(.caption2)
            }
            .themedListRow()
        }
    }

    func formulaExample(_ formula: JobAdFormula, in posting: JobPostingRecord) -> String? {
        JobAdGlossary.matches(in: posting.text).first { $0.formula == formula }
            .flatMap { JobVocabAnalyzer.sentence(containing: $0.span, in: posting.text) }
    }

    func deckSection(_ posting: JobPostingRecord) -> some View {
        Section {
            if let deck = library.deck(for: posting), !savedWords.isEmpty {
                Button {
                    studying = deck
                } label: {
                    Label("Study \(savedWords.count) cards", decorativeSystemImage: "rectangle.stack.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            } else {
                Text("Words you save while reading become a flashcard deck for this posting.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Flashcards").themedSectionHeader()
        }
        .themedListRow()
    }

    func wordListSection(_ posting: JobPostingRecord) -> some View {
        Section {
            if let coverage, coverage.distinct > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your decks cover \(coverage.percent)% of this ad")
                        .font(.subheadline.weight(.semibold))
                    CoverageBar(share: coverage.share)
                    Text(coverage.missing == 0
                         ? "Every word here is in a deck."
                         : "\(coverage.missing) of its \(coverage.distinct) words aren't in a deck yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
            NavigationLink {
                JobVocabAnalysisView(initialSelection: [posting.id])
            } label: {
                Label("Every word in this ad, by count", decorativeSystemImage: "list.number")
            }
        } header: {
            Text("Wortliste").themedSectionHeader()
        } footer: {
            Text("Basic words and words already in your decks are hidden. Tick the ones you don't know and add them in one go; add more ads there to see the words they share.")
                .font(.caption2)
        }
        .themedListRow()
    }

    func interviewSection(_ posting: JobPostingRecord) -> some View {
        let related = history.chats.filter { $0.jobPostingIDRaw == posting.id.uuidString }
        return Section {
            Button {
                practising = true
            } label: {
                Label("Practice an interview for this posting", decorativeSystemImage: "briefcase.fill")
            }
            ForEach(related, id: \.id) { chat in
                Button { openedChat = chat } label: {
                    ConversationRowContent(facts: history.rows[chat.id] ?? chat.rowFacts())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Interview").themedSectionHeader()
        } footer: {
            Text(related.isEmpty
                 ? "The recruiter reads this posting; the chat is in German."
                 : "Tap an earlier interview to pick it up again.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// What has been picked, and the one button that makes cards of it (iOS `collectTray`).
    var collectTray: some View {
        HStack(spacing: 12) {
            if let collectNote {
                Label(collectNote, decorativeSystemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Spacer()
            } else if basket.isEmpty {
                Image(systemName: "hand.tap")
                    .accessibilityHidden(true)
                    .foregroundStyle(.secondary)
                Text("Tap the words you don't know.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { collecting = false }
                    .font(.subheadline)
            } else {
                Menu {
                    ForEach(basket.picks, id: \.id) { pick in
                        Button("– \(pick.german)") { basket.remove(pick.id) }
                    }
                    Button("Clear all", role: .destructive) { basket.clear() }
                } label: {
                    Label("\(basket.count) picked", decorativeSystemImage: "highlighter")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Button {
                    showSaveSheet = true
                } label: {
                    Label("Add to deck", decorativeSystemImage: "rectangle.stack.badge.plus")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeSystemColor.overlayCard)
    }

    // MARK: Actions

    func pick(_ word: String) {
        let cleaned = SingleWordTranslator.cleanWord(word)
        guard !cleaned.isEmpty, let posting else { return }
        basket.toggle(cleaned, example: JobVocabAnalyzer.sentence(containing: cleaned, in: posting.text))
    }

    func flashCollectNote(_ note: String) {
        collectNote = note
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            collectNote = nil
        }
    }

    func setUp() {
        library.reload()
        guard let posting else { return }
        if formulas.isEmpty {
            formulas = JobAdGlossary.formulas(in: posting.text)
            var words = Set<String>()
            for match in JobAdGlossary.matches(in: posting.text) {
                for token in JobVocabAnalyzer.tokens(in: match.span) { words.insert(token.text.lowercased()) }
            }
            glossaryWords = words
        }
        refresh()
    }

    func refresh() {
        guard let posting = library.posting(postingID) else { return }
        savedWords = library.savedWords(for: posting)
        coverage = JobVocabCoverage.of([posting.asVocabSource], deckWords: library.deckWords())
    }

    func flushReading() {
        let seconds = readingTimer.take()
        guard seconds > 0 else { return }
        library.addReading(seconds, to: postingID, opened: Date())
    }
}

// MARK: - Save sheet (iOS JobVocabSaveSheet)

struct JobVocabSaveSheet: View {
    let picks: [JobVocabPick]
    /// The ad the words came from, when there is one: its own deck is offered first.
    var postingID: UUID?
    /// Or the song they came from (iOS's `VocabOwnDeck` for a song): its own deck is offered first.
    var songID: UUID? = nil
    var onSaved: (_ added: Int, _ deckTitle: String, _ savedKeys: Set<String>) -> Void

    @Environment(\.dismiss) var dismiss
    @State var rows: [JobVocabRow] = []
    @State var choice: JobVocabDeckChoice
    @State var newDeckName: String
    @State var translator = JobVocabTranslator(mlxService: TutorStore.shared)
    @State var loaded = false
    /// Loaded before the first draw: a Picker whose items grow later crashes SkipUI.
    let targetDecks: [DeckRecord]
    let postingDeckTitle: String?

    /// The source's own deck in the picker: the posting's or the song's.
    var ownID: UUID? { postingID ?? songID }

    init(picks: [JobVocabPick], songID: UUID,
         onSaved: @escaping (_ added: Int, _ deckTitle: String, _ savedKeys: Set<String>) -> Void) {
        self.picks = picks
        self.postingID = nil
        self.songID = songID
        self.onSaved = onSaved
        let library = SongLibrary.shared
        let song = library.song(songID)
        targetDecks = library.targetDecks(excluding: song?.deckID)
        postingDeckTitle = song.map { library.deck(for: $0)?.topic ?? $0.deckTitle }
        _choice = State(initialValue: song != nil ? .posting(songID) : .new)
        _newDeckName = State(initialValue: "Lieder-Wortschatz")
    }

    init(picks: [JobVocabPick], postingID: UUID?,
         onSaved: @escaping (_ added: Int, _ deckTitle: String, _ savedKeys: Set<String>) -> Void) {
        self.picks = picks
        self.postingID = postingID
        self.onSaved = onSaved
        let library = JobPrepLibrary.shared
        let posting = library.posting(postingID)
        let decks = library.targetDecks(excluding: posting?.deckID)
        targetDecks = decks
        postingDeckTitle = posting.map { library.deck(for: $0)?.topic ?? "Job: \($0.title)" }
        if let posting {
            _choice = State(initialValue: .posting(posting.id))
        } else if let firstJob = decks.first(where: { DeckKind(generatorRaw: $0.generatorRaw) == .job }) {
            _choice = State(initialValue: .existing(firstJob.id))
        } else {
            _choice = State(initialValue: .new)
        }
        _newDeckName = State(initialValue: posting.map { "Job: \($0.title)" } ?? "Job-Wortschatz")
    }

    var included: [JobVocabRow] { rows.filter(\.include) }
    var cardCount: Int { included.filter(\.makesCard).count }
    var missingEnglish: Int { included.filter { $0.english.trimmingCharacters(in: .whitespaces).isEmpty }.count }

    var body: some View {
        NavigationStack {
            List {
                deckSection
                rowsSection
                if missingEnglish > 0 || translator.isRunning {
                    tutorSection
                }
            }
            .themedListScreen()
            .navigationTitle("Add to a deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(cardCount == 0 ? "Add" : "Add \(cardCount)") { save() }
                        .fontWeight(.semibold)
                        .disabled(cardCount == 0 || translator.isRunning)
                }
            }
            .onAppear(perform: load)
        }
    }

    var deckSection: some View {
        Section {
            Picker("Deck", selection: $choice) {
                if let ownID, let postingDeckTitle {
                    Text(postingDeckTitle).tag(JobVocabDeckChoice.posting(ownID))
                }
                // An empty ForEach inside a Picker traps in SkipUI (index 0 of no decks): a phone
                // with no decks of its own yet only has the source's deck and New deck.
                if !targetDecks.isEmpty {
                    ForEach(targetDecks, id: \.id) { deck in
                        Text(deck.topic).tag(JobVocabDeckChoice.existing(deck.id))
                    }
                }
                Text("New deck…").tag(JobVocabDeckChoice.new)
            }
            .pickerStyle(.menu)
            if choice == .new {
                TextField("Deck name", text: $newDeckName)
            }
        } header: {
            Text("Deck").themedSectionHeader()
        } footer: {
            if songID != nil, case .posting = choice {
                Text("This song's own deck, also under Hören ▸ Lieder.")
                    .font(.caption2)
            } else if postingID != nil, case .posting = choice {
                Text("This ad's own deck, also under Job prep ▸ Job decks.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    var rowsSection: some View {
        Section {
            ForEach(rows, id: \.id) { row in
                HStack(alignment: .top, spacing: 10) {
                    Button {
                        update(row.id) { $0.include.toggle() }
                    } label: {
                        Image(systemName: row.include ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .spokenAs(row.include ? "Included" : "Left out")
                    }
                    .buttonStyle(.borderless)
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Deutsch", text: field(row.id, \.german))
                            .font(.body.weight(.medium))
                        TextField("English", text: field(row.id, \.english))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let label = row.origin.label {
                            Text(label).font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                    .opacity(row.include ? 1 : 0.45)
                }
            }
            .onDelete { rows.remove(atOffsets: $0) }
        } header: {
            HStack {
                Text("Wörter").themedSectionHeader()
                Spacer()
                Text("\(included.count) of \(rows.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textCase(nil)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text(songID != nil
                     ? "Tap the circle to leave a word out. The line from the song goes on the card as its example."
                     : "Tap the circle to leave a word out. The sentence from the ad goes on the card as its example.")
                if missingEnglish > 0 {
                    Text("\(missingEnglish) without English \(missingEnglish == 1 ? "is" : "are") left out unless you type one or let the tutor translate.")
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption2)
        }
        .themedListRow()
    }

    var tutorSection: some View {
        Section {
            if translator.isRunning {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: translator.progress)
                    Text(translator.statusText).font(.caption).foregroundStyle(.secondary)
                }
            } else if let model = TutorStore.shared.available {
                Button {
                    Task { rows = await translator.translate(rows, model: model) }
                } label: {
                    Label("Translate \(missingEnglish) with \(model.displayName)", decorativeSystemImage: "character.book.closed")
                }
                if let failure = translator.failure {
                    Text(failure).font(.caption).foregroundStyle(.orange)
                }
            } else {
                Text("No tutor is downloaded, so type the English yourself — or download one in Settings ▸ Model & Downloads.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Tutor").themedSectionHeader()
        } footer: {
            Text("The tutor also turns each word into its dictionary form: „Kenntnissen“ becomes „die Kenntnis“.")
                .font(.caption2)
        }
        .themedListRow()
    }

    func update(_ id: UUID, _ change: (inout JobVocabRow) -> Void) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        change(&rows[index])
    }

    func field(_ id: UUID, _ path: WritableKeyPath<JobVocabRow, String>) -> Binding<String> {
        Binding(get: { rows.first { $0.id == id }?[keyPath: path] ?? "" },
                set: { value in update(id) { $0[keyPath: path] = value } })
    }

    func load() {
        guard !loaded else { return }
        loaded = true
        let fresh = picks.map { JobVocabRow(german: $0.german, example: $0.example) }
        rows = JobVocabKnown.fill(fresh, from: songID != nil ? SongLibrary.shared.knownIndex(songID: songID)
                                                           : JobPrepLibrary.shared.knownIndex())
    }

    func save() {
        let result = songID != nil ? SongLibrary.shared.save(rows, to: choice, newDeckName: newDeckName)
                                   : JobPrepLibrary.shared.save(rows, to: choice, newDeckName: newDeckName)
        // What went in, by the spelling it was picked as and the form it was saved as (as iOS).
        var keys = Set<String>()
        for row in rows where row.include && row.makesCard {
            keys.insert(CardKind.matchKey(row.fromText))
            keys.insert(CardKind.matchKey(row.german))
        }
        dismiss()
        onSaved(result.added, result.title, keys)
    }
}

// MARK: - Häufige Wörter (iOS JobVocabAnalysisView)

struct JobVocabAnalysisView: View {
    /// The ads to count. Nil: the most recent dozen.
    var initialSelection: Set<UUID>? = nil

    @State var library = JobPrepLibrary.shared
    @AppStorage("jobVocab.hideBasic") var hideBasic = true
    @AppStorage("jobVocab.hideKnown") var hideKnown = true
    /// Raw `GoetheLevel`, or "" for no level filter.
    @AppStorage("jobVocab.hideUpTo") var hideUpToRaw = ""
    @AppStorage("jobVocab.groupForms") var groupForms = true

    @State var selected: Set<UUID> = []
    @State var didSetUp = false
    @State var tab = "Wörter"
    @State var minimumAds = 1
    @State var words: [JobVocabTerm] = []
    @State var phrases: [JobVocabTerm] = []
    @State var formulas: [JobVocabTerm] = []
    @State var ticked: Set<String> = []
    @State var showPicker = false
    @State var showSave = false
    @State var savedNote: String?
    @State var deckWords = JobVocabDeckWords()
    @State var goetheLevels: [String: GoetheLevel] = [:]

    static let tabs = ["Wörter", "Wendungen", "Formeln"]

    var chosen: [JobPostingRecord] { library.postings.filter { selected.contains($0.id) } }
    var hideUpTo: GoetheLevel? { GoetheLevel(rawValue: hideUpToRaw) }

    var terms: [JobVocabTerm] {
        switch tab {
        case "Wendungen": phrases
        case "Formeln": formulas
        default: words
        }
    }

    var visible: [JobVocabTerm] {
        terms.filter { term in
            if tab != "Formeln", term.adCount < minimumAds { return false }
            if hideBasic, term.isBasic { return false }
            if hideKnown, deckWords.contains(term), !ticked.contains(term.id) { return false }
            if let hideUpTo, !term.isPhrase, let level = goetheLevel(of: term), Self.rank(level) <= Self.rank(hideUpTo) { return false }
            return true
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $tab) {
                    ForEach(Self.tabs, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            sourcesSection
            if chosen.isEmpty {
                Section {
                    Text("No ads chosen. Choose the job ads to count.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .themedListRow()
            } else {
                summarySection
                termsSection
            }
        }
        .themedListScreen()
        .navigationTitle("Häufige Wörter")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) { filterMenu }
        }
        .safeAreaInset(edge: .bottom) {
            if !ticked.isEmpty || savedNote != nil { bottomBar }
        }
        .sheet(isPresented: $showPicker) {
            JobPostingMultiPicker(selection: $selected)
        }
        .sheet(isPresented: $showSave) {
            JobVocabSaveSheet(picks: tickedPicks, postingID: chosen.count == 1 ? chosen.first?.id : nil) { added, deckTitle, _ in
                ticked.removeAll()
                deckWords = library.deckWords()
                flash(added == 0 ? "Nothing new for \(deckTitle)" : "Added \(added) to \(deckTitle)")
            }
        }
        .onAppear(perform: setUp)
        .onChange(of: selected) { _, _ in recount() }
        .onChange(of: groupForms) { _, _ in recount() }
    }

    var sourcesSection: some View {
        Section {
            Button {
                showPicker = true
            } label: {
                HStack {
                    Text(chosen.isEmpty ? "No ads" : chosen.map(\.title).joined(separator: ", "))
                        .lineLimit(2)
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("Change").font(.caption.weight(.semibold))
                }
            }
        } header: {
            Text("Counting").themedSectionHeader()
        }
        .themedListRow()
    }

    var summarySection: some View {
        Section {
            if chosen.count > 1, tab != "Formeln" {
                Stepper("In at least \(minimumAds) of \(chosen.count) ads", value: $minimumAds, in: 1...max(1, chosen.count))
            }
            Text(summaryLine).font(.caption).foregroundStyle(.secondary)
        }
        .themedListRow()
    }

    var summaryLine: String {
        let shown = visible.count
        let hidden = terms.count - shown
        return "\(shown) shown" + (hidden > 0 ? ", \(hidden) hidden by the filters" : "")
    }

    var termsSection: some View {
        Section {
            if visible.isEmpty {
                Text(emptyLine).font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(Array(visible.prefix(300)), id: \.id) { term in
                    termRow(term)
                }
            }
        } header: {
            HStack {
                Text(tab).themedSectionHeader()
                Spacer()
                if !visible.isEmpty {
                    Button(visible.allSatisfy { ticked.contains($0.id) } ? "Untick all" : "Tick all") { tickAllVisible() }
                        .font(.caption.weight(.semibold))
                        .textCase(nil)
                }
            }
        }
        .themedListRow()
    }

    func termRow(_ term: JobVocabTerm) -> some View {
        let isTicked = ticked.contains(term.id)
        return Button {
            if isTicked { ticked.remove(term.id) } else { ticked.insert(term.id) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .accessibilityHidden(true)
                    .font(.title3)
                    .foregroundStyle(isTicked ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(term.display).font(.body.weight(.medium)).foregroundStyle(.primary)
                    if let gloss = term.gloss {
                        Text(gloss).font(.caption).foregroundStyle(.secondary)
                    } else if !term.otherForms.isEmpty {
                        Text("also " + term.otherForms.prefix(4).joined(separator: ", "))
                            .font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if chosen.count > 1 {
                        Text("\(term.adCount) of \(chosen.count) ads")
                            .font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Text("\(term.total)×")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Buttons with a ✓, not Toggles: SkipUI draws a Toggle in a Menu as a full-size control.
    var filterMenu: some View {
        Menu {
            Button((hideBasic ? "✓ " : "") + "Hide basic words (der, und, Sie…)") { hideBasic.toggle() }
            Button((hideKnown ? "✓ " : "") + "Hide words in my decks") { hideKnown.toggle() }
            Button((groupForms ? "✓ " : "") + "Group word forms") { groupForms.toggle() }
            Button((hideUpToRaw.isEmpty ? "✓ " : "") + "Show all levels") { hideUpToRaw = "" }
            ForEach(GoetheLevel.allCases, id: \.rawValue) { level in
                Button((hideUpToRaw == level.rawValue ? "✓ " : "") + "Hide Goethe words up to \(level.rawValue)") { hideUpToRaw = level.rawValue }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle").spokenAs("Filters")
        }
    }

    var bottomBar: some View {
        HStack(spacing: 12) {
            if let savedNote {
                Label(savedNote, decorativeSystemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(1)
                Spacer()
            } else {
                Text("\(ticked.count) ticked").font(.subheadline.weight(.semibold))
                Spacer()
                Button("Clear") { ticked.removeAll() }.font(.subheadline)
                Button {
                    showSave = true
                } label: {
                    Label("Add to deck", decorativeSystemImage: "rectangle.stack.badge.plus")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeSystemColor.overlayCard)
    }

    var emptyLine: String {
        if tab == "Formeln" { return "None of the usual job-ad phrases in these ads." }
        if tab == "Wendungen", chosen.count < 2 { return "Phrases show when two ads or more share them. Add another ad." }
        return "Nothing left after the filters."
    }

    var tickedPicks: [JobVocabPick] {
        (words + phrases + formulas).filter { ticked.contains($0.id) }
            .map { JobVocabPick(german: $0.display, example: $0.example) }
    }

    func goetheLevel(of term: JobVocabTerm) -> GoetheLevel? {
        term.forms.keys.compactMap { goetheLevels[$0.lowercased()] }.min { Self.rank($0) < Self.rank($1) }
    }

    /// A1 < A2 < B1 (iOS `GoetheLevel.rank`).
    static func rank(_ level: GoetheLevel) -> Int { GoetheLevel.allCases.firstIndex(of: level) ?? 0 }

    func setUp() {
        library.reload()
        deckWords = library.deckWords()
        if goetheLevels.isEmpty {
            var levels: [String: GoetheLevel] = [:]
            for word in GoetheVocabService.orderedWords {
                levels[word.word.lowercased()] = levels[word.word.lowercased()] ?? word.lowestLevel
            }
            goetheLevels = levels
        }
        guard !didSetUp else { return }
        didSetUp = true
        selected = initialSelection ?? Set(library.postings.prefix(12).map(\.id))
        minimumAds = 1
        recount()
    }

    func recount() {
        let sources = chosen.map(\.asVocabSource)
        if minimumAds > max(1, sources.count) { minimumAds = 1 }
        words = JobVocabAnalyzer.words(in: sources, groupForms: groupForms)
        phrases = JobVocabAnalyzer.phrases(in: sources)
        formulas = JobVocabAnalyzer.formulas(in: sources)
    }

    func tickAllVisible() {
        if visible.allSatisfy({ ticked.contains($0.id) }) {
            for term in visible { ticked.remove(term.id) }
        } else {
            for term in visible { ticked.insert(term.id) }
        }
    }

    func flash(_ note: String) {
        savedNote = note
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            savedNote = nil
        }
    }
}

/// Which ads to count (iOS `JobPostingMultiPicker`).
struct JobPostingMultiPicker: View {
    @Binding var selection: Set<UUID>
    @Environment(\.dismiss) var dismiss
    @State var library = JobPrepLibrary.shared

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(library.postings, id: \.id) { posting in
                        Button {
                            if selection.contains(posting.id) { selection.remove(posting.id) } else { selection.insert(posting.id) }
                        } label: {
                            HStack {
                                JobPostingRow(posting: posting)
                                Image(systemName: selection.contains(posting.id) ? "checkmark.circle.fill" : "circle")
                                    .accessibilityHidden(true)
                                    .foregroundStyle(selection.contains(posting.id) ? Color.accentColor : Color.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } footer: {
                    Text("Paste more ads in Job prep ▸ Study a job ad.")
                        .font(.caption2)
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Job ads")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Lebenslauf (iOS ResumeView)

struct ResumeView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    @State var library = JobPrepLibrary.shared
    @State var store = TutorStore.shared
    @State var pasting = false
    @State var pasteText = ""
    @State var working: String?
    @State var newFact = ""
    @State var wordsAdded: Int?
    @State var kurzprofil = ""

    var cap: Int { ResumePrompts.kurzprofilSlice(saver: false) }
    var resume: ResumeRecord? { library.resume }
    var tutorReady: Bool { store.available != nil }

    var body: some View {
        List {
            importSection
            if let resume, !resume.fullText.isEmpty {
                kurzprofilSection(resume)
                factsSection(resume)
                wordsSection
            }
            Section {
                Text("Your résumé stays on this device. It isn't synced, it isn't sent to cloud pictures, and the coach never sees it. In an interview the recruiter reads only the Kurzprofil and one fact per question.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
        }
        .themedListScreen()
        .navigationTitle("Lebenslauf")
        .onAppear {
            library.reload()
            kurzprofil = library.resume?.kurzprofil ?? ""
        }
        .onDisappear { saveKurzprofil() }
        .sheet(isPresented: $pasting) { pasteSheet }
    }

    var importSection: some View {
        Section {
            if let working {
                HStack(spacing: 10) { ProgressView(); Text(working).foregroundStyle(.secondary) }
            }
            Button { pasting = true } label: { Label("Paste the text", decorativeSystemImage: "doc.on.clipboard") }
        } header: {
            Text(resume?.fullText.isEmpty == false ? BilingualLabel.text("Neu importieren · Import again", mode: labelMode) : BilingualLabel.text("Lebenslauf · Your résumé", mode: labelMode)).themedSectionHeader()
        } footer: {
            if let resume, !resume.fullText.isEmpty {
                Text("\(resume.fullText.count.formatted()) characters kept in full. Importing again replaces it. PDFs and photos aren't on this phone yet.")
                    .font(.caption2)
            } else {
                Text("German or English. The whole text is kept; the interview only ever uses the short profile and single facts made from it. PDFs and photos aren't on this phone yet.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    func kurzprofilSection(_ resume: ResumeRecord) -> some View {
        Section {
            TextField("Kurzprofil", text: $kurzprofil, axis: .vertical)
                .lineLimit(10)
            HStack {
                Text("\(kurzprofil.count) / \(cap) characters reach the recruiter")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(kurzprofil.count > cap ? Color.orange : Color.secondary)
                Spacer()
                Button("Write it with the tutor") { Task { await writeKurzprofil() } }
                    .font(.caption)
                    .buttonStyle(.borderless)
                    .disabled(working != nil || !tutorReady)
            }
        } header: {
            Text("Kurzprofil").themedSectionHeader()
        } footer: {
            Text("Current role, years, main skills, two achievements, education, languages, in German. Edit it freely: this exact text is what the recruiter knows about you.")
                .font(.caption2)
        }
        .themedListRow()
    }

    func factsSection(_ resume: ResumeRecord) -> some View {
        Section {
            ForEach(resume.facts, id: \.id) { fact in
                Text(fact.text).font(.callout)
            }
            .onDelete { offsets in
                var r = resume
                var list = r.facts
                list.remove(atOffsets: offsets)
                r.facts = list
                library.saveResume(r)
            }
            HStack {
                TextField("Add a fact", text: $newFact)
                Button("Add") {
                    let t = newFact.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    var r = resume
                    r.facts = r.facts + [ResumeFact(text: t)]
                    newFact = ""
                    library.saveResume(r)
                }
                .buttonStyle(.borderless)
                .disabled(newFact.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Button("Split the facts with the tutor") { Task { await splitFacts() } }
                .disabled(working != nil || !tutorReady)
        } header: {
            BiSectionHeader("Fakten · Single facts")
        } footer: {
            Text("One role, one project, one degree each. Each turn the recruiter gets the one fact that matches the question coming up, so it can ask about it by name.")
                .font(.caption2)
        }
        .themedListRow()
    }

    var wordsSection: some View {
        Section {
            Button {
                Task { await saveCareerWords() }
            } label: {
                Label(wordsAdded.map { "\($0) words added to the Lebenslauf deck" } ?? "Career words to a deck",
                      decorativeSystemImage: "rectangle.stack.badge.plus")
            }
            .disabled(working != nil || !tutorReady || wordsAdded != nil)
        } footer: {
            Text("The words for your own job, picked by the tutor, as flashcards.")
                .font(.caption2)
        }
        .themedListRow()
    }

    var pasteSheet: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Paste your résumé here…", text: $pasteText, axis: .vertical)
                        .lineLimit(16)
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Paste your résumé")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) { Button("Cancel") { pasting = false } }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Use") {
                        library.storeResume(pasteText, source: "paste")
                        kurzprofil = library.resume?.kurzprofil ?? ""
                        pasteText = ""
                        wordsAdded = nil
                        pasting = false
                    }
                    .fontWeight(.semibold)
                    .disabled(pasteText.trimmingCharacters(in: .whitespacesAndNewlines).count < 40)
                }
            }
        }
    }

    func saveKurzprofil() {
        guard var r = library.resume, r.kurzprofil != kurzprofil else { return }
        r.kurzprofil = kurzprofil
        library.saveResume(r)
    }

    // MARK: Tutor (iOS's three calls, on this phone's tutor)

    func ask(_ system: String, maxTokens: Int) async -> String? {
        guard let r = library.resume else { return nil }
        return try? await store.complete(system: system, user: ResumePrompts.kurzprofilUser(r.fullText), maxTokens: maxTokens)
    }

    func writeKurzprofil() async {
        working = "Writing the Kurzprofil…"
        defer { working = nil }
        guard let raw = await ask(ResumePrompts.kurzprofilSystem, maxTokens: 260) else { return }
        let text = ResumePrompts.cleanKurzprofil(raw)
        guard text.count >= 40, var r = library.resume else { return }
        r.kurzprofil = text
        kurzprofil = text
        library.saveResume(r)
    }

    func splitFacts() async {
        working = "Splitting the facts…"
        defer { working = nil }
        guard let raw = await ask(ResumePrompts.factsSystem, maxTokens: 500) else { return }
        let facts = ResumePrompts.parseFacts(raw)
        guard !facts.isEmpty, var r = library.resume else { return }
        r.facts = facts.map { ResumeFact(text: $0) }
        library.saveResume(r)
    }

    func saveCareerWords() async {
        working = "Picking your career words…"
        defer { working = nil }
        guard let raw = await ask(ResumePrompts.wordsSystem, maxTokens: 300) else { return }
        wordsAdded = library.addCareerWords(Array(StoryStudyService.parsePairs(raw).prefix(12)))
    }
}

/// iOS's `JobWordInspector`: the shared inspector over a posting on Android's tutor. A looked-up
/// word is kept with the posting; a saved one goes into the posting's deck.
@MainActor
enum JobWordInspector {
    static func make(postingID: UUID, onSaved: @escaping () -> Void = {}) -> WordInspectorModel {
        let library = JobPrepLibrary.shared
        let tutors = TutorStore.shared
        let model = tutors.available ?? .gemma4_E2B_german
        let inspector = WordInspectorModel(
            mlxService: tutors,
            model: model,
            isWordSaved: { word in
                guard let posting = library.posting(postingID) else { return false }
                return library.savedWords(for: posting).contains(CardKind.matchKey(word))
            },
            onSave: { german, english in
                var row = JobVocabRow(german: german)
                row.english = english ?? ""
                _ = library.save([row], to: .posting(postingID), newDeckName: "")
                onSaved()
            },
            onLookup: { german, english in
                guard var posting = library.posting(postingID) else { return }
                posting.recordLookup(german: german, english: english)
                if posting.modelRaw == nil { posting.modelRaw = model.rawValue }
                _ = library.save(posting)
            }
        )
        var known: [String: KnownTranslation] = [:]
        for entry in library.posting(postingID)?.lookups ?? [] where known[entry.german.lowercased()] == nil {
            known[entry.german.lowercased()] = KnownTranslation(german: entry.german, english: entry.english,
                                                                source: .earlierLookup)
        }
        inspector.knownTranslations = known
        return inspector
    }
}
