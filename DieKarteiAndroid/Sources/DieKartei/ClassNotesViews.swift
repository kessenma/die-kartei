import Foundation
import SwiftUI
@testable import DieKarteiCore
@testable import KarteiStore

// Deutschkurs on Android: the hub, a course, a logged class, a pasted handout, over
// `ClassNotesLibrary`. The course and entry editors, the rows, the help sheet and the teacher's
// report are iOS's own views (SharedViews); the lists and the Save rules are the core's. A
// handout's words are looked up with a double-tap (the shared inspector). Not here yet: PDF and
// photo handouts, the handout's translation, worksheets, the intro wizard and
// checklist, Vor/Nach der Stunde, Sprechen vorbereiten, questions for the teacher and her
// corrections (shown when they come from another device, not edited), decks from documents.

/// A row keyed for one section: SkipUI's List keys every ForEach row of a screen together, and an
/// entry can sit in two sections (homework and this week).
struct ClassListItem<Value>: Identifiable {
    let id: String
    let value: Value
}

extension Array {
    func keyed(_ section: String, _ key: (Element) -> String) -> [ClassListItem<Element>] {
        map { ClassListItem(id: section + "-" + key($0), value: $0) }
    }
}

/// iOS's `JobPrepHeroRow`, the hub's big doors.
struct ClassNotesHeroRow: View {
    let title: String
    let subtitle: String
    let systemImage: String

    @Environment(\.appTheme) var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(ClassNotesTile.tint, in: RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .themedLabel(.headline, size: 18)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .accessibilityHidden(true)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

/// An open homework item with its tick (iOS `ClassHomeworkRow`, written-down homework: the whole
/// row is the checkbox). SkipUI draws every Toggle as a switch, so this is a button.
struct ClassHomeworkCheckRow: View {
    let entry: ClassEntryRecord
    var courseName: String? = nil
    @State var library = ClassNotesLibrary.shared

    var body: some View {
        Button {
            library.setHomeworkDone(!entry.homeworkDone, entry: entry.id)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: entry.homeworkDone ? "checkmark.circle.fill" : "circle")
                    .accessibilityHidden(true)
                    .font(.title3)
                    .foregroundStyle(entry.homeworkDone ? ClassNotesTile.tint : .secondary)
                    .padding(.top, 1)
                ClassHomeworkDetails(entry: entry, courseName: courseName)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(entry.homeworkDone ? .isSelected : .noTraits)
        .accessibilityHint(entry.homeworkDone ? "Done. Mark as not done" : "Mark as done")
    }
}

/// One course deck with its play button.
struct ClassDeckRow: View {
    let deck: DeckRecord
    var owner: String? = nil
    let cardCount: Int

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "rectangle.stack.fill")
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(8)))
            VStack(alignment: .leading, spacing: 2) {
                Text(deck.topic.replacingOccurrences(of: "Class: ", with: ""))
                    .font(.body)
                    .lineLimit(1)
                Text([owner, cardCount == 0 ? "No cards yet" : "\(cardCount) cards"].compactMap { $0 }.joined(separator: " · "))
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
}

// MARK: - Hub

/// The Deutschkurs room (iOS `ClassNotesHubView`): the courses, the two front doors (log a class,
/// add a handout), the homework still open, this week's entries, the decks the courses built.
struct ClassNotesHubView: View {
    /// Meins ▸ + ▸ Unterricht eintragen: the class editor comes up once the hub is on screen.
    var startsLogging = false
    @State var library = ClassNotesLibrary.shared
    @State var decks = DeckLibrary.shared
    @State var settings = LearnerSettings.shared
    @AppStorage("classNotes.lastCourseID") var lastCourseID = ""

    @State var showCourseEditor = false
    @State var showFirstCourseEditor = false
    @State var courseAwaitingHandout: UUID?
    @State var showEntryEditor = false
    @State var showHelp = false
    @State var showHandoutCoursePicker = false
    @State var handoutCourse: ClassListItem<UUID>?
    @State var openedEntryID: UUID?
    @State var studying: DeckRecord?

    var courses: [ClassCourseRecord] { library.activeCourses }
    var preferredCourse: ClassCourseRecord? { ClassNotesLists.preferred(courses, lastID: lastCourseID) }
    var openHomework: [ClassEntryRecord] { ClassNotesLists.openHomework(library.entries) }
    var thisWeek: [ClassEntryRecord] { ClassNotesLists.thisWeek(library.entries) }
    /// The courses' decks that have cards.
    var classDecks: [(deck: DeckRecord, count: Int)] {
        decks.decks.filter { $0.courseIDRaw != nil }
            .map { (deck: $0, count: decks.cards(of: $0).count) }
            .filter { $0.count > 0 }
    }

    var body: some View {
        List {
            coursesSection
            if !courses.isEmpty {
                practiceSection
            }
            if !openHomework.isEmpty {
                homeworkSection
            }
            if !thisWeek.isEmpty {
                weekSection
            }
            if !classDecks.isEmpty {
                decksSection
            }
            if !library.archivedCourses.isEmpty {
                archivedSection
            }
        }
        .themedListScreen()
        .navigationTitle(ClassNotesTile.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showHelp = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .spokenAs("How class notes work")
                }
                Button {
                    showEntryEditor = true
                } label: {
                    Image(systemName: "plus")
                        .spokenAs("Log a class")
                }
            }
        }
        .navigationDestination(isPresented: Binding(get: { openedEntryID != nil }, set: { if !$0 { openedEntryID = nil } })) {
            if let id = openedEntryID {
                ClassEntryDetailView(entryID: id)
                    .id(id)
            }
        }
        .sheet(isPresented: $showEntryEditor) {
            ClassEntryEditorView(entry: nil, course: preferredCourse) { entry in
                openedEntryID = entry.id
            }
        }
        .sheet(isPresented: $showCourseEditor) {
            ClassCourseEditorView(course: nil, defaultLevel: settings.germanLevel)
        }
        .sheet(isPresented: $showFirstCourseEditor, onDismiss: {
            // The handout sheet waits for the editor to be gone, as on iOS.
            guard let id = courseAwaitingHandout else { return }
            courseAwaitingHandout = nil
            startHandout(in: id)
        }) {
            ClassCourseEditorView(
                course: nil,
                defaultLevel: settings.germanLevel,
                onSaved: { course in courseAwaitingHandout = course.id },
                onSkip: { courseAwaitingHandout = library.makeDefaultCourse().id }
            )
        }
        .sheet(item: $handoutCourse) { target in
            ClassHandoutSheet(courseID: target.value) { entryID in
                openedEntryID = entryID
            }
        }
        .sheet(isPresented: $showHelp) {
            ClassNotesHelpSheet()
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .confirmationDialog("Which course is the handout from?", isPresented: $showHandoutCoursePicker, titleVisibility: .visible) {
            ForEach(courses, id: \.id) { course in
                Button(course.courseName) { startHandout(in: course.id) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            library.reload()
            decks.reload()
        }
        .startsOnce(startsLogging) { showEntryEditor = true }
    }

    // MARK: Courses

    var coursesSection: some View {
        Section {
            if courses.isEmpty {
                Button {
                    showEntryEditor = true
                } label: {
                    ClassNotesHeroRow(title: "Log your first class",
                                      subtitle: "What you covered, the new words, the homework. Your course is created with it.",
                                      systemImage: "graduationcap.fill")
                }
                .buttonStyle(.plain)
            } else {
                ForEach(courses.keyed("course") { $0.id.uuidString }) { item in
                    NavigationLink {
                        ClassCourseDetailView(courseID: item.value.id)
                    } label: {
                        library.row(item.value)
                    }
                }
            }
            Button {
                showCourseEditor = true
            } label: {
                Label(courses.isEmpty ? "Set up a course first instead" : "Add a course", decorativeSystemImage: "plus.circle")
            }
        } header: {
            BiSectionHeader("Kurse · Courses")
        } footer: {
            if courses.isEmpty {
                Text("A course is anything with a teacher and a rhythm: a semester at university, a private tutor, a Volkshochschule class. Each keeps its own notes, handouts, and flashcard deck.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    var archivedSection: some View {
        Section {
            ForEach(library.archivedCourses.keyed("archived") { $0.id.uuidString }) { item in
                NavigationLink {
                    ClassCourseDetailView(courseID: item.value.id)
                } label: {
                    library.row(item.value)
                }
            }
        } header: {
            Text("Finished courses").themedSectionHeader()
        }
        .themedListRow()
    }

    // MARK: After class

    var practiceSection: some View {
        Section {
            Button {
                showEntryEditor = true
            } label: {
                ClassNotesHeroRow(title: "Log a class",
                                  subtitle: "What today's class covered: grammar, topics, new words, homework.",
                                  systemImage: "square.and.pencil")
            }
            .buttonStyle(.plain)

            Button {
                startHandout()
            } label: {
                ClassNotesHeroRow(title: "Add a handout",
                                  subtitle: "Pasted text from class. Read it here, kept with the day's entry.",
                                  systemImage: "doc.text.viewfinder")
            }
            .buttonStyle(.plain)
        } header: {
            BiSectionHeader("Nach dem Unterricht · After class")
        } footer: {
            Text("A handout is filed under today's entry for the course; log the class afterwards to add what was covered.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// "Add a handout" needs a course: one, straight in; several, ask which; none, set one up
    /// first (or skip to a plain default).
    func startHandout() {
        if courses.count > 1 {
            showHandoutCoursePicker = true
        } else if let course = courses.first {
            startHandout(in: course.id)
        } else {
            showFirstCourseEditor = true
        }
    }

    func startHandout(in courseID: UUID) {
        lastCourseID = courseID.uuidString
        handoutCourse = ClassListItem(id: UUID().uuidString, value: courseID)
    }

    // MARK: Homework

    var homeworkSection: some View {
        Section {
            ForEach(openHomework.keyed("homework") { $0.id.uuidString }) { item in
                ClassHomeworkCheckRow(entry: item.value,
                                      courseName: courses.count > 1 ? library.course(item.value.course)?.courseName : nil)
            }
        } header: {
            BiSectionHeader("Hausaufgaben · Homework")
        } footer: {
            Text("Tick it off when it's done; it drops off this list and stays with the entry.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // MARK: This week

    var weekSection: some View {
        let week = thisWeek
        return Section {
            ForEach(week.keyed("week") { $0.id.uuidString }) { item in
                NavigationLink {
                    ClassEntryDetailView(entryID: item.value.id)
                } label: {
                    library.row(item.value, showsCourse: courses.count > 1)
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { week[$0].id }
                for id in ids { library.delete(entry: id) }
            }
        } header: {
            BiSectionHeader("Diese Woche · This week")
        } footer: {
            Text("Earlier entries live under each course.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // MARK: Decks

    var decksSection: some View {
        Section {
            ForEach(classDecks.keyed("deck") { $0.deck.id.uuidString }) { item in
                Button {
                    studying = item.value.deck
                } label: {
                    ClassDeckRow(deck: item.value.deck,
                                 owner: library.course(item.value.deck.courseIDRaw.flatMap(UUID.init(uuidString:)))?.courseName,
                                 cardCount: item.value.count)
                }
                .buttonStyle(.plain)
            }
        } header: {
            BiSectionHeader("Kursdecks · Class decks")
        } footer: {
            Text("Each course's own word deck. Also under Library ▸ Decks.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

// MARK: - Course

/// One course (iOS `ClassCourseDetailView`): what it is, the doors to log a class or add a
/// handout, its deck, the report, its open homework, every entry (by week for a dated course, by
/// month otherwise), its handouts.
struct ClassCourseDetailView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    let courseID: UUID
    @State var library = ClassNotesLibrary.shared
    @State var decks = DeckLibrary.shared
    @State var settings = LearnerSettings.shared
    @AppStorage("classNotes.lastCourseID") var lastCourseID = ""
    @Environment(\.dismiss) var dismiss
    @Environment(\.appTheme) var appTheme

    @State var showEditor = false
    @State var showEntryEditor = false
    @State var showHandout = false
    @State var openedEntryID: UUID?
    @State var studying: DeckRecord?

    var course: ClassCourseRecord? { library.course(courseID) }

    /// Every deck on this course: its own word deck, and any other with the course's id.
    var courseDecks: [(deck: DeckRecord, count: Int)] {
        decks.decks.filter { $0.courseIDRaw == courseID.uuidString }.map { (deck: $0, count: decks.cards(of: $0).count) }
    }

    /// The entries as list lines: each group's label ("Woche 3", "November 2026"), then its entries.
    var entryLines: [ClassListItem<ClassEntryRecord?>] {
        let groups = ClassNotesLists.groups(library.entries(of: courseID), courseStart: course?.startDate)
        return groups.flatMap { group in
            [ClassListItem<ClassEntryRecord?>(id: "group-" + group.label, value: nil)]
                + group.entries.map { ClassListItem<ClassEntryRecord?>(id: "entry-" + $0.id.uuidString, value: $0) }
        }
    }

    func groupLabel(_ id: String) -> String { String(id.dropFirst("group-".count)) }

    var body: some View {
        List {
            if let course {
                headerSection(course)
                actionsSection
                decksSection
                loopSection(course)
                let homework = library.openHomework(of: courseID)
                if !homework.isEmpty {
                    Section {
                        ForEach(homework.keyed("homework") { $0.id.uuidString }) { item in
                            ClassHomeworkCheckRow(entry: item.value)
                        }
                    } header: {
                        BiSectionHeader("Hausaufgaben · Homework")
                    }
                    .themedListRow()
                }
                if !course.openQuestions.isEmpty {
                    questionsSection(course)
                }
                entriesSection
                let handouts = library.materials(ofCourse: courseID)
                if !handouts.isEmpty {
                    handoutsSection(handouts)
                }
            }
        }
        .themedListScreen()
        .navigationTitle(course?.courseName ?? ClassNotesTile.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Edit") { showEditor = true }
            }
        }
        .navigationDestination(isPresented: Binding(get: { openedEntryID != nil }, set: { if !$0 { openedEntryID = nil } })) {
            if let id = openedEntryID {
                ClassEntryDetailView(entryID: id)
                    .id(id)
            }
        }
        .sheet(isPresented: $showEditor) {
            ClassCourseEditorView(course: course, defaultLevel: settings.germanLevel, onDeleted: { dismiss() })
        }
        .sheet(isPresented: $showEntryEditor) {
            ClassEntryEditorView(entry: nil, course: course) { entry in
                openedEntryID = entry.id
            }
        }
        .sheet(isPresented: $showHandout) {
            ClassHandoutSheet(courseID: courseID) { entryID in
                openedEntryID = entryID
            }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .onAppear {
            lastCourseID = courseID.uuidString
            decks.reload()
        }
    }

    func headerSection(_ course: ClassCourseRecord) -> some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: course.kind.systemImage)
                    .accessibilityHidden(true)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(ClassNotesTile.tint, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(12), style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(course.kind.label)
                        .font(.subheadline.weight(.semibold))
                    if let teacher = course.teacher, !teacher.isEmpty {
                        Text(teacher).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let goal = course.goal, !goal.isEmpty {
                        Text(goal).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        if let level = course.level {
                            Text(level.rawValue)
                        }
                        if let start = course.startDate {
                            if let end = course.endDate {
                                Text("\(start.formatted(date: .abbreviated, time: .omitted)) – \(end.formatted(date: .abbreviated, time: .omitted))")
                            } else {
                                Text("From \(start.formatted(date: .abbreviated, time: .omitted))")
                            }
                        }
                        if let week = course.currentWeekLabel {
                            Text(week).foregroundStyle(ClassNotesTile.tint)
                        }
                        if course.isArchived {
                            Text("Finished")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 4)
            if let url = course.pageURL {
                Link(destination: url) {
                    Label("Open the course page", decorativeSystemImage: "link")
                }
            }
            if let mail = course.teacherMailURL {
                Link(destination: mail) {
                    Label("Write to \(course.teacher ?? "the teacher")", decorativeSystemImage: "envelope")
                }
            }
        }
        .themedListRow()
    }

    var actionsSection: some View {
        Section {
            Button {
                showEntryEditor = true
            } label: {
                ActivityRow("Log a class", "Grammar, topics, new words, homework", "square.and.pencil")
            }
            .buttonStyle(.plain)
            Button {
                showHandout = true
            } label: {
                ActivityRow("Add a handout", "Pasted text, filed under today", "doc.text.viewfinder")
            }
            .buttonStyle(.plain)
        }
        .themedListRow()
    }

    var decksSection: some View {
        let all = courseDecks
        return Section {
            if all.isEmpty {
                Text("No decks yet. Words you log and save build the course's own deck.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(all.keyed("deck") { $0.deck.id.uuidString }) { item in
                Button {
                    studying = item.value.deck
                } label: {
                    ClassDeckRow(deck: item.value.deck, cardCount: item.value.count)
                }
                .buttonStyle(.plain)
                .disabled(item.value.count == 0)
            }
        } header: {
            Text("Decks").themedSectionHeader()
        } footer: {
            if !all.isEmpty {
                Text("Also under Library ▸ Decks.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    /// The loop around a session: on Android only the report so far.
    func loopSection(_ course: ClassCourseRecord) -> some View {
        Section {
            NavigationLink {
                TeacherReportView(course: course)
            } label: {
                ActivityRow(BilingualLabel.text("Bericht für die Lehrerin · Report", mode: labelMode), "What the app saw since your last session, to send", "doc.text")
            }
        } header: {
            BiSectionHeader("Rund um die Stunde · Around a session")
        }
        .themedListRow()
    }

    /// The questions parked for the teacher (made on another device; read here).
    func questionsSection(_ course: ClassCourseRecord) -> some View {
        Section {
            ForEach(course.openQuestions.keyed("question") { $0.id }) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.value.text)
                    if !item.value.context.isEmpty {
                        Text(item.value.context).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            BiSectionHeader("Fragen an die Lehrerin · Questions")
        }
        .themedListRow()
    }

    var entriesSection: some View {
        let lines = entryLines
        return Section {
            if lines.isEmpty {
                Text("No entries yet. Log a class to start.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(lines) { line in
                if let entry = line.value {
                    NavigationLink {
                        ClassEntryDetailView(entryID: entry.id)
                    } label: {
                        library.row(entry)
                    }
                } else {
                    Text(groupLabel(line.id))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }
            }
        } header: {
            BiSectionHeader("Einträge · Entries")
        }
        .themedListRow()
    }

    func handoutsSection(_ handouts: [ClassMaterialRecord]) -> some View {
        Section {
            ForEach(handouts.keyed("handout") { $0.id.uuidString }) { item in
                NavigationLink {
                    ClassMaterialDetailView(materialID: item.value.id)
                } label: {
                    ClassMaterialRow(material: item.value)
                }
            }
        } header: {
            Text("Handouts").themedSectionHeader()
        }
        .themedListRow()
    }
}

// MARK: - Entry

/// One logged class (iOS `ClassEntryDetailView`): what it covered (each grammar point opens its
/// quick lesson), the new words (into the course deck in one tap), the notes, the homework with its
/// tick, the handouts.
struct ClassEntryDetailView: View {
    let entryID: UUID
    @State var library = ClassNotesLibrary.shared
    @State var decks = DeckLibrary.shared
    @Environment(\.appTheme) var appTheme

    @State var showEditor = false
    @State var lessonFocus: GrammarFocus?
    @State var showHandout = false
    /// Briefly the count after "Add to deck", to confirm.
    @State var addedCount: Int?
    @State var studying: DeckRecord?
    @State var openedMaterialID: UUID?

    var entry: ClassEntryRecord? { library.entry(entryID) }
    var course: ClassCourseRecord? { library.course(entry?.course) }
    var deck: DeckRecord? { course.flatMap(library.deck(of:)) }

    var body: some View {
        List {
            if let entry {
                headerSection(entry)
                coveredSection(entry)
                wordsSection(entry)
                if !entry.notes.isEmpty {
                    Section {
                        Text(entry.notes)
                            .font(.body)
                            .textSelection(.enabled)
                    } header: {
                        BiSectionHeader("Notizen · Notes")
                    }
                    .themedListRow()
                }
                if entry.hasHomework {
                    Section {
                        ClassHomeworkCheckRow(entry: entry)
                    } header: {
                        BiSectionHeader("Hausaufgabe · Homework")
                    }
                    .themedListRow()
                }
                materialsSection(entry)
                if !entry.teacherCorrections.isEmpty {
                    correctionsSection(entry)
                }
            }
        }
        .themedListScreen()
        .navigationTitle(entry.map(library.title(of:)) ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Edit") { showEditor = true }
            }
        }
        .sheet(isPresented: $showEditor) {
            ClassEntryEditorView(entry: entry, course: course)
        }
        .sheet(item: $lessonFocus) { focus in
            GrammarLessonSheet(focus: focus)
        }
        .sheet(isPresented: $showHandout) {
            if let courseID = course?.id {
                ClassHandoutSheet(courseID: courseID, entryID: entryID) { _ in }
            }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .navigationDestination(isPresented: Binding(get: { openedMaterialID != nil }, set: { if !$0 { openedMaterialID = nil } })) {
            if let id = openedMaterialID {
                ClassMaterialDetailView(materialID: id)
            }
        }
    }

    func headerSection(_ entry: ClassEntryRecord) -> some View {
        Section {
            HStack(spacing: 10) {
                Text(entry.date.formatted(date: .complete, time: .omitted))
                    .font(.subheadline)
                Spacer()
                if let week = course?.weekNumber(for: entry.date) {
                    Text("Woche \(week)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ClassNotesTile.tint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(ClassNotesTile.tint.opacity(0.12), in: appTheme.pillShape)
                }
            }
            if let course {
                Label(course.courseName, decorativeSystemImage: course.kind.systemImage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .themedListRow()
    }

    func coveredSection(_ entry: ClassEntryRecord) -> some View {
        let foci = entry.grammarFoci
        return Section {
            if foci.isEmpty && entry.topics.isEmpty {
                Text("Nothing tagged yet. Edit the entry to add the grammar and topics the class covered.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !foci.isEmpty {
                WrapLayout(spacing: 6) {
                    ForEach(foci) { focus in
                        FilterPill(label: focus.germanLabel, systemImage: "book", tint: ClassNotesTile.tint, isOn: false) {
                            lessonFocus = focus
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            if !entry.topics.isEmpty {
                WrapLayout(spacing: 6) {
                    ForEach(entry.topics, id: \.self) { topic in
                        Text(topic)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(ThemeSystemColor.tertiaryFill, in: appTheme.pillShape)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            BiSectionHeader("Behandelt · Covered")
        } footer: {
            if !foci.isEmpty {
                Text("Tap a grammar point for its quick lesson.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    func wordsSection(_ entry: ClassEntryRecord) -> some View {
        let words = entry.words
        let pending = words.filter { $0.isComplete && !$0.addedToDeck }.count
        let deckCount = deck.map { decks.cards(of: $0).count } ?? 0
        return Section {
            if words.isEmpty {
                Text("No words logged. Edit the entry to add the ones the class introduced.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(words) { word in
                    HStack(spacing: 10) {
                        Text(word.german)
                            .fontWeight(.medium)
                        Spacer()
                        if word.english.isEmpty {
                            Text("no translation yet")
                                .foregroundStyle(.tertiary)
                                .italic()
                        } else {
                            Text(word.english)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                        if word.addedToDeck {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ClassNotesTile.tint)
                                .spokenAs("In the deck")
                        }
                        Button {
                            SpeechService.shared.speak(word.german)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                                .spokenAs("Say \(word.german)")
                        }
                        .buttonStyle(.borderless)
                    }
                    .font(.subheadline)
                }

                Button {
                    addWordsToDeck()
                } label: {
                    Label(
                        addedCount.map { "Added \($0) to the course deck" }
                            ?? (pending == 0 ? "All in the course deck" : "Add \(pending) to the course deck"),
                        decorativeSystemImage: addedCount != nil ? "checkmark.circle.fill" : "rectangle.stack.badge.plus"
                    )
                }
                .disabled(pending == 0 || addedCount != nil || course == nil)

                if let deck, deckCount > 0 {
                    Button {
                        studying = deck
                    } label: {
                        Label("Study the course deck (\(deckCount))", decorativeSystemImage: "rectangle.stack.fill")
                    }
                }
            }
        } header: {
            BiSectionHeader("Neue Wörter · New words")
        } footer: {
            if !words.isEmpty {
                Text("Words with both sides go into the course's flashcard deck. Ones without a translation wait.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    func materialsSection(_ entry: ClassEntryRecord) -> some View {
        let handouts = library.materials(of: entry.id)
        return Section {
            ForEach(handouts.keyed("handout") { $0.id.uuidString }) { item in
                Button {
                    openedMaterialID = item.value.id
                } label: {
                    ClassMaterialRow(material: item.value)
                }
                .buttonStyle(.plain)
            }
            Button {
                showHandout = true
            } label: {
                Label("Add a handout", decorativeSystemImage: "doc.text.viewfinder")
            }
            .disabled(course == nil)
        } header: {
            Text("Handouts").themedSectionHeader()
        } footer: {
            Text("Pasted text from this class, kept with the entry.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// What the teacher corrected (iOS `TeacherCorrectionsSection`; made on another device, read here).
    func correctionsSection(_ entry: ClassEntryRecord) -> some View {
        Section {
            ForEach(entry.teacherCorrections.keyed("correction") { $0.id }) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.value.said).strikethrough().foregroundStyle(.secondary)
                    Text(item.value.better)
                    if !item.value.note.isEmpty {
                        Text(item.value.note).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            BiSectionHeader("Korrekturen der Lehrerin · Corrections")
        }
        .themedListRow()
    }

    func addWordsToDeck() {
        let added = library.saveWords(of: entryID)
        decks.reload()
        addedCount = added
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            addedCount = nil
        }
    }
}

// MARK: - Handouts

/// Add a handout (iOS `ClassMaterialImportView`, its Paste text way): the text, then a check of
/// the title, filed under the course's entry for today (or the entry it was opened from).
struct ClassHandoutSheet: View {
    let courseID: UUID
    /// Set when opened from an entry: the handout goes there instead of today's entry.
    var entryID: UUID? = nil
    /// Gets the entry the handout went to.
    let onAttached: (UUID) -> Void

    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @State var title = ""
    @State var reviewing = false
    @FocusState var focused: Bool

    var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 220)
                        .focused($focused)
                } header: {
                    Text("Handout text").themedSectionHeader()
                } footer: {
                    Text("Paste the whole thing. German is what the reader is for; English parts are fine to leave in.")
                        .font(.caption2)
                }
                .themedListRow()

                Section {
                    Button {
                        focused = false
                        title = ClassNotesText.pastedTitle(trimmed)
                        reviewing = true
                    } label: {
                        Text("Next").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ClassNotesTile.tint)
                    .disabled(trimmed.count < 20)
                }
                .listRowBackground(Color.clear)
            }
            .themedListScreen()
            .navigationTitle("Paste text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $reviewing) {
                review
            }
        }
    }

    /// iOS's `ClassMaterialReviewView`: the title and the text to check before attaching.
    var review: some View {
        let cleaned = ClassNotesText.cleaned(trimmed)
        return Form {
            Section {
                TextField("Title", text: $title)
            } header: {
                Text("Title").themedSectionHeader()
            } footer: {
                Text("How the handout is listed: \"Arbeitsblatt Dativ\", \"Kapitel 4 Wortliste\".")
                    .font(.caption2)
            }
            .themedListRow()

            Section {
                Text(cleaned)
                    .font(.callout)
                    .lineLimit(14)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Text · \(cleaned.split { $0 == " " || $0 == "\n" }.count) Wörter").themedSectionHeader()
            }
            .themedListRow()

            Section {
                Button {
                    attach(cleaned)
                } label: {
                    Text("Attach to this class").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(ClassNotesTile.tint)
            }
            .listRowBackground(Color.clear)
        }
        .themedListScreen()
        .navigationTitle("Check the handout")
        .navigationBarTitleDisplayMode(.inline)
    }

    func attach(_ cleaned: String) {
        let library = ClassNotesLibrary.shared
        let filed = library.addPastedHandout(title: title, text: cleaned, courseID: courseID, entryID: entryID)
        dismiss()
        onAttached(filed)
    }
}

/// One handout (iOS `ClassMaterialDetailView`): the text to read, a double-tap on a word for its
/// English (iOS's inspector, on the phone's tutor) and a save into the course's deck, and the words
/// looked up in it.
struct ClassMaterialDetailView: View {
    let materialID: UUID
    @State var library = ClassNotesLibrary.shared
    @State var addedCount: Int?
    @State var confirmDelete = false
    @State var inspector: WordInspectorModel?
    @State var savedWords: Set<String> = []
    @Environment(\.dismiss) var dismiss

    var material: ClassMaterialRecord? { library.material(materialID) }

    var body: some View {
        List {
            if let material {
                Section {
                    HStack(spacing: 8) {
                        Label(material.sourceKind.label, decorativeSystemImage: material.sourceKind.systemImage)
                        Spacer()
                        Text("\(material.wordCount) Wörter")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    let looked = Set(material.lookups.map { $0.german.lowercased() })
                    ForEach(Array(Self.paragraphs(material.text).enumerated()).keyed("para") { "\($0.offset)" }) { item in
                        TappableGermanText(text: item.value.element, savedWords: savedWords, lookedUpWords: looked) { word in
                            inspector?.inspect(word)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } header: {
                    BiSectionHeader("Lesen · Read")
                } footer: {
                    Text("Double-tap a word for its English and to save it to the course deck.")
                        .font(.caption2)
                }
                .themedListRow()

                let lookups = material.lookups
                if !lookups.isEmpty {
                    Section {
                        ForEach(lookups.keyed("lookup") { $0.id }) { item in
                            HStack {
                                Text(item.value.german).fontWeight(.medium)
                                Spacer()
                                Text(item.value.english).foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                        }
                        Button {
                            let added = library.saveAllLookups(of: materialID)
                            DeckLibrary.shared.reload()
                            addedCount = added
                        } label: {
                            Label(addedCount.map { $0 == 0 ? "All in the course deck" : "Added \($0) to the course deck" }
                                    ?? "Add all to the course deck",
                                  decorativeSystemImage: "rectangle.stack.badge.plus")
                        }
                        .disabled(addedCount != nil)
                    } header: {
                        BiSectionHeader("Nachgeschlagen · Looked up")
                    }
                    .themedListRow()
                }

                Section {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete handout", decorativeSystemImage: "trash")
                    }
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(material?.title ?? "Handout")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete this handout?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                library.delete(material: materialID)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: Binding(
            get: { inspector?.inspectedWord != nil },
            set: { if !$0 { inspector?.dismissInspector() } }
        )) {
            if let inspector {
                WordInspectorSheet(source: inspector,
                                   footer: "Saved words go into the course's deck — find it under Library ▸ Decks.")
            }
        }
        .onAppear {
            if inspector == nil { inspector = makeInspector() }
            refreshSavedWords()
        }
        .onDisappear { inspector?.tearDown() }
    }

    /// The handout's paragraphs (blank lines apart; single line breaks stay within one).
    static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var courseID: UUID? { library.entry(material?.entry)?.course }

    func refreshSavedWords() {
        savedWords = courseID.map { library.savedWords(courseID: $0) } ?? []
    }

    /// iOS's `ClassWordInspector.make`: lookups kept with the handout, saves into the course deck.
    func makeInspector() -> WordInspectorModel {
        let library = self.library
        let materialID = self.materialID
        let tutors = TutorStore.shared
        let model = tutors.available ?? .gemma4_E2B_german
        let course = courseID
        let inspector = WordInspectorModel(
            mlxService: tutors,
            model: model,
            isWordSaved: { word in
                guard let course else { return false }
                return library.savedWords(courseID: course).contains(CardKind.matchKey(word))
            },
            onSave: { german, english in
                guard let course else { return }
                library.saveWord(german: german, english: english, courseID: course)
                refreshSavedWords()
            },
            onLookup: { german, english in
                library.recordLookup(german: german, english: english, materialID: materialID, model: model)
            }
        )
        var known: [String: KnownTranslation] = [:]
        for entry in material?.lookups ?? [] where known[entry.german.lowercased()] == nil {
            known[entry.german.lowercased()] = KnownTranslation(german: entry.german, english: entry.english,
                                                                source: .earlierLookup)
        }
        inspector.knownTranslations = known
        return inspector
    }
}
