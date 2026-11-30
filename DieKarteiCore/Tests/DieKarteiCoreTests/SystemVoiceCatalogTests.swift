import Foundation
import Testing
@testable import DieKarteiCore

/// Android's voice list for Settings ▸ Voice (Platform/SystemVoices+Android.swift).
@MainActor
struct SystemVoiceCatalogTests {
    /// The voices Google TTS reported on the emulator (docs/android-parity/voices.md), plus one
    /// French voice and one Austrian.
    static let reported: [SystemVoice] = [
        SystemVoice(id: "de-de-x-nfh-network", locale: "de-DE", quality: 400, latency: 200, needsNetwork: true),
        SystemVoice(id: "de-de-x-dea-local", locale: "de-DE", quality: 400, latency: 200),
        SystemVoice(id: "fr-fr-x-frb-local", locale: "fr-FR", quality: 400, latency: 200, installed: false),
        SystemVoice(id: "de-de-x-deb-local", locale: "de-DE", quality: 400, latency: 200, installed: false),
        SystemVoice(id: "de-at-x-dea-local", locale: "de-AT", quality: 300, latency: 300),
        SystemVoice(id: "de-de-x-nfh-local", locale: "de-DE", quality: 400, latency: 200),
    ]

    @Test func listsGermanOnlyGermanyFirstOfflineBeforeOnline() {
        let ids = SystemVoiceCatalog.german(Self.reported).map(\.id)
        #expect(ids == [
            "de-de-x-deb-local",
            "de-de-x-dea-local",
            "de-de-x-nfh-local",
            "de-de-x-nfh-network",
            "de-at-x-dea-local",
        ])
    }

    @Test func namesGoogleCodesAndOthers() {
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-de-x-dea-local") == "Woman 1")
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-de-x-deg-network") == "Man 2")
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-at-x-dea-local") == "Woman 1 (Austria)")
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-de-x-zzz-local") == "Voice ZZZ")
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-de-x-star02-local") == "New voice 2")
        // An iOS choice carried over, and another engine's name.
        #expect(SystemVoiceCatalog.name(forIdentifier: "com.apple.voice.premium.de-DE.Anna") == "Anna")
        #expect(SystemVoiceCatalog.name(forIdentifier: "de-DE-language") == "de-DE-language")
    }

    @Test func detailsSayWhereItRunsAndHowGood() {
        let voices = Dictionary(uniqueKeysWithValues: Self.reported.map { ($0.id, $0) })
        #expect(SystemVoiceCatalog.details(for: voices["de-de-x-dea-local"]!) == "Offline · High quality · Starts quickly")
        #expect(SystemVoiceCatalog.details(for: voices["de-de-x-nfh-network"]!) == "Online, needs internet · High quality · Starts quickly")
        #expect(SystemVoiceCatalog.details(for: voices["de-de-x-deb-local"]!) == "Not downloaded · Offline · High quality · Starts quickly")
        #expect(SystemVoiceCatalog.details(for: voices["de-at-x-dea-local"]!) == "Offline · Normal quality")
        #expect(SystemVoiceCatalog.qualityLabel(500) == "Very high quality")
        #expect(SystemVoiceCatalog.latencyLabel(400) == "Slow to start")
    }

    /// The Pixel lists Google's newer voices (`star…`) as not installed, but setting one doesn't
    /// download it: they stay off the list until the phone has them.
    @Test func leavesOutVoicesAppsCantDownload() {
        let voices = Self.reported + [
            SystemVoice(id: "de-de-x-star02-local", locale: "de-DE", quality: 400, latency: 200, installed: false),
            SystemVoice(id: "de-de-x-star16-local", locale: "de-DE", quality: 400, latency: 200, installed: true),
        ]
        let ids = SystemVoiceCatalog.listed(voices).map(\.id)
        #expect(!ids.contains("de-de-x-star02-local"))
        #expect(ids.contains("de-de-x-star16-local"))
        #expect(ids.contains("de-de-x-deb-local"))   // not installed, but Google downloads it
        #expect(SystemVoiceCatalog.unlistedCount(voices) == 1)
        #expect(SystemVoiceCatalog.appCanDownload("de-de-x-dea-local"))
        #expect(!SystemVoiceCatalog.appCanDownload("de-de-x-star08-local"))
        #expect(SystemVoiceCatalog.appCanDownload("de-DE-language"))
    }

    /// As iOS: a stand-in reads for a missing voice, and the choice itself stays.
    @Test func choiceAgainstTheList() {
        let voices = SystemVoiceCatalog.german(Self.reported)
        #expect(SystemVoiceCatalog.choice(nil, among: voices) == .systemDefault)
        #expect(SystemVoiceCatalog.choice("", among: voices) == .systemDefault)
        #expect(SystemVoiceCatalog.choice("de-de-x-dea-local", among: voices) == .ready(voices[1]))
        #expect(SystemVoiceCatalog.choice("de-de-x-deb-local", among: voices) == .notDownloaded(voices[0]))
        #expect(SystemVoiceCatalog.choice("com.apple.voice.premium.de-DE.Anna", among: voices) == .notOnDevice("Anna"))
    }
}
