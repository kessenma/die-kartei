@testable import DieKarteiCore
import GermanVoice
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

/// Settings ▸ Your Level, as iOS's `LevelSettingsView`: the five CEFR levels (the shared
/// `LevelChoiceList`). It sets iOS's `german.level`, and the level the Goethe screens and Hören
/// open at, which stop at B1 and C1 respectively. iOS's "Not sure" section waits for the
/// placement check (task 4.2).
struct LevelSettingsView: View {
    @AppStorage(ChatPrefs.levelKey) var levelRaw = CEFRLevel.a2.rawValue
    /// iOS's flag for a level the learner chose rather than measured.
    @AppStorage("german.level.declared") var declared = false
    /// The Goethe screens' level (A1–B1) and Hören's.
    @AppStorage("level") var goetheRaw = GoetheLevel.a1.rawValue
    @AppStorage("hoerenLevel") var hoerenRaw = CEFRLevel.a1.rawValue

    var body: some View {
        Form {
            SettingsHeader(icon: "figure.stairs", title: "Your Level")

            Section {
                LevelChoiceList(selection: Binding(
                    get: { CEFRLevel(rawValue: levelRaw) ?? .a2 },
                    set: { choose($0) }
                ))
            } header: {
                Text("Wie gut sprichst du? · Your German").themedSectionHeader()
            } footer: {
                Text("Conversations start at this level, and Flashcards, Wortschatz, Grammar, Spiele and Hören open at it (the Goethe lists stop at B1). A level picked inside one of them leaves this alone. The placement check isn't on Android yet.")
                    .font(.caption2)
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    func choose(_ level: CEFRLevel) {
        levelRaw = level.rawValue
        declared = true
        goetheRaw = (GoetheLevel(rawValue: level.rawValue) ?? .b1).rawValue
        hoerenRaw = level.rawValue
    }
}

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

/// Settings ▸ Voice. The voice is Android's German text-to-speech, which is chosen and
/// downloaded in Android's own settings, so this screen plays a sample and links there.
struct VoiceSettingsView: View {
    @State var couldNotOpen = false

    static let sample = "Guten Tag! Ich lerne Deutsch mit der Kartei."

    var body: some View {
        List {
            SettingsHeader(icon: "waveform", title: "Voice")
            Section {
                Button("Probehören") { GermanVoice.shared.speak(Self.sample, slow: false) }
                Button("Langsam") { GermanVoice.shared.speak(Self.sample, slow: true) }
            } footer: {
                Text("Die Kartei speaks with Android's German voice.")
            }
            Section {
                Button("Android voice settings") {
                    couldNotOpen = !GermanVoice.shared.openSystemVoiceSettings()
                }
            } footer: {
                Text(couldNotOpen
                     ? "This device has no text-to-speech settings screen."
                     : "Pick or download German voices there.")
            }
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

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
