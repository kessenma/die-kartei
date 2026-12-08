//
//  ClassCourseEditorView.swift
//  german-ai-flashcards
//
//  Create or edit a course: what it is, who teaches it or what it is for, its level, and its
//  dates when it has them (a start plus a length in weeks, or an end date; the two stay in step).
//  An existing course can also be archived (finished, kept) or deleted (with its entries and
//  handouts; the deck stays in the Library). Shared with Android: what Save writes is the core's
//  `ClassCourseEdit`, and each app stores it in ClassCourseEditorView+Platform.swift (`ClassCourseRef`
//  is iOS's `ClassCourse`, Android's course record).
//

#if !os(Android)
import SwiftData
#endif
import SwiftUI

struct ClassCourseEditorView: View {
    /// Nil creates a new course.
    var course: ClassCourseRef?
    /// The learner's declared level, offered as the default for a new course.
    var defaultLevel: CEFRLevel = .a2
    var onSaved: (ClassCourseRef) -> Void = { _ in }
    /// Called after a delete, so the screen that showed the course can leave.
    var onDeleted: () -> Void = {}
    /// The kind a new course starts on.
    var initialKind: ClassCourseKind = .course
    /// Set when the editor stands between the learner and something they asked for (adding a
    /// handout with no course yet): a "Skip for now" row then lets them go on without setting up.
    var onSkip: (() -> Void)? = nil

    @Environment(\.dismiss) var dismiss
    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @Environment(\.appTheme) var appTheme

    @State var name = ""
    @State var kind: ClassCourseKind = .course
    @State var teacher = ""
    @State var teacherEmail = ""
    @State var courseURL = ""
    @State var goal = ""
    @State var levelRaw = ""
    @State var hasDates = false
    @State var startDate = Date()
    @State var endDate = Date()
    @State var weeks = 14
    /// Once the learner flips the dates toggle themselves, changing the kind stops flipping it.
    @State var datesTouched = false
    @State var isArchived = false
    /// When it meets (roadmap item 12).
    @State var weekdays: Set<Int> = []
    @State var hasTime = false
    @State var time = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State var hasNextSession = false
    @State var nextSession = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    @State var showDeleteConfirm = false
    @State var loaded = false
    @FocusState var focused: CourseEditorField?

    enum CourseEditorField: Hashable { case name, teacher, email, link, goal }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                kindSection
                detailsSection
                levelSection
                datesSection
                scheduleSection
                if course != nil {
                    statusSection
                }
                if course == nil, onSkip != nil {
                    skipSection
                }
            }
            .themedListScreen()
            .navigationTitle(course == nil ? "New course" : "Edit course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty)
                }
                // Android: a keyboard group lands in the top bar (its Spacer pushes Save onto Cancel).
                #if !os(Android)
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = nil }
                }
                #endif
            }
            .confirmationDialog(
                "Delete this course?",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete course and its entries", role: .destructive) { deleteCourse() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every entry and handout goes with it. The flashcard deck stays in the Library.")
            }
            .onAppear(perform: load)
            .onChange(of: kind) { _, newKind in
                // A new course's dates follow its kind until the learner decides: a term course
                // has weeks, a tutor usually doesn't.
                guard course == nil, !datesTouched else { return }
                withAnimation { hasDates = newKind == .course }
            }
        }
    }

    // MARK: - Sections

    private var nameSection: some View {
        Section {
            TextField("Course name", text: $name)
                .focused($focused, equals: .name)
                .submitLabel(.next)
                .onSubmit { focused = .teacher }
        } header: {
            Text("Name").themedSectionHeader()
        } footer: {
            Text("As you'd say it: \"Deutsch A2 an der Uni\", \"HR-Deutsch mit Anna\".")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var kindSection: some View {
        Section {
            Picker("Kind", selection: $kind) {
                ForEach(ClassCourseKind.allCases) { kind in
                    Text(kind.label).tag(kind)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("What kind of course").themedSectionHeader()
        } footer: {
            Text(kind.blurb)
                .font(.caption2)
        }
        .themedListRow()
    }

    private var detailsSection: some View {
        Section {
            TextField("Teacher or tutor", text: $teacher)
                .focused($focused, equals: .teacher)
                .submitLabel(.next)
                .onSubmit { focused = .email }
            TextField("Teacher's email", text: $teacherEmail)
                .focused($focused, equals: .email)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .onSubmit { focused = .link }
            TextField("Course page (Moodle, Canvas…)", text: $courseURL)
                .focused($focused, equals: .link)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .onSubmit { focused = .goal }
            TextField("Goal", text: $goal, axis: .vertical)
                .focused($focused, equals: .goal)
                .lineLimit(1...3)
        } header: {
            Text("Details").themedSectionHeader()
        } footer: {
            Text("All optional. The email and the course page become one-tap links on the course's page. The goal is what the course is for, in your words: \"pass the B1 exam\", \"HR German for job applications\"; the tutors will read it later.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var levelSection: some View {
        Section {
            Picker("Level", selection: $levelRaw) {
                Text("Not set").tag("")
                ForEach(CEFRLevel.allCases) { level in
                    Text("\(level.rawValue) · \(level.englishLabel)").tag(level.rawValue)
                }
            }
        } header: {
            Text("Level").themedSectionHeader()
        } footer: {
            Text("The level the course is pitched at, if you know it.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// Weekdays in the calendar's order, Monday first where the locale starts there.
    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private var scheduleSection: some View {
        Section {
            HStack(spacing: 6) {
                ForEach(orderedWeekdays, id: \.self) { day in
                    let on = weekdays.contains(day)
                    Button {
                        if on { weekdays.remove(day) } else { weekdays.insert(day) }
                    } label: {
                        Text(Calendar.current.veryShortWeekdaySymbols[day - 1])
                            .font(.callout.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .background(on ? Color.accentColor : Color.primary.opacity(0.07), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                    .accessibilityAddTraits(on ? .isSelected : .noTraits)
                }
            }
            .padding(.vertical, 4)
            Toggle("Start time", isOn: $hasTime.animation())
            if hasTime {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
            }
            Toggle("Next session on a set date", isOn: $hasNextSession.animation())
            if hasNextSession {
                DatePicker("Next session", selection: $nextSession, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Wann · When it meets")).themedSectionHeader()
        } footer: {
            Text(Self.scheduleFooter)
                .font(.caption2)
        }
        .themedListRow()
    }

    private var datesSection: some View {
        Section {
            Toggle("Has dates", isOn: Binding(
                get: { hasDates },
                set: { newValue in
                    datesTouched = true
                    withAnimation { hasDates = newValue }
                }
            ))
            if hasDates {
                DatePicker("Starts", selection: startBinding, displayedComponents: .date)
                Stepper(value: weeksBinding, in: 1...60) {
                    LabeledContent("Length", value: weeks == 1 ? "1 week" : "\(weeks) weeks")
                }
                HStack(spacing: 8) {
                    ForEach(Self.termPresets, id: \.weeks) { preset in
                        Button {
                            weeksBinding.wrappedValue = preset.weeks
                        } label: {
                            Text("\(preset.label) · \(preset.weeks)")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(.bordered)
                        .tint(weeks == preset.weeks ? .accentColor : .secondary)
                    }
                }
                DatePicker("Ends", selection: endBinding, in: startDate..., displayedComponents: .date)
            }
        } header: {
            Text("Dates").themedSectionHeader()
        } footer: {
            Text(hasDates
                 ? "Entries are labelled by week of the course (\"Woche 5\"). Set the length or the end date; the other follows."
                 : "A semester or quarter has dates; a tutor usually doesn't. With dates, entries are labelled by week.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // The start, the length and the end stay in step through these setters rather than
    // `onChange`, so only the learner's own edits move the others: loading a course whose end
    // falls mid-week must not "tidy" it to the end of that week.

    /// Moving the start keeps the length; the end moves with it.
    private var startBinding: Binding<Date> {
        Binding(get: { startDate }, set: { newStart in
            startDate = newStart
            endDate = ClassCourseDates.endDate(start: newStart, weeks: weeks, calendar: .current)
        })
    }

    private var weeksBinding: Binding<Int> {
        Binding(get: { weeks }, set: { newWeeks in
            weeks = newWeeks
            endDate = ClassCourseDates.endDate(start: startDate, weeks: newWeeks, calendar: .current)
        })
    }

    private var endBinding: Binding<Date> {
        Binding(get: { endDate }, set: { newEnd in
            endDate = newEnd
            weeks = ClassCourseDates.weeks(start: startDate, end: newEnd, calendar: .current)
        })
    }

    /// Typical term lengths, one tap each. A quarter is about ten teaching weeks, a semester
    /// about fourteen; the stepper covers everything else.
    private static let termPresets: [(label: String, weeks: Int)] = [
        ("Quarter", 10),
        ("Semester", 14),
    ]

    private var skipSection: some View {
        Section {
            Button {
                dismiss()
                onSkip?()
            } label: {
                Label("Skip for now", decorativeSystemImage: "arrow.forward.circle")
            }
        } footer: {
            Text("A plain \"Deutschkurs\" is set up for you; name it and pick its kind later from its page.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private var statusSection: some View {
        Section {
            Toggle("Finished", isOn: $isArchived)
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete course", decorativeSystemImage: "trash")
            }
        } header: {
            Text("Status").themedSectionHeader()
        } footer: {
            Text("A finished course leaves the front page but keeps its notes and deck.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // MARK: - Load / save

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let course {
            name = course.courseName
            kind = course.kind
            teacher = course.teacher ?? ""
            teacherEmail = course.teacherEmail ?? ""
            courseURL = course.courseURL ?? ""
            goal = course.goal ?? ""
            levelRaw = course.levelRaw ?? ""
            hasDates = course.startDate != nil
            datesTouched = true
            startDate = course.startDate ?? Date()
            if let end = course.endDate {
                endDate = end
                weeks = ClassCourseDates.weeks(start: startDate, end: end, calendar: .current)
            } else {
                endDate = ClassCourseDates.endDate(start: startDate, weeks: weeks, calendar: .current)
            }
            isArchived = course.isArchived
            weekdays = course.meetingWeekdays
            hasTime = course.meetingMinutes >= 0
            if course.meetingMinutes >= 0 {
                time = Calendar.current.date(bySettingHour: course.meetingMinutes / 60, minute: course.meetingMinutes % 60,
                                             second: 0, of: .now) ?? time
            }
            hasNextSession = course.nextSessionAt.map { $0 >= Calendar.current.startOfDay(for: .now) } ?? false
            if let next = course.nextSessionAt { nextSession = next }
        } else {
            levelRaw = defaultLevel.rawValue
            kind = initialKind
            hasDates = initialKind == .course
            endDate = ClassCourseDates.endDate(start: startDate, weeks: weeks, calendar: .current)
            focused = .name
        }
    }

    private func save() {
        focused = nil
        let edit = ClassCourseEdit(
            name: name, kind: kind, teacher: teacher, teacherEmail: teacherEmail, courseURL: courseURL, goal: goal,
            levelRaw: levelRaw, hasDates: hasDates, startDate: startDate, endDate: endDate, isArchived: isArchived,
            weekdays: weekdays, hasTime: hasTime, time: time, hasNextSession: hasNextSession, nextSession: nextSession
        )
        let target = persist(edit)
        dismiss()
        onSaved(target)
    }

    private func deleteCourse() {
        guard let course else { return }
        delete(course)
        dismiss()
        onDeleted()
    }
}

// MARK: - Preview

#if !os(Android)
#Preview("Course editor · 4 themes") {
    ForEach(AppTheme.allCases) { theme in
        ClassCourseEditorView(course: nil, defaultLevel: .a2)
            .environment(\.appTheme, theme)
    }
}
#endif
