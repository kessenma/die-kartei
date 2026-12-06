import Foundation

// A real file in the core, not a link to the app: Android's list of system voices for
// Settings ▸ Voice. iOS lists its AVSpeech voices with `GermanVoiceCatalog`
// (DialogueVoicePickerSection.swift); Android's speech engine (Google's) names its voices with
// codes such as `de-de-x-dea-local`, which this turns into names, details and a choice.

/// iOS's key for the chosen pronunciation voice (`MLXModelManager.selectedVoiceIdentifier`).
/// Android stores the engine's voice name there; nil or missing means the system default.
nonisolated enum VoicePrefs {
    static let selectedKey = "selectedVoiceIdentifier"
    /// The line both apps' Preview Voice button speaks.
    static let sample = "Guten Tag! Wie geht es Ihnen?"
}

/// One voice of Android's speech engine, as `TextToSpeech.getVoices()` reports it.
nonisolated struct SystemVoice: Hashable, Sendable, Identifiable {
    /// The engine's voice name (`Voice.getName()`), e.g. `de-de-x-dea-local`.
    var id: String
    /// BCP 47 tag, e.g. `de-DE`.
    var locale: String
    /// `Voice.QUALITY_*`: 100 very low … 500 very high.
    var quality: Int
    /// `Voice.LATENCY_*`: 100 very low … 500 very high.
    var latency: Int
    var needsNetwork: Bool
    /// False while the engine flags the voice `notInstalled` (its data isn't on the phone yet).
    var installed: Bool

    init(id: String, locale: String, quality: Int = 300, latency: Int = 300,
         needsNetwork: Bool = false, installed: Bool = true) {
        self.id = id
        self.locale = locale
        self.quality = quality
        self.latency = latency
        self.needsNetwork = needsNetwork
        self.installed = installed
    }
}

/// What the chosen voice is on this phone.
nonisolated enum SystemVoiceChoice: Equatable, Sendable {
    /// Nothing chosen: the engine's default German voice reads.
    case systemDefault
    /// The chosen voice, ready.
    case ready(SystemVoice)
    /// Chosen, but its data isn't downloaded yet: the default German voice reads until it is.
    case notDownloaded(SystemVoice)
    /// Chosen on another device or with another engine; this phone doesn't list it. The name is
    /// for display only.
    case notOnDevice(String)
}

nonisolated enum SystemVoiceCatalog {
    /// Google's German speakers. Google names them only by code, so the app gives them plain
    /// names (two women, two men; pitch measured in docs/android-parity/voices.md).
    static let speakers: [String: String] = [
        "dea": "Woman 1",
        "nfh": "Woman 2",
        "deb": "Man 1",
        "deg": "Man 2",
    ]

    static let regions: [String: String] = [
        "AT": "Austria",
        "CH": "Switzerland",
        "BE": "Belgium",
        "LU": "Luxembourg",
        "LI": "Liechtenstein",
    ]

    /// The German voices, Germany's first, each speaker's offline voice before its online one.
    static func german(_ voices: [SystemVoice]) -> [SystemVoice] {
        voices
            .filter { $0.locale.lowercased().hasPrefix("de") }
            .sorted { lhs, rhs in
                let lRegion = region(of: lhs.locale) ?? "", rRegion = region(of: rhs.locale) ?? ""
                if lRegion != rRegion { return lRegion < rRegion }
                let lName = speakerName(lhs.id), rName = speakerName(rhs.id)
                if lName != rName { return lName < rName }
                if lhs.needsNetwork != rhs.needsNetwork { return !lhs.needsNetwork }
                return lhs.id < rhs.id
            }
    }

    /// What Settings ▸ Voice lists: the German voices, less those that aren't on the phone and
    /// can't be downloaded from an app. Those show once they're installed.
    static func listed(_ voices: [SystemVoice]) -> [SystemVoice] {
        german(voices).filter { $0.installed || appCanDownload($0.id) }
    }

    /// German voices left out of `listed` (not on the phone, no download from apps).
    static func unlistedCount(_ voices: [SystemVoice]) -> Int {
        german(voices).count - listed(voices).count
    }

    /// Whether setting the voice makes the engine download it. Google's newer voices on a Pixel
    /// (`de-de-x-star02-local` …, which its engine calls VoiceLM) are "externally downloaded":
    /// setting one logs „Unavailable voice … is externally downloaded - skipping“ and reads with a
    /// stand-in, and Google's own voice-data screen doesn't offer them either.
    static func appCanDownload(_ id: String) -> Bool {
        guard let code = googleCode(id) else { return true }
        return !code.hasPrefix("star")
    }

    /// "Woman 1", "Man 2 (Austria)", "New voice 2" (Google's `star02`); an unknown Google code reads "Voice ABC", another engine's
    /// name or iOS's identifier its last part ("com.apple.voice.premium.de-DE.Anna" → "Anna").
    static func name(for voice: SystemVoice) -> String {
        let base = speakerName(voice.id)
        guard let region = region(of: voice.locale).flatMap({ regions[$0] }) else { return base }
        return "\(base) (\(region))"
    }

    static func name(forIdentifier id: String) -> String {
        name(for: SystemVoice(id: id, locale: googleLocale(id) ?? "de-DE"))
    }

    /// "Offline · High quality · Starts quickly", "Online, needs internet · …",
    /// "Not downloaded · …".
    static func details(for voice: SystemVoice) -> String {
        var parts: [String] = []
        if !voice.installed { parts.append("Not downloaded") }
        parts.append(voice.needsNetwork ? "Online, needs internet" : "Offline")
        parts.append(qualityLabel(voice.quality))
        if let latency = latencyLabel(voice.latency) { parts.append(latency) }
        return parts.joined(separator: " · ")
    }

    static func qualityLabel(_ quality: Int) -> String {
        switch quality {
        case 450...: return "Very high quality"
        case 350..<450: return "High quality"
        case 250..<350: return "Normal quality"
        case 150..<250: return "Low quality"
        default: return "Very low quality"
        }
    }

    /// Only the ends of the scale are worth a word.
    static func latencyLabel(_ latency: Int) -> String? {
        switch latency {
        case ..<250: return "Starts quickly"
        case 350...: return "Slow to start"
        default: return nil
        }
    }

    /// The chosen voice (`VoicePrefs.selectedKey`) against what the engine lists. With no list
    /// yet (the engine still starting) a choice reads as not on the device, so callers wait for
    /// the list before they warn.
    static func choice(_ id: String?, among voices: [SystemVoice]) -> SystemVoiceChoice {
        guard let id, !id.isEmpty else { return .systemDefault }
        guard let voice = voices.first(where: { $0.id == id }) else {
            return .notOnDevice(name(forIdentifier: id))
        }
        return voice.installed ? .ready(voice) : .notDownloaded(voice)
    }

    // MARK: Parsing

    /// Google's `de-de-x-dea-local` → "Woman 1"; anything else as `name(for:)` says.
    static func speakerName(_ id: String) -> String {
        if let code = googleCode(id) {
            if let name = speakers[code] { return name }
            if code.hasPrefix("star"), let number = Int(code.dropFirst(4)) {
                return "New voice \(number)"
            }
            return "Voice \(code.uppercased())"
        }
        if id.contains(".") {
            return id.split(separator: ".").last.map(String.init) ?? id
        }
        return id
    }

    /// The speaker code of a Google voice name (`de-de-x-dea-local` → `dea`).
    static func googleCode(_ id: String) -> String? {
        let parts = id.lowercased().split(separator: "-").map(String.init)
        guard parts.count >= 4, parts[2] == "x" else { return nil }
        return parts[3]
    }

    /// `de-at-x-…` → `de-AT`.
    static func googleLocale(_ id: String) -> String? {
        let parts = id.split(separator: "-").map(String.init)
        guard googleCode(id) != nil else { return nil }
        return "\(parts[0].lowercased())-\(parts[1].uppercased())"
    }

    /// The region of `de-AT` (`AT`); nil for Germany or no region.
    static func region(of locale: String) -> String? {
        let parts = locale.replacingOccurrences(of: "_", with: "-").split(separator: "-")
        guard parts.count >= 2 else { return nil }
        let region = parts[1].uppercased()
        return region == "DE" ? nil : region
    }
}
