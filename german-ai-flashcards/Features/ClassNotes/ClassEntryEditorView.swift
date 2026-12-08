//
//  ClassEntryEditorView.swift
//  german-ai-flashcards
//
//  Logging one class, or editing the log later: which course and day, what grammar and topics
//  were covered, the new words, notes, and the homework. Built as a draft in local state and
//  written back in one go on Save, so Cancel leaves the entry as it was. Shared with Android: what
//  Save writes is the core's `ClassEntryEdit`, and each app stores it (and reads its courses) in
//  ClassEntryEditorView+Platform.swift (`ClassEntryRef` is iOS's `ClassEntry`, Android's record).
//

#if !os(Android)
import SwiftData
#endif
import SwiftUI

struct ClassEntryEditorView: View {
    /// Nil creates a new entry.
    var entry: ClassEntryRef?
    /// The course a new entry starts under; the picker can change it while several exist.
    var course: ClassCourseRef?
    var onSaved: (ClassEntryRef) -> Void = { _ in }

    @Environment(\.dismiss) var dismiss
    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @Environment(\.appTheme) var appTheme
    @AppStorage("classNotes.lastCourseID") var lastCourseID = ""

    @State var selectedCourseID: UUID?
    @State var newCourseName = "Deutschkurs"
    @State var newCourseKind: ClassCourseKind = .course
    @State var date = Date()
    @State var title = ""
    @State var foci: Set<GrammarFocus> = []
    @State var topics: [String] = []
    @State var topicDraft = ""
    @State var words: [ClassWord] = []
    @State var notes = ""
    @State var homework = ""
    @State var hasDue = false
    @State var due = Date()
    @State var showPasteList = false
    @State var loaded = false
    @FocusState var focused: EntryEditorField?

    enum EntryEditorField: Hashable {
        case courseName, title, topic, notes, homework
        case wordGerman(UUID), wordEnglish(UUID)
    }

    /// The courses still running, in the hub's order (`allCourses` is each app's).
    var courses: [ClassCourseRef] { allCourses.filter { !$0.isArchived } }
    private var isNew: Bool { entry == nil }

    /// Nothing worth saving yet.
    private var draftIsEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && homework.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && foci.isEmpty && topics.isEmpty
            && !words.contains { !$0.trimmedGerman.isEmpty }
    }

    private var needsCourseName: Bool {
        isNew && courses.isEmpty && newCourseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                courseSection
                whenSection
                grammarSection
                topicsSection
                wordsSection
                notesSection
                homeworkSection
            }
            .themedListScreen()
            .navigationTitle(isNew ? "Log a class" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(draftIsEmpty || needsCourseName)
                }
                // Android: a keyboard group lands in the top bar (its Spacer pushes Save onto Cancel).
                #if !os(Android)
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = nil }
                }
                #endif
            }
            .sheet(isPresented: $showPasteList) {
                ClassWordListPasteSheet { parsed in
                    merge(parsed)
                }
            }
            .onAppear(perform: load)
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var courseSection: some View {
        Section {
            if let entry, let courseName = courseName(of: entry) {
                LabeledContent("Course", value: courseName)
            } else if courses.isEmpty {
                TextField("Course name", text: $newCourseName)
                    .focused($focused, equals: .courseName)
                Picker("Kind", selection: $newCourseKind) {
                    ForEach(ClassCourseKind.allCases) { kind in
                        Text(kind.label).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
            } else {
                Picker("Course", selection: $selectedCourseID) {
                    ForEach(courses, id: \.id) { course in
                        Text(course.courseName).tag(Optional(course.id))
                    }
                }
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Kurs · Course")).themedSectionHeader()
        } footer: {
            if isNew && courses.isEmpty {
                Text("Your first course is created with this entry. \(newCourseKind.blurb) Teacher, level, and dates (or the number of weeks) can be added later from its page.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    private var whenSection: some View {
        Section {
            DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            TextField("Title", text: $title)
                .focused($focused, equals: .title)
        } header: {
            Text(verbatim: BilingualLabel.text("Unterricht · Class")).themedSectionHeader()
        } footer: {
            Text("A title is optional: \"Kapitel 4 · Wechselpräpositionen\", \"Bewerbungsgespräch üben\". Without one the entry is named after its week or day.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var grammarSection: some View {
        Section {
            WrapLayout(spacing: 6) {
                ForEach(GrammarFocus.allCases) { focus in
                    FilterPill(
                        label: focus.germanLabel,
                        tint: ClassNotesTile.tint,
                        isOn: foci.contains(focus),
                        showsClearGlyph: false
                    ) {
                        withAnimation(Motion.snappy(duration: 0.2)) {
                            if foci.contains(focus) { foci.remove(focus) } else { foci.insert(focus) }
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text(verbatim: BilingualLabel.text("Grammatik · Grammar covered")).themedSectionHeader()
        } footer: {
            let selected = GrammarFocus.allCases.filter { foci.contains($0) }
            Text(selected.isEmpty
                 ? "Tap what the class worked on. These are the same structures the coach tracks."
                 : selected.map { "\($0.germanLabel): \($0.englishLabel)" }.joined(separator: " · "))
                .font(.caption2)
        }
        .themedListRow()
    }

    private var topicsSection: some View {
        Section {
            if !topics.isEmpty {
                WrapLayout(spacing: 6) {
                    ForEach(topics, id: \.self) { topic in
                        FilterPill(label: topic, tint: ClassNotesTile.tint, isOn: true) {
                            withAnimation(Motion.snappy(duration: 0.2)) { topics.removeAll { $0 == topic } }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            TextField("Add a topic", text: $topicDraft)
                .focused($focused, equals: .topic)
                .submitLabel(.done)
                .onSubmit(addTopic)
        } header: {
            Text(verbatim: BilingualLabel.text("Themen · Topics")).themedSectionHeader()
        } footer: {
            Text("Themes rather than grammar: \"Wohnen\", \"Im Restaurant\", \"Lebenslauf\". Return adds one; tap a topic to remove it.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var wordsSection: some View {
        Section {
            ForEach($words) { $word in
                HStack(spacing: 10) {
                    TextField("German", text: $word.german)
                        .focused($focused, equals: .wordGerman(word.id))
                        .textInputAutocapitalization(.never)
                        .submitLabel(.next)
                        .onSubmit { focused = .wordEnglish(word.id) }
                    Divider()
                    TextField("English", text: $word.english)
                        .focused($focused, equals: .wordEnglish(word.id))
                        .textInputAutocapitalization(.never)
                        .submitLabel(.next)
                        .onSubmit { addWord() }
                    if word.addedToDeck {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(ClassNotesTile.tint)
                            .spokenAs("In the deck")
                    }
                }
            }
            .onDelete { offsets in words.remove(atOffsets: offsets) }

            Button {
                addWord()
            } label: {
                Label("Add a word", decorativeSystemImage: "plus.circle")
            }
            Button {
                focused = nil
                showPasteList = true
            } label: {
                Label("Paste a list", decorativeSystemImage: "doc.on.clipboard")
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Neue Wörter · New words")).themedSectionHeader()
        } footer: {
            Text("Write nouns with their article (der Tisch). The English side can wait; words with both sides can go into the course deck from the entry.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var notesSection: some View {
        Section {
            TextEditor(text: $notes)
                .frame(minHeight: 140)
                .focused($focused, equals: .notes)
        } header: {
            Text(verbatim: BilingualLabel.text("Notizen · Notes")).themedSectionHeader()
        } footer: {
            Text("Anything else from the class, in whichever language it comes.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var homeworkSection: some View {
        Section {
            TextField("Assignment", text: $homework, axis: .vertical)
                .focused($focused, equals: .homework)
                .lineLimit(1...5)
            Toggle("Due date", isOn: $hasDue.animation())
            if hasDue {
                DatePicker("Due", selection: $due, displayedComponents: .date)
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Hausaufgabe · Homework")).themedSectionHeader()
        } footer: {
            Text("Stays on the Deutschkurs page until you tick it off.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // MARK: - Actions

    private func addTopic() {
        let topic = topicDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !topic.isEmpty else { return }
        let added = ClassEntryEdit.adding(topic: topic, to: topics)
        if added != topics {
            withAnimation(Motion.snappy(duration: 0.2)) { topics = added }
        }
        topicDraft = ""
    }

    private func addWord() {
        // Reuse a trailing blank row rather than stacking empties.
        if let last = words.last, last.trimmedGerman.isEmpty {
            focused = .wordGerman(last.id)
            return
        }
        let word = ClassWord(german: "")
        words.append(word)
        focused = .wordGerman(word.id)
    }

    /// Fold a pasted list into the rows: new keys appended, an existing row gains a translation it
    /// was missing.
    private func merge(_ parsed: [ClassWord]) {
        let merged = ClassWord.merge(parsed, into: words)
        withAnimation(Motion.snappy(duration: 0.2)) { words = merged }
    }

    // MARK: - Load / save

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let entry {
            date = entry.date
            title = entry.title
            foci = Set(entry.grammarFoci)
            topics = entry.topics
            words = entry.words
            notes = entry.notes
            homework = entry.homework
            hasDue = entry.homeworkDue != nil
            due = entry.homeworkDue ?? Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
        } else {
            selectedCourseID = course?.id
                ?? courses.first { $0.id.uuidString == lastCourseID }?.id
                ?? courses.first?.id
            due = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
            if courses.isEmpty { focused = .courseName } else { focused = .title }
        }
    }

    private func save() {
        focused = nil
        addTopic()
        let edit = ClassEntryEdit(date: date, title: title, foci: foci, topics: topics, words: words, notes: notes,
                                  homework: homework, hasDue: hasDue, due: due)
        let target = persist(edit)
        dismiss()
        onSaved(target)
    }
}

// MARK: - Paste a list

/// A vocabulary list pasted in one go, one word per line, parsed by `ClassWord.parseList`.
struct ClassWordListPasteSheet: View {
    var onParsed: ([ClassWord]) -> Void

    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @FocusState var focused: Bool

    private var parsed: [ClassWord] { ClassWord.parseList(text) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 200)
                        .focused($focused)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("One word per line").themedSectionHeader()
                } footer: {
                    Text("der Tisch – table\ngehen = to go\nBuch: book\nA bare German word is fine too.")
                        .font(.caption2)
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Paste a list")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { focused = true }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    let count = parsed.count
                    Button(count == 0 ? "Add" : "Add \(count)") {
                        onParsed(parsed)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(count == 0)
                }
                // Android: a keyboard group lands in the top bar (its Spacer pushes Save onto Cancel).
                #if !os(Android)
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
                #endif
            }
        }
    }
}

// MARK: - Preview

#if !os(Android)
#Preview("Entry editor · 4 themes") {
    ForEach(AppTheme.allCases) { theme in
        ClassEntryEditorView(entry: nil, course: nil)
            .environment(\.appTheme, theme)
    }
}
#endif
