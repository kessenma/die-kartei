//
//  DiktatSetupView.swift
//  german-ai-flashcards
//
//  Diktat's setup: the level, where the sentences come from (the bundled lists or a course), single
//  pass or study mode, how many. Sentences are bundled or the learner's own class material, never
//  generated: a dictation has to be right word for word.
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). The
//  courses come from each app's `DiktatSetupView+Platform.swift` (iOS: SwiftData; Android has no
//  courses yet, so that section stays hidden).
//

#if !os(Android)
import SwiftData
#endif
import SwiftUI

struct DiktatSetupView: View {
    let modelManager: any GermanLevelAnchor

    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif

    @State var level: CEFRLevel = .a1
    @State var sources: Set<DiktatSourceKind> = [.vocab, .perfekt, .kasus]
    @State var course: DiktatCourseChoice?
    /// The learner's active courses, each with its sentence count at `level`.
    @State var courses: [DiktatCourseChoice] = []
    @State var playback: HoerenPlayback = .study
    @State var count = 5
    @State var seeded = false
    @State var running: DiktatConfig?

    private static let levels: [CEFRLevel] = [.a1, .a2, .b1]

    var body: some View {
        List {
            Section {
                Picker("Level", selection: $level) {
                    ForEach(Self.levels) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Niveau · Level").themedSectionHeader()
            } footer: {
                Text("\(DiktatSentenceBank.pool(for: level, sources: sources).count) sentences at this level from the sources below.")
            }
            .themedListRow()

            Section {
                sourceToggle(.vocab, "Goethe-Beispielsätze", "Example sentences from the A1 and A2 word lists")
                sourceToggle(.perfekt, "Perfekt-Sätze", "Real sentences in the past, from Tatoeba")
                sourceToggle(.kasus, "Kasus-Geschichten", "Sentences from the case stories; their endings carry the case")
            } header: {
                Text("Sätze · Sentences").themedSectionHeader()
            }
            .themedListRow()

            if !courses.isEmpty {
                Section {
                    ForEach(courses) { c in
                        let n = c.sentenceCount
                        Button {
                            course = course?.id == c.id ? nil : c
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.name).foregroundStyle(n >= DiktatCourseChoice.minimum ? .primary : .secondary)
                                    Text(n >= DiktatCourseChoice.minimum ? "\(n) sentences from recent handouts and the course deck"
                                                                         : "\(n) sentences so far. Add a handout to the course for more.")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if course?.id == c.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(HoerenTile.tint)
                                        .accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                            .accessibilityAddTraits(course?.id == c.id ? .isSelected : .noTraits)
                        }
                        .buttonStyle(.plain)
                        .disabled(n < DiktatCourseChoice.minimum)
                    }
                } header: {
                    Text("Deutschkurs").themedSectionHeader()
                } footer: {
                    Text("Pick a course to dictate this week's class material instead of the lists above.")
                }
                .themedListRow()
            }

            Section {
                Picker("Playback", selection: $playback) {
                    ForEach(HoerenPlayback.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Stepper("\(count) sentences", value: $count, in: 3...15)
            } header: {
                Text("Runde · Round").themedSectionHeader()
            } footer: {
                Text(playback.detail + " Write everything you understand; fill the gaps from what the grammar needs.")
            }
            .themedListRow()

            Section {
                Button(action: start) {
                    Label("Los geht's · Start", decorativeSystemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
                .tint(HoerenTile.tint)
                .disabled(course == nil && sources.isEmpty)
                .listRowBackground(Color.clear)
            }
        }
        .themedListScreen()
        .navigationTitle(HoerenRoundKind.diktat.germanLabel)
        .onAppear {
            if !seeded {
                seeded = true
                let declared = modelManager.germanLevel
                level = Self.levels.contains(declared) ? declared : (declared.hoerenRank > 2 ? .b1 : .a1)
            }
            countCourses()
        }
        .onChange(of: level) { _, _ in countCourses() }
        .fullScreenCover(item: $running) { config in
            NavigationStack {
                // Keyed per round: Skip keeps a cover's @State between presentations.
                DiktatView(config: config).id(config.id)
            }
        }
    }

    private func sourceToggle(_ kind: DiktatSourceKind, _ title: String, _ subtitle: String) -> some View {
        Toggle(isOn: Binding(
            get: { sources.contains(kind) },
            set: { on in if on { sources.insert(kind) } else { sources.remove(kind) } }
        )) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
        .tint(HoerenTile.tint)
        .disabled(course != nil)
    }

    private func countCourses() {
        courses = courseChoices(at: level)
    }

    private func start() {
        var rng = SystemRandomNumberGenerator()
        if let course {
            let pool = courseSentences(course.id, at: level)
            running = DiktatConfig(level: level, playback: playback,
                                   sentences: Array(pool.shuffled(using: &rng).prefix(count)),
                                   sourceRaw: "course:" + course.id.uuidString)
        } else {
            running = DiktatConfig(level: level, playback: playback,
                                   sentences: DiktatSentenceBank.round(level: level, sources: sources, count: count, rng: &rng),
                                   sourceRaw: sources.map(\.rawValue).sorted().joined(separator: ","))
        }
    }
}
