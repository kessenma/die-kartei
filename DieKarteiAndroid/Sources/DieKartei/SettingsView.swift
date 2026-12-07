@testable import DieKarteiCore
import SwiftUI

/// The Settings tab, as iOS's `SettingsView`: a header, then the groups and rows of the shared
/// `SettingsPane` list (Account · App · Learning · Model · About · Developer), each row with iOS's
/// icon and grey summary (the shared `SettingsPaneLabel`). Rows show only for panes Android has a
/// screen for (`SettingsPane+Android.swift`); the footer names the rest, and the rooms not here yet.
struct SettingsView: View {
    /// "", "light" or "dark"; ContentView applies it.
    @AppStorage("appearance") var appearance = ""
    /// iOS's level anchor (`german.level`), which Your Level sets.
    @AppStorage(ChatPrefs.levelKey) var levelRaw = CEFRLevel.a2.rawValue
    /// Settings ▸ Developer ▸ Scorer: show the numbers (iOS's key).
    @AppStorage(TutorScorerPrefs.showScoresKey) var showScorerNumbers = false
    @State var tutors = TutorStore.shared
    /// Set by Home's tutor card: pushes Model & Downloads, as iOS's Settings route `.model` does.
    @Binding var showTutorModel: Bool

    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }

    var body: some View {
        List {
            SettingsHeader(icon: "gearshape", title: "Settings")

            // One call per group rather than a ForEach over `SettingsPane.Group`: SkipUI's List
            // draws Sections made by a ForEach as single rows.
            paneSection(.account)
            paneSection(.app)
            paneSection(.learning)
            paneSection(.model)
            paneSection(.about)

            #if DEBUG
            // Android's checks, where iOS's DEBUG builds list Screenshot Data.
            Section(SettingsPane.Group.developer.rawValue) {
                NavigationLink { BackgroundCheckView() } label: {
                    Label("Background check", decorativeSystemImage: "hammer")
                }
                NavigationLink { SharedViewsCheckView() } label: {
                    Label("Shared views", decorativeSystemImage: "hammer")
                }
                // iOS's `-onboarding.resetWizard 1`: the wizard runs as on a fresh install.
                Button {
                    OnboardingGate.resetForDebug()
                } label: {
                    Label("Show onboarding again", decorativeSystemImage: "hammer")
                }
            }
            .themedListRow()
            // The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1), as iOS's Developer section.
            Section {
                Toggle(isOn: $showScorerNumbers) {
                    Label("Scorer: show the numbers", decorativeSystemImage: "number")
                }
                NavigationLink { ScorerProbeScreen() } label: {
                    Label("Scorer probe · 331 gaps", decorativeSystemImage: "gauge.with.dots.needle.33percent")
                }
                // iOS's `-scorer.debugOpen` deck (Android has no launch arguments). Emulator only:
                // it adds a deck to the Library.
                Button {
                    DeckLibrary.shared.seedScorerDebugDeck()
                } label: {
                    Label("Seed „[debug] Bewerbung“ deck", decorativeSystemImage: "hammer")
                }
            } header: {
                Text("Tutor als Prüfer · Scorer")
            } footer: {
                Text("The numbers behind „Passt auch“ and the vetted gap choices, under the verdict and the gap. The probe runs the bundled keyed gaps through the tutor and times it on this phone.")
            }
            .themedListRow()
            // Verstanden? (docs/ON_DEVICE_AI.md ▸ 3): iOS's probe screen (linked), and the same
            // sentences from WAV files, for testing the phone's recognizer without a person.
            Section {
                NavigationLink { ReadAloudProbeView() } label: {
                    Label("Vorlese-Probe · Read-aloud probe", decorativeSystemImage: "mic")
                }
                NavigationLink { ReadAloudWavProbeScreen() } label: {
                    Label("Vorlese-Probe aus Dateien · WAV probe", decorativeSystemImage: "waveform")
                }
            } header: {
                Text("Hören · Verstanden?")
            } footer: {
                Text("Read 40 sentences aloud, 10 with a planted mistake. Shows how often the speech recognizer misses a word read right, and how often it repairs a mistake into the right form. The WAV probe reads the same sentences from files in files/readaloud-wav/.")
            }
            .themedListRow()
            // Lautpaare (docs/ON_DEVICE_AI.md ▸ 4): the voice check's renders, and the drill's
            // set states (iOS's `-hoeren.debugOpen lautpaare…`); neither saves study data.
            Section {
                NavigationLink { LautpaareVoiceCheckScreen() } label: {
                    Label("Lautpaare-Stimmencheck · Voice check", decorativeSystemImage: "waveform")
                }
                NavigationLink { LautpaareDebugStagesScreen() } label: {
                    Label("Lautpaare screens", decorativeSystemImage: "ear")
                }
            } header: {
                Text("Hören · Lautpaare")
            } footer: {
                Text("The voice check renders every pair word in each German voice to files/lautpaare-voicecheck/ for the listener on a computer. The screens show the drill answered, midway and finished without saving a round.")
            }
            .themedListRow()
            #endif

            Section {
            } footer: {
                Text(Self.notOnAndroidText)
            }
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showTutorModel) { TutorModelView() }
    }

    /// A group's rows, as iOS's: nothing when Android has none of its panes.
    @ViewBuilder
    func paneSection(_ group: SettingsPane.Group) -> some View {
        let panes = SettingsPane.panes(in: group)
        if !panes.isEmpty {
            Section(group.rawValue) {
                ForEach(panes) { pane in
                    NavigationLink {
                        pane.destination()
                    } label: {
                        SettingsPaneLabel(
                            pane: pane,
                            summary: pane.summary(appearance: appearance, level: level),
                            showsBadge: pane == .model && tutors.isTransferring,
                            badgeProgress: tutors.transferProgress
                        )
                    }
                }
                if group == .about {
                    // In place of iOS's "Rate on the App Store": the Android app isn't in a store
                    // yet, so there's nothing to rate.
                    HStack {
                        Label("Version", decorativeSystemImage: "info.circle")
                        Spacer()
                        Text(DeviceInfo.version).foregroundStyle(.secondary)
                    }
                }
            }
            .themedListRow()
        }
    }

    /// "Not on Android yet: Reading, Batch, Job prep, … Settings for iCloud Sync, Reminders, … come
    /// with them." From the shared lists, so it shrinks as rooms and panes arrive.
    static var notOnAndroidText: String {
        let rooms = HomeView.roomsNotOnAndroid.joined(separator: ", ")
        let panes = SettingsPane.notOnAndroid.map(\.title).joined(separator: ", ")
        return "Not on Android yet: \(rooms). Also still to come: \(panes)."
    }
}

extension TutorStore {
    /// A model downloading, waiting for the connection, or loading into memory: what the badges on
    /// the Settings tab and the Model row show (iOS: `mlxService.isLoading`).
    var isTransferring: Bool {
        if state == .loading { return true }
        return downloads.values.contains { download in
            if case .failed = download { return false }
            return true
        }
    }

    /// The running download's share done, or nil while connecting, waiting or loading into memory
    /// (the badge spins then).
    var transferProgress: Double? {
        for (model, download) in downloads {
            if case .running(let bytes) = download, let total = model.gguf?.bytes, total > 0 {
                return Double(bytes) / Double(total)
            }
        }
        return nil
    }
}

// MARK: - Appearance

/// Settings ▸ Appearance. iOS picks a theme here; Android has System, Light and Dark for now.
struct AppearanceSettingsView: View {
    @AppStorage("appearance") var appearance = ""

    /// The stored values: follow the system, or always light or dark.
    static let options = ["", "light", "dark"]

    static func label(_ raw: String) -> String {
        switch raw {
        case "light": "Light"
        case "dark": "Dark"
        default: "System"
        }
    }

    var body: some View {
        Form {
            SettingsHeader(icon: "paintpalette", title: "Appearance")
            Section {
                ForEach(Self.options, id: \.self) { option in
                    Button {
                        appearance = option
                    } label: {
                        HStack {
                            Text(Self.label(option))
                                .foregroundStyle(Color.primary)
                            Spacer()
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                                .foregroundStyle(.tint)
                                .opacity(appearance == option ? 1 : 0)
                        }
                    }
                    .accessibilityAddTraits(appearance == option ? .isButton.union(.isSelected) : .isButton)
                }
            } footer: {
                Text("The other themes (\(Self.themeNames)) aren't on Android yet.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    /// iOS's themes besides the System one: "Soft, Notebook, Bauhaus".
    static var themeNames: String {
        AppTheme.allCases.filter { $0 != .klar }.map(\.label).joined(separator: ", ")
    }
}

// MARK: - Your Level

// Settings ▸ Your Level is iOS's `LevelSettingsView` (shared), on `LearnerSettings`: the five
// levels, and "Not sure" with the placement check.

// MARK: - Feedback

/// Settings ▸ Send Feedback: iOS's `FeedbackSection` (shared) under the header, as iOS's
/// `FeedbackScreen`.
struct FeedbackScreen: View {
    let loadedModelName: String?
    var body: some View {
        Form {
            SettingsHeader(icon: "envelope", title: "Feedback")
            FeedbackSection(loadedModelName: loadedModelName)
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Voice

// Settings ▸ Voice: VoiceSettingsView.swift.

// MARK: - Flashcards

/// Settings ▸ Flashcards: iOS's card settings and Wortschatz settings (same keys,
/// `AnkiSessionRules`, `CardStudyPrefs`, `WortschatzPrefs`), and starting a deck over.
struct FlashcardsSettingsView: View {
    @AppStorage(WortschatzPrefs.newPerDayKey) var newPerDay = WortschatzPrefs.newPerDayDefault
    @AppStorage(WortschatzPrefs.sessionCapKey) var sessionCap = WortschatzPrefs.sessionCapDefault
    @AppStorage(AnkiSessionRules.flashcardStyleKey) var styleRaw = FlashcardStyle.default.rawValue
    @AppStorage(AnkiSessionRules.autoAdvanceKey) var autoAdvance = false
    @AppStorage(CardStudyPrefs.germanFirstKey) var germanFirst = true
    @AppStorage(CardStudyPrefs.articleQuizKey) var articleQuiz = true
    @AppStorage(CardStudyPrefs.repeatMissedKey) var repeatMissed = true
    @AppStorage(CardStudyPrefs.writeFaceKey) var writeFace = false
    @AppStorage(TutorScorerPrefs.key) var scorerOn = TutorScorerPrefs.defaultOn
    @State var tutors = TutorStore.shared
    // The games (iOS's Settings ▸ Cards ▸ Card Matching and Der · Die · Das; `GamePrefs`).
    @AppStorage(GamePrefs.matchingPairCountKey) var matchingPairCount = 8
    @AppStorage(GamePrefs.matchingTrickyFirstKey) var matchingTrickyFirst = true
    @AppStorage(GamePrefs.matchingFeedsCoachKey) var matchingFeedsCoach = true
    @AppStorage(GamePrefs.articleFeedsCoachKey) var articleFeedsCoach = true
    @State var store = StudyStore.shared
    /// Kept apart from the alert's flag: Compose clears the flag before the button's action
    /// runs, so the level has to outlive it.
    @State var levelToReset: GoetheLevel = .a1
    @State var confirmReset = false

    var body: some View {
        List {
            SettingsHeader(icon: "rectangle.stack", title: "Flashcards")
            // iOS's Settings ▸ Cards, the parts Android has.
            Section {
                Picker("Style", selection: $styleRaw) {
                    ForEach(FlashcardStyle.allCases, id: \.rawValue) { style in
                        Text(style.rawValue).tag(style.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                Text((FlashcardStyle(rawValue: styleRaw) ?? .default).description)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Auto-advance", isOn: $autoAdvance)
                Text("Moves to the next card automatically after selecting a rating — no need to tap Next.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Front side", selection: $germanFirst) {
                    Text("German").tag(true)
                    Text("English").tag(false)
                }
                .pickerStyle(.segmented)
                Text("Which side a card shows first. You can still switch it inside any deck.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Ask der / die / das first", isOn: $articleQuiz)
                Text("Nouns hide their article on the German side until you flip, so every noun is a small gender check.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Repeat missed cards", isOn: $repeatMissed)
                Text("A card you mark Didn't know comes back a few cards later in the same session.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Schreiben · Write the answer", isOn: $writeFace)
                Text("Each card asks you to write the German before it turns: from the English, or into its example sentence. The app checks what you type; you still choose the rating.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // The tutor as a scorer: the same key as the deck start screen's switch (iOS's
                // Settings ▸ Cards, docs/ON_DEVICE_AI.md ▸ 1).
                Toggle("Passt auch prüfen · Tutor checks", isOn: $scorerOn)
                Text(TutorScorerPrefs.loadOrder.contains(where: { tutors.isOnDevice($0) })
                     ? "Decks with Schreiben or phrase gaps load a German tutor when they start. It checks whether a word you write also fits the sentence, and that only one choice fits a gap."
                     : "Needs a German tutor (Settings ▸ Model & Downloads). Decks with Schreiben or phrase gaps then load it when they start, to check other answers.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Picker("New words per day", selection: $newPerDay) {
                    ForEach(WortschatzPrefs.newPerDayOptions, id: \.self) { n in
                        Text("\(n)").tag(n)
                    }
                }
                Picker("Cards per session", selection: $sessionCap) {
                    ForEach(WortschatzPrefs.sessionCapOptions, id: \.self) { n in
                        Text("\(n)").tag(n)
                    }
                }
            } footer: {
                Text("Due cards come first, then new words, up to the day's new words.")
            }
            Section {
                Picker("Pairs per round", selection: $matchingPairCount) {
                    ForEach(GamePrefs.matchingPairCountOptions, id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }

                Toggle("Bring back tricky pairs", isOn: $matchingTrickyFirst)
                Text("Rounds mix in words you've missed before until you match them first-try a few rounds in a row.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Share tricky words with the coach", isOn: $matchingFeedsCoach)
                Text("Words you keep missing join the coach's memory, so conversations work them in and they show up in Coach's Notes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Card Matching")
            }
            Section {
                Toggle("Share missed nouns with the coach", isOn: $articleFeedsCoach)
                Text("Nouns whose article keeps tripping you up join the coach's memory too, and every round nudges the profile's Artikel skill.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Der · Die · Das")
            }
            Section("Progress") {
                ForEach(GoetheLevel.allCases) { level in
                    let stats = store.stats(for: level)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Goethe \(level.rawValue)")
                            Text("\(stats.seen) von \(stats.total) gelernt")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Reset") {
                            levelToReset = level
                            confirmReset = true
                        }
                            .disabled(stats.seen == 0)
                    }
                }
            }
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
        .alert("Start Goethe \(levelToReset.rawValue) over?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { store.reset(level: levelToReset) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every word in it goes back to new. This can't be undone.")
        }
    }
}

// MARK: - Sources

/// Settings ▸ Sources & Credits: the iOS screen's sections for the data Android ships.
struct SourcesView: View {
    var body: some View {
        List {
            SettingsHeader(icon: "doc.text.magnifyingglass", title: "Sources & Credits")
            Section("Goethe-Institut Word Lists") {
                HStack(spacing: 12) {
                    Image("logo-goethe", bundle: .module)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    Text("The A1, A2 and B1 decks are built from the official word lists the Goethe-Institut publishes for its exams.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Link("A1 · Start Deutsch 1", destination: URL(string: "https://www.goethe.de/pro/relaunch/prf/de/A1_SD1_Wortliste_02.pdf")!)
                Link("A2 · Goethe-Zertifikat A2", destination: URL(string: "https://www.goethe.de/pro/relaunch/prf/de/Goethe-Zertifikat_A2_Wortliste.pdf")!)
                Link("B1 · Goethe-Zertifikat B1", destination: URL(string: "https://www.goethe.de/pro/relaunch/prf/de/Goethe-Zertifikat_B1_Wortliste.pdf")!)
            }
            Section("Wortkiste") {
                Text("The plural and Perfekt forms on Goethe cards follow Wortkiste, an open-source word box for the same exams by matchaDataHub (MIT license).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Link("Wortkiste on GitHub", destination: URL(string: "https://github.com/matchaDataHub/wortkiste")!)
            }
            Section("Tatoeba") {
                Text("The Perfekt example sentences are real sentences by native speakers from the Tatoeba corpus (CC BY 2.0 FR).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Link("Tatoeba", destination: URL(string: "https://tatoeba.org")!)
            }
            Section("Icons") {
                Text("The icons on Android come from Material Symbols (Apache 2.0), Phosphor (MIT), Lucide (ISC) and Tabler (MIT).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                NavigationLink { IconLicensesView() } label: {
                    Text("Icon licences")
                }
            }
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Settings ▸ Sources & Credits ▸ Icon licences: the notices the icon sets' licences ask for
/// (Resources/ICON_LICENSES.txt, written by scripts/android_symbols.py's sources).
struct IconLicensesView: View {
    @State var text = ""

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Icon licences")
        .onAppear {
            if text.isEmpty, let url = Bundle.module.url(forResource: "ICON_LICENSES", withExtension: "txt") {
                text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            }
        }
    }
}
