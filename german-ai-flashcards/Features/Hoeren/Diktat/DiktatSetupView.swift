//
//  DiktatSetupView.swift
//  german-ai-flashcards
//
//  Diktat's setup: the level, where the sentences come from (the bundled lists or a course), single
//  pass or study mode, how many. Sentences are bundled or the learner's own class material, never
//  generated: a dictation has to be right word for word.
//
//  Wörter aus einem Deck: instead of sentences, a deck's cards one at a time, the German (with the
//  article for a noun) read and written (`DiktatWordSource`; due and weak cards first). Picking
//  reads the cards' schedule and never writes it.
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). The
//  courses come from each app's `DiktatSetupView+Platform.swift` (iOS: SwiftData; Android has no
//  courses yet, so that section stays hidden). The decks too (`deckChoices`, `deckWords`).
//
//  On an iPad a deck's words can be written as a table ("Als Tabelle", on by default): every word a
//  row, the next one played when the pen rests (iOS `DiktatTableView`, docs/HOEREN.md ▸ Diktat als
//  Tabelle). Phones, the Mac and Android keep one word at a time.
//
//  Under the round: Diktat's options (`DiktatOptionsSections`: writing on an iPad, voices, music,
//  strict spelling), the same ones the exercise's slider button opens.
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
    /// The learner's decks that can fill a word round; the chosen one's id, "" for none.
    @State var decks: [DiktatDeckChoice] = []
    @State var deckID = ""
    @State var playback: HoerenPlayback = .study
    @State var count = 5
    @State var seeded = false
    @State var running: DiktatConfig?
    /// The device's German voices, for the voice options.
    @State var voices: [DiktatVoiceOption] = []
    /// Diktat ▸ Wörter as a table on an iPad (`DiktatTableView`).
    @AppStorage(DiktatPrefs.tableKey) var asTable = true

    private static let levels: [CEFRLevel] = [.a1, .a2, .b1]

    private var deck: DiktatDeckChoice? { decks.first { $0.id.uuidString == deckID } }
    private var countRange: ClosedRange<Int> { deck == nil ? 3...15 : 3...30 }
    /// The round is written as a table: a deck's words on an iPad, with the switch on.
    private var usesTable: Bool { deck != nil && asTable && DiktatDevice.pencilAvailable }

    var body: some View {
        List {
            // A deck's words have no level and no sentence sources: both step aside for it.
            if deck == nil {
                Section {
                    Picker("Level", selection: $level) {
                        ForEach(Self.levels) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text(verbatim: BilingualLabel.text("Niveau · Level")).themedSectionHeader()
                } footer: {
                    Text("\(DiktatSentenceBank.pool(for: level, sources: sources).count) sentences at this level from the sources below.")
                }
                .themedListRow()

                Section {
                    sourceToggle(.vocab, "Goethe-Beispielsätze", "Example sentences from the A1 and A2 word lists")
                    sourceToggle(.perfekt, "Perfekt-Sätze", "Real sentences in the past, from Tatoeba")
                    sourceToggle(.kasus, "Kasus-Geschichten", "Sentences from the case stories; their endings carry the case")
                } header: {
                    Text(verbatim: BilingualLabel.text("Sätze · Sentences")).themedSectionHeader()
                }
                .themedListRow()
            }

            if !decks.isEmpty {
                Section {
                    Picker(selection: deckBinding) {
                        Text(verbatim: BilingualLabel.text("Keins · None")).tag("")
                        ForEach(decks) { d in
                            Text("\(d.name) · \(d.wordCount)").tag(d.id.uuidString)
                        }
                    } label: {
                        Text("Deck")
                    }
                    .pickerStyle(.menu)
                    .tint(HoerenTile.tint)
                    if deck != nil && DiktatDevice.pencilAvailable {
                        Toggle(isOn: $asTable) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: BilingualLabel.text("Als Tabelle · As a table"))
                                Text(asTable ? "Every word a row: hear it, write it, the next one follows. You check them all at the end."
                                             : "One word at a time, checked as you go.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .tint(HoerenTile.tint)
                    }
                } header: {
                    Text(verbatim: BilingualLabel.text("Wörter aus einem Deck · Words")).themedSectionHeader()
                } footer: {
                    Text(deckFooter)
                }
                .themedListRow()
            }

            if !courses.isEmpty {
                Section {
                    ForEach(courses) { c in
                        let n = c.sentenceCount
                        Button {
                            course = course?.id == c.id ? nil : c
                            if course != nil { deckID = "" }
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
                Stepper(deck == nil ? "\(count) sentences" : "\(count) words", value: $count, in: countRange)
            } header: {
                Text(verbatim: BilingualLabel.text("Runde · Round")).themedSectionHeader()
            } footer: {
                Text(playback.detail + (deck == nil ? " Write everything you understand; fill the gaps from what the grammar needs." : ""))
            }
            .themedListRow()

            Section {
                Button(action: start) {
                    Label(BilingualLabel.text("Los geht's · Start"), decorativeSystemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
                .tint(HoerenTile.tint)
                .disabled(course == nil && deck == nil && sources.isEmpty)
                .listRowBackground(Color.clear)
            }

            // The options, also in the exercise (its slider button).
            if DiktatDevice.pencilAvailable { DiktatWritingSection(tableRound: usesTable) }
            if !voices.isEmpty { DiktatVoiceSection(voices: voices) }
            if DiktatDevice.musicAvailable { DiktatMusicSection() }
            DiktatSpellingSection()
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
            voices = DiktatDevice.voices()
            decks = deckChoices().filter { $0.wordCount >= DiktatDeckChoice.minimum }
            if deck == nil { deckID = "" }
        }
        .task {
            // Android's speech engine lists its voices once it is up (iOS has them at once).
            var tries = 0
            while voices.isEmpty && tries < 8 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                voices = DiktatDevice.voices()
                tries += 1
            }
        }
        .onChange(of: level) { _, _ in countCourses() }
        .onChange(of: deckID) { _, _ in count = min(max(count, countRange.lowerBound), countRange.upperBound) }
        .fullScreenCover(item: $running) { config in
            NavigationStack {
                // Keyed per round: Skip keeps a cover's @State between presentations. A table round
                // is iOS's `DiktatTableView` (Android's `roundView` is always `DiktatView`).
                roundView(config).id(config.id)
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
        .disabled(course != nil || deck != nil)
    }

    /// Choosing a deck sets the course aside, and the other way round.
    private var deckBinding: Binding<String> {
        Binding(get: { deckID }, set: { id in
            deckID = id
            if !id.isEmpty { course = nil }
        })
    }

    private var deckFooter: String {
        guard let deck else {
            return "Or dictate single words: a deck's cards, nouns with their article. Your flashcard schedule doesn't change."
        }
        let weak = deck.dueOrWeakCount
        return (weak > 0 ? "\(weak) of \(deck.wordCount) words are due or were missed; those come first. "
                         : "\(deck.wordCount) words; new ones come first. ")
            + "Write each word as you hear it, with der, die or das for a noun."
    }

    private func countCourses() {
        courses = courseChoices(at: level)
    }

    private func start() {
        var rng = SystemRandomNumberGenerator()
        if let deck {
            running = DiktatConfig(level: level, playback: playback,
                                   sentences: DiktatWordSource.pick(deckWords(deck.id), count: count, level: level, rng: &rng),
                                   sourceRaw: DiktatWordSource.sourceRaw(deck: deck.id), table: usesTable)
        } else if let course {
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
