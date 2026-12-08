import Foundation
import SwiftUI
@testable import DieKarteiCore

// Schreiben on Android: the room's hub, the timeline and the typed editor, over `JournalLibrary`.
// Prüfen (JournalCheckView), Neuer Aufsatz (JournalPromptPickerView), the rows, the editor's
// header and prompt card are iOS's own views (SharedViews); their hosts are here. The Pencil page,
// Nachschlagen and Mit dem Coach teilen aren't on Android yet.

// MARK: - The tutor

/// The Schreiben check's tutor (iOS: `WritingMLXTutor`): the phone's llama.cpp tutor, each call
/// under iOS's 90-second watchdog, which also stops the generation when it fires.
extension TutorStore: WritingTutor {
    var modelID: String { (readyModel ?? selected)?.rawValue ?? "" }

    func prepare() async -> String? {
        guard available != nil else { return JournalCheckView.noTutorFooter }
        if await ensureLoaded() { return nil }
        return loadFailure ?? "Couldn't load the tutor."
    }

    func reply(system: String, user: String, maxTokens: Int) async throws -> String {
        let text = try await WritingTutorTimeout.run(seconds: 90, onTimeout: { [weak self] in self?.cancel() }) { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.complete(system: system, user: user, maxTokens: maxTokens)
        }
        return text
    }

    /// The downloaded tutors, for the check's picker.
    var writingTutorOptions: [MLXModel] { MLXModel.ggufTutors.filter(isOnDevice) }
}

// MARK: - Hosts

/// Debug builds: iOS's canned tutor when the `schreiben.debugCanned` default is set (sed it into
/// defaults.xml), so the check's results and Übernehmen can be tried without a model.
@MainActor
enum WritingTutors {
    static var canned: WritingTutor? {
        #if DEBUG
        if WritingCannedTutor.isRequested { return WritingCannedTutor() }
        #endif
        return nil
    }
}

/// Prüfen's `JournalCheckHost` on Android (iOS: `JournalCheckBox`).
@MainActor
final class AndroidJournalCheckHost: JournalCheckHost {
    let entryID: UUID
    let snapshot: JournalEntryRecord
    let library: JournalLibrary
    let tutors: TutorStore

    init(entry: JournalEntryRecord, library: JournalLibrary = .shared, tutors: TutorStore = .shared) {
        self.entryID = entry.id
        self.snapshot = entry
        self.library = library
        self.tutors = tutors
    }

    var checkEntry: any JournalEntryFacts { library.entry(entryID) ?? snapshot }

    var tutorOptions: [MLXModel] { tutors.writingTutorOptions }

    var tutorChoice: MLXModel? {
        get { tutors.available ?? tutorOptions.first }
        set {
            if let newValue, tutors.selectedID != newValue.rawValue { tutors.selectedID = newValue.rawValue }
        }
    }

    var tutorAvailable: Bool { WritingTutors.canned != nil || !tutorOptions.isEmpty }

    func runCheck(_ runner: WritingCheckRunner) async {
        if tutors.available == nil, let first = tutorOptions.first { tutors.selectedID = first.rawValue }
        let id = entryID
        await runner.run(entry: checkEntry, tutor: WritingTutors.canned ?? tutors,
                         memoryHint: { CoachMemory.shared.memory.correctionHint }) { [library] check, text in
            library.record(check, checkedText: text, for: id)
        }
    }

    func applyFix(_ sentence: WritingSentenceCheck) {
        library.applyFix(sentence, to: entryID)
    }
}

/// Neuer Aufsatz's `JournalPromptHost` on Android (iOS: `JournalPromptBox`).
@MainActor
final class AndroidJournalPromptHost: JournalPromptHost {
    let library: JournalLibrary
    let tutors: TutorStore
    /// The new essay, saved.
    let onStart: (JournalEntryRecord) -> Void

    init(library: JournalLibrary = .shared, tutors: TutorStore = .shared, onStart: @escaping (JournalEntryRecord) -> Void) {
        self.library = library
        self.tutors = tutors
        self.onStart = onStart
    }

    var declaredLevel: CEFRLevel { LearnerSettings.shared.germanLevel }

    var shakyFocuses: [GrammarFocus] { CoachMemory.shared.memory.shakyFocuses }

    var tutorAvailable: Bool { WritingTutors.canned != nil || !tutors.writingTutorOptions.isEmpty }

    func makeTutor() -> WritingTutor? {
        if let canned = WritingTutors.canned { return canned }
        guard tutorAvailable else { return nil }
        if tutors.available == nil, let first = tutors.writingTutorOptions.first { tutors.selectedID = first.rawValue }
        return tutors
    }

    func startEssay(de: String, en: String?, promptID: String?, source: JournalPromptSource,
                    focus: GrammarFocus?, target: ClosedRange<Int>?, level: CEFRLevel) {
        onStart(library.makeEssay(de: de, en: en, promptID: promptID, source: source, focus: focus,
                                  target: target, level: level))
    }
}

// MARK: - Hub

/// The Schreiben room (iOS `SchreibenHubView`): today's Tagebuch page, a new entry or essay, the
/// last few things written, and the way to all of them.
struct SchreibenHubView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    /// Üben ▸ Aufsatz prüfen: the essay prompts come up once the hub is on screen (iOS `opensEssayPicker`).
    var opensEssayPicker = false
    @State var library = JournalLibrary.shared
    @State var settings = LearnerSettings.shared
    @State var openedID: UUID?
    @State var pickingPrompt = false

    var recent: [JournalEntryRecord] { Array(library.entries.prefix(5)) }

    var body: some View {
        List {
            Section {
                Button {
                    open(library.todayTagebuch ?? library.make(kind: .tagebuch, level: settings.germanLevel))
                } label: {
                    row(library.todayTagebuch == nil ? BilingualLabel.text("Heute schreiben · Write today", mode: labelMode) : BilingualLabel.text("Weiterschreiben · Continue today's page", mode: labelMode),
                        "A few lines about your day or your German, in German, English or both",
                        systemImage: "book.closed")
                }
                Button {
                    open(library.make(kind: .tagebuch, level: settings.germanLevel))
                } label: {
                    row(BilingualLabel.text("Neuer Eintrag · New entry", mode: labelMode), "Another page for today", systemImage: "plus.circle")
                }
                Button {
                    pickingPrompt = true
                } label: {
                    row(BilingualLabel.text("Neuer Aufsatz · New essay", mode: labelMode), "Write to a prompt, then have the tutor check it sentence by sentence",
                        systemImage: "doc.text")
                }
            } header: {
                Text("Schreiben").themedSectionHeader()
            } footer: {
                Text("Writing is the slow kind of practice: your own words, your own mistakes.")
            }
            .themedListRow()

            if !recent.isEmpty {
                Section {
                    ForEach(recent, id: \.id) { entry in
                        NavigationLink {
                            JournalEntryView(entry: entry)
                        } label: {
                            JournalEntryRow(entry: entry)
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { recent[$0].id }
                        for id in ids { library.delete(id) }
                    }
                } header: {
                    BiSectionHeader("Zuletzt · Recent")
                }
                .themedListRow()
            }

            Section {
                NavigationLink {
                    JournalTimelineView()
                } label: {
                    Label(library.entries.isEmpty ? BilingualLabel.text("Alle Einträge · All entries", mode: labelMode) : BilingualLabel.text(de: "Alle Einträge", en: "All \(library.entries.count)", mode: labelMode),
                          decorativeSystemImage: "calendar")
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(SchreibenTile.title)
        .navigationDestination(isPresented: Binding(get: { openedID != nil }, set: { if !$0 { openedID = nil } })) {
            if let id = openedID, let entry = library.entry(id) {
                JournalEntryView(entry: entry)
                    .id(id)
            }
        }
        .sheet(isPresented: $pickingPrompt) {
            JournalPromptPickerView(host: AndroidJournalPromptHost { entry in open(entry) })
        }
        .startsOnce(opensEssayPicker) { pickingPrompt = true }
    }

    func open(_ entry: JournalEntryRecord) { openedID = entry.id }

    func row(_ title: String, _ subtitle: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(SchreibenTile.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

// MARK: - Timeline

/// Every entry, newest first, by month (iOS `JournalTimelineView`). SkipUI's List draws Sections
/// made by a ForEach as plain rows, so each month's name is a row above its entries.
struct JournalTimelineView: View {
    @State var library = JournalLibrary.shared
    @State var filter: JournalEntries.Filter = .all

    /// Newest day first, then last saved, as iOS's query sorts.
    var shown: [JournalEntryRecord] {
        library.entries.filter { filter.includes($0) }
            .sorted { $0.day != $1.day ? $0.day > $1.day : $0.updatedAt > $1.updatedAt }
    }

    struct Line: Identifiable {
        var month: String
        var entry: JournalEntryRecord?
        var id: String { entry.map { "entry:\($0.id.uuidString)" } ?? "month:\(month)" }
    }

    var lines: [Line] {
        JournalEntries.months(shown).flatMap { month in
            [Line(month: month.label)] + month.entries.map { Line(month: month.label, entry: $0) }
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Filter", selection: $filter) {
                    ForEach(JournalEntries.Filter.allCases) { f in Text(f.label).tag(f) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }

            if shown.isEmpty {
                Section {
                    ContentUnavailableView("Noch nichts geschrieben", systemImage: "square.and.pencil",
                                           description: Text("Your entries and essays will be listed here, month by month."))
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(lines) { line in
                        if let entry = line.entry {
                            NavigationLink {
                                JournalEntryView(entry: entry)
                            } label: {
                                JournalEntryRow(entry: entry)
                            }
                        } else {
                            Text(line.month)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.top, 6)
                        }
                    }
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Alle Einträge")
    }
}

// MARK: - Today

/// The Today plan's "write a few lines" (iOS `JournalTodayWriteView`): today's Tagebuch page,
/// made when this screen appears (never in the planner, which would mint a page on every
/// render), with the day's bank prompt on it when the page is still blank.
struct JournalTodayWriteView: View {
    let prompt: String?
    @State var library = JournalLibrary.shared
    @State var entryID: UUID?

    var body: some View {
        if let id = entryID, let entry = library.entry(id) {
            JournalEntryView(entry: entry)
        } else {
            Color.clear.onAppear(perform: open)
        }
    }

    func open() {
        var page = library.todayTagebuch ?? library.make(kind: .tagebuch, level: LearnerSettings.shared.germanLevel)
        if let frozen = JournalEntries.todayPrompt(prompt, for: page) {
            page.promptID = frozen.id
            page.promptDE = frozen.de
            page.promptEN = frozen.en
            page.promptSourceRaw = frozen.source.rawValue
            page.promptFocusRaw = frozen.focus?.rawValue
            page.touch()
            library.save(page)
        }
        entryID = page.id
    }
}

// MARK: - Editor

/// The editor for a journal entry or an essay, typed (iOS `JournalEntryView`'s keyboard page).
/// The text is edited in a local draft and written to the store a second after the last
/// keystroke; leaving the screen flushes it and credits the words written to today's study day;
/// a minute of writing every minute goes to the day's time while the learner is typing.
struct JournalEntryView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    let entryID: UUID
    let snapshot: JournalEntryRecord

    @State var library = JournalLibrary.shared
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var scenePhase

    @State var draft: String
    @State var titleDraft: String
    @State var saveTask: Task<Void, Never>?
    @State var lastEdit: Date = .distantPast
    @State var showCheck = false
    @State var promptExpanded = true
    @State var confirmDelete = false
    @State var deleted = false

    init(entry: JournalEntryRecord) {
        self.entryID = entry.id
        self.snapshot = entry
        _draft = State(initialValue: entry.text)
        _titleDraft = State(initialValue: entry.title)
    }

    var entry: JournalEntryRecord { library.entry(entryID) ?? snapshot }
    var wordCount: Int { WritingSentences.wordCount(draft) }
    var draftIsEmpty: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                JournalEntryHeader(entry: entry, wordCount: wordCount)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                if entry.hasPrompt {
                    JournalPromptCard(entry: entry, expanded: $promptExpanded, showsStarters: true) { text in
                        // No cursor to type at here: a starter goes on the end of the text.
                        let needsSpace = !(draft.last?.isWhitespace ?? true)
                        draft += (needsSpace ? " " : "") + text
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }

                TextField(BilingualLabel.text("Titel · Title (optional)", mode: labelMode), text: $titleDraft)
                    .font(.title3.weight(.semibold))
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                Divider().padding(.horizontal, 16)

                TextField(entry.kind.editorPlaceholder, text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .frame(maxWidth: .infinity, minHeight: 240, alignment: .topLeading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
        }
        .themedScreen()
        .navigationTitle(entry.kind.germanLabel)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    flush()
                    showCheck = true
                } label: {
                    Image(systemName: entry.hasCheck && !entry.checkIsStale ? "checkmark.seal.fill" : "checkmark.seal")
                        .spokenAs(BilingualLabel.text("Prüfen · Check", mode: labelMode))
                }
                .disabled(draftIsEmpty)
                Menu {
                    Button(BilingualLabel.text("Löschen · Delete", mode: labelMode), role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle").spokenAs("More")
                }
            }
        }
        .sheet(isPresented: $showCheck, onDismiss: { draft = entry.text }) {
            JournalCheckView(host: AndroidJournalCheckHost(entry: entry))
        }
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteEntry() }
        } message: {
            Text("The text goes with it.")
        }
        .onChange(of: draft) { _, _ in scheduleSave() }
        .onChange(of: titleDraft) { _, _ in scheduleSave() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background || phase == .inactive { putDown() }
        }
        .onDisappear { putDown() }
        .task { await tickTime() }
    }

    // MARK: Saving

    func scheduleSave() {
        lastEdit = .now
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            flush()
        }
    }

    func flush() {
        guard !deleted else { return }
        let current = entry
        guard current.text != draft || current.title != titleDraft else { return }
        let text = draft, title = titleDraft
        library.update(entryID) {
            $0.text = text
            $0.title = title
            $0.touch()
        }
    }

    /// Leaving, or the app going away: save now and credit the words.
    func putDown() {
        saveTask?.cancel()
        guard !deleted else { return }
        flush()
        library.creditWords(for: entryID)
    }

    /// A minute of writing a minute, while the learner is typing.
    func tickTime() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled, !deleted else { return }
            if Date.now.timeIntervalSince(lastEdit) < 90 {
                StudyLog.shared.recordTime(.writing, seconds: 60)
            }
        }
    }

    func deleteEntry() {
        saveTask?.cancel()
        deleted = true
        library.delete(entryID)
        dismiss()
    }
}
