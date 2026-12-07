@testable import DieKarteiCore
import Foundation
import GermanVoice
import Observation
import SwiftUI

// Settings ▸ Voice on Android: iOS's screen (german-ai-flashcards/Features/Settings/
// VoiceSettingsView.swift) for the phone's speech engine. iOS can only list the voices the
// learner downloaded in iOS Settings and explains how (VoiceGuideSheet); Android's engine lists
// every German voice, plays samples and downloads one from here, so the list takes the guide's
// place. The names, details and choice come from the core (SystemVoices+Android.swift). Dialogue
// Voices (iOS's `DialogueVoicePickerSection`): a voice per role for the speakers of Dialogue and
// E-Mail stories, under iOS's keys.

/// The app's voice, under iOS's key (`selectedVoiceIdentifier`), handed to `GermanVoice`, which
/// every speaker button, the tutor and the Hören player speak through.
@MainActor
enum VoiceChoice {
    static var selectedID: String? {
        let id = UserDefaults.standard.string(forKey: VoicePrefs.selectedKey)
        return id?.isEmpty == true ? nil : id
    }

    static func select(_ id: String?) {
        if let id {
            UserDefaults.standard.set(id, forKey: VoicePrefs.selectedKey)
        } else {
            UserDefaults.standard.removeObject(forKey: VoicePrefs.selectedKey)
        }
        GermanVoice.shared.preferredVoiceName = id
    }

    /// iOS's role voices (`MLXModelManager.voiceMaleIdentifier` …), by the same keys.
    static func roleKey(_ role: StorySpeaker.Role) -> String {
        switch role {
        case .male:   "voiceMaleIdentifier"
        case .female: "voiceFemaleIdentifier"
        case .boy:    "voiceBoyIdentifier"
        case .girl:   "voiceGirlIdentifier"
        }
    }

    static func roleVoice(_ role: StorySpeaker.Role) -> String? {
        let id = UserDefaults.standard.string(forKey: roleKey(role))
        return id?.isEmpty == true ? nil : id
    }

    static func setRoleVoice(_ id: String?, for role: StorySpeaker.Role) {
        if let id {
            UserDefaults.standard.set(id, forKey: roleKey(role))
        } else {
            UserDefaults.standard.removeObject(forKey: roleKey(role))
        }
    }

    /// Who reads which line of a dialogue (iOS `StorySpeechSegmenter`): a role's voice, else the
    /// app's; speakers the story's roster doesn't name get the role voices in turn.
    static func speakers(_ roster: [StorySpeaker]) -> StorySpeakerVoices {
        let selected = selectedID
        return StorySpeakerVoices(
            speakers: roster,
            roleVoice: { roleVoice($0) ?? selected },
            fallbacks: [StorySpeaker.Role.male, .female, .boy, .girl].map { roleVoice($0) ?? selected }
        )
    }

    /// At launch: the stored choice goes to the voice before anything speaks.
    static func applyAtLaunch() {
        GermanVoice.shared.preferredVoiceName = selectedID
    }

    /// The engine's German voices (all of them, sorted), as the core describes them. Empty until
    /// the engine is up.
    static func voices() -> [SystemVoice] {
        SystemVoiceCatalog.german(GermanVoice.shared.germanVoices().map {
            SystemVoice(id: $0.name, locale: $0.locale, quality: $0.quality, latency: $0.latency,
                        needsNetwork: $0.needsNetwork, installed: $0.installed)
        })
    }

    /// Settings' row summary, as iOS's "1 to download". Nil until the engine has started.
    static var summary: String? {
        guard GermanVoice.shared.isReady else { return nil }
        if case .notDownloaded = SystemVoiceCatalog.choice(selectedID, among: voices()) {
            return "1 to download"
        }
        return nil
    }
}

/// The voice list while Settings ▸ Voice is open: refreshed every second and a half, which is
/// also how a download shows up (the engine has no progress callback).
@MainActor
@Observable
final class VoiceSettingsModel {
    /// The rows: `SystemVoiceCatalog.listed`.
    var voices: [SystemVoice] = []
    /// Voices the engine lists that apps can't download (Google's newer Pixel voices).
    var unlisted = 0
    /// The engine has answered (its list may still be empty).
    var loaded = false
    var selectedID: String? = VoiceChoice.selectedID
    /// Downloads asked for here, by voice, with when.
    var downloading: [String: Date] = [:]
    /// Downloads that didn't start or didn't finish in two minutes.
    var stalled: Set<String> = []
    var engineLabel: String? = nil

    static let downloadWait: TimeInterval = 120

    var choice: SystemVoiceChoice { SystemVoiceCatalog.choice(selectedID, among: voices) }

    func watch() async {
        GermanVoice.shared.start()
        engineLabel = GermanVoice.shared.engineLabel
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }
    }

    func refresh() {
        let all = VoiceChoice.voices()
        let fresh = SystemVoiceCatalog.listed(all)
        if fresh != voices { voices = fresh }
        let hidden = SystemVoiceCatalog.unlistedCount(all)
        if hidden != unlisted { unlisted = hidden }
        if GermanVoice.shared.isReady && !loaded { loaded = true }
        let now = Date()
        for (id, started) in Array(downloading) {
            if voices.first(where: { $0.id == id })?.installed == true {
                downloading[id] = nil
            } else if now.timeIntervalSince(started) > Self.downloadWait {
                downloading[id] = nil
                stalled.insert(id)
            }
        }
    }

    /// Picks `voice` for the app (nil: the system default). One that isn't downloaded starts
    /// downloading; until it's in, the default voice reads, as iOS's stand-in does.
    func select(_ voice: SystemVoice?) {
        selectedID = voice?.id
        VoiceChoice.select(voice?.id)
        if let voice, !voice.installed, !isDownloading(voice) {
            download(voice.id)
        }
    }

    /// Google's engine fetches a whole language pack (all four German speakers, offline and
    /// online) for one voice, so a download shows on every voice of its locale.
    func isDownloading(_ voice: SystemVoice) -> Bool {
        if downloading[voice.id] != nil { return true }
        return downloading.keys.contains { id in
            voices.first(where: { $0.id == id })?.locale == voice.locale
        }
    }

    func download(_ id: String) {
        stalled.remove(id)
        if GermanVoice.shared.download(id) {
            downloading[id] = Date()
        } else {
            stalled.insert(id)
        }
    }
}

struct VoiceSettingsView: View {
    @State var model = VoiceSettingsModel()
    @State var couldNotOpen = false
    /// Verstanden? after each revealed Diktat sentence (off by default).
    @AppStorage(DiktatPrefs.readAloudKey) var readAloud = false

    var body: some View {
        List {
            SettingsHeader(icon: "waveform", title: "Voice")

            if model.loaded {
                missingVoiceSection
            }

            Section {
                defaultRow
                ForEach(model.voices) { voice in
                    voiceRow(voice)
                }
                if model.loaded && model.voices.isEmpty {
                    Text("This phone's speech engine lists no German voices. Try More voice options below.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    GermanVoice.shared.speak(VoicePrefs.sample, slow: false)
                } label: {
                    Label("Preview Voice", decorativeSystemImage: "speaker.wave.2")
                }
            } header: {
                Text("Pronunciation").themedSectionHeader()
            } footer: {
                Text(pronunciationFooter)
            }
            .themedListRow()

            DialogueVoicesSection(voices: model.voices.filter(\.installed))

            // The same switch as Diktat's options (`hoeren.diktatReadAloud`), as iOS's Settings ▸ Voice.
            if DiktatDevice.readAloudAvailable {
                Section {
                    Toggle(isOn: $readAloud) {
                        Text("Verstanden? · Read it aloud")
                    }
                } header: {
                    Text("Hören ▸ Diktat").themedSectionHeader()
                } footer: {
                    Text(DiktatReadAloudSection.footer(readAloud))
                }
                .themedListRow()
            }

            Section {
                Button("More voice options") {
                    couldNotOpen = !GermanVoice.shared.openVoiceInstaller()
                        && !GermanVoice.shared.openSystemVoiceSettings()
                }
            } footer: {
                Text(couldNotOpen
                     ? "This phone has no voice settings screen to open."
                     : "Opens the voice screen of \(model.engineLabel ?? "the speech engine"), in case a download doesn't start here.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.watch() }
    }

    var pronunciationFooter: String {
        let source = model.engineLabel.map { "The voices come from \($0). " } ?? ""
        let more = model.unlisted == 0 ? "" : " This phone also lists \(model.unlisted) newer German voices from Google that apps can't download. If they arrive on the phone, they show here."
        return source + "Offline voices work without internet. Online voices send the text to Google to be read aloud and need a connection. The voice you pick reads everything in Die Kartei." + more
    }

    // MARK: Rows

    var defaultRow: some View {
        HStack(spacing: 12) {
            Button {
                model.select(nil)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("System Default")
                    Text("The phone's standard German voice")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(model.selectedID == nil ? .isSelected : .noTraits)
            if model.selectedID == nil {
                Image(systemName: "checkmark")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
            }
        }
    }

    func voiceRow(_ voice: SystemVoice) -> some View {
        let name = SystemVoiceCatalog.name(for: voice)
        let selected = model.selectedID == voice.id
        return HStack(spacing: 12) {
            Button {
                model.select(voice)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                    Text(SystemVoiceCatalog.details(for: voice))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if model.stalled.contains(voice.id) {
                        Text("The download didn't start. Try again, or use More voice options.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : .noTraits)

            if selected {
                Image(systemName: "checkmark")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
            }
            trailingControl(voice, name: name)
        }
    }

    @ViewBuilder
    func trailingControl(_ voice: SystemVoice, name: String) -> some View {
        if voice.installed {
            Button {
                GermanVoice.shared.preview(VoicePrefs.sample, voiceName: voice.id)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .spokenAs("Play a sample of \(name)")
            }
            .buttonStyle(.borderless)
        } else if model.isDownloading(voice) {
            ProgressView()
                .accessibilityLabel(Text("Downloading \(name)"))
        } else {
            Button {
                model.download(voice.id)
            } label: {
                Image(systemName: "arrow.down.circle")
                    .spokenAs("Download \(name)")
            }
            .buttonStyle(.borderless)
        }
    }

    // MARK: Missing voice (iOS's "Download your voices")

    @ViewBuilder
    var missingVoiceSection: some View {
        switch model.choice {
        case .notDownloaded(let voice):
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Download your voice")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("You chose \(SystemVoiceCatalog.name(for: voice)), but this phone doesn't have it yet. The standard German voice reads in its place until it's downloaded.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                }
                if model.isDownloading(voice) {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Downloading…")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Button("Download") { model.download(voice.id) }
                }
            }
            .themedListRow()
        case .notOnDevice(let name):
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your voice isn't on this phone")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("You chose \(name), which this phone's speech engine doesn't have. The standard German voice reads in its place. Pick another voice below.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                }
            }
            .themedListRow()
        case .systemDefault, .ready:
            EmptyView()
        }
    }
}

/// iOS's Dialogue Voices: one voice per role for the speakers of Dialogue and E-Mail stories. A
/// menu per role (a Picker whose rows arrive after it first drew crashed SkipUI); only voices on
/// the phone are offered.
struct DialogueVoicesSection: View {
    let voices: [SystemVoice]
    @State var choices: [String: String] = [:]
    @State var showChildren = false

    var body: some View {
        Section {
            row("Man's voice", .male)
            row("Woman's voice", .female)
            Button {
                showChildren.toggle()
            } label: {
                HStack {
                    Text("Children's voices")
                    Spacer()
                    Image(systemName: showChildren ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            if showChildren {
                row("Boy's voice", .boy)
                row("Girl's voice", .girl)
            }
        } header: {
            Text("Dialogue Voices").themedSectionHeader()
        } footer: {
            Text("Give each speaker their own voice in Dialogue and E-Mail stories. Set just one and that voice reads everyone. Voices download in the list above.")
        }
        .themedListRow()
        .onAppear { load() }
    }

    func load() {
        var out: [String: String] = [:]
        for role in StorySpeaker.Role.allCases {
            if let id = VoiceChoice.roleVoice(role) { out[role.rawValue] = id }
        }
        choices = out
    }

    func name(_ id: String?) -> String {
        guard let id else { return "Default voice" }
        if let voice = voices.first(where: { $0.id == id }) { return SystemVoiceCatalog.name(for: voice) }
        return "Not on this phone"
    }

    func row(_ title: String, _ role: StorySpeaker.Role) -> some View {
        let current = choices[role.rawValue]
        return Menu {
            Button("Default voice") { set(nil, role) }
            ForEach(voices) { voice in
                Button(SystemVoiceCatalog.name(for: voice) + (voice.id == current ? " ✓" : "")) {
                    set(voice.id, role)
                    GermanVoice.shared.preview(VoicePrefs.sample, voiceName: voice.id)
                }
            }
        } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                Text(name(current)).foregroundStyle(.secondary)
            }
        }
    }

    func set(_ id: String?, _ role: StorySpeaker.Role) {
        VoiceChoice.setRoleVoice(id, for: role)
        choices[role.rawValue] = id
    }
}
