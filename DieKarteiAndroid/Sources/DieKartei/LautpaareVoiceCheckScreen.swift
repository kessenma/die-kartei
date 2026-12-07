@testable import DieKarteiCore
import Foundation
import GermanVoice
import SwiftUI

/// Settings ▸ Developer ▸ Lautpaare-Stimmencheck (Android, debug builds): every word of the bundled
/// Lautpaare pairs rendered in every German voice the drill uses (`DiktatDevice.voices()`), with
/// `TextToSpeech.synthesizeToFile` at the drill's rate, into `files/lautpaare-voicecheck/<voice>/
/// <word>.wav`, for the Mac voice check (training/scripts/lautpaare_voice_check.py; recipe in
/// docs/ON_DEVICE_AI.md ▸ 4 ▸ Android). Extra words (the 65 authored candidates) can be added in
/// `files/lautpaare-voicecheck/words.txt`, one per line. Each file's length and leading silence
/// are measured (is a short word clipped?) and logged („Lautpaare voice check: …“). Nothing plays
/// and no study data is touched.
struct LautpaareVoiceCheckScreen: View {
    struct Clip {
        let voice: String
        let word: String
        let ok: Bool
        let ms: Int
        let leadMs: Int
        let voicedMs: Int
    }

    @State var voices: [DiktatVoiceOption] = []
    @State var includeOnline = false
    @State var clips: [Clip] = []
    @State var total = 0
    @State var running: Task<Void, Never>?
    @State var summary: String?
    @State var seconds = 0.0

    static var folder: URL {
        TutorStore.modelsDirectory.deletingLastPathComponent().appendingPathComponent("lautpaare-voicecheck")
    }

    var words: [String] {
        var out: [String] = []
        for pair in LautpaareContent.bundled.pairs {
            for w in [pair.a.text, pair.b.text] where !out.contains(w) { out.append(w) }
        }
        let extra = (try? String(contentsOf: Self.folder.appendingPathComponent("words.txt"), encoding: .utf8)) ?? ""
        for line in extra.split(separator: "\n") {
            let w = line.trimmingCharacters(in: .whitespaces)
            if !w.isEmpty && !out.contains(w) { out.append(w) }
        }
        return out
    }

    var body: some View {
        List {
            Section {
                Text("Renders every Lautpaare word in every German voice into files/lautpaare-voicecheck/ for the voice check on a computer. Extra words: files/lautpaare-voicecheck/words.txt. Nothing plays; no study data.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Online voices too", isOn: $includeOnline)
                Text("\(words.count) words × \(chosenVoices.count) voices").font(.callout).monospacedDigit()
                if running != nil {
                    HStack {
                        ProgressView()
                        Text("\(clips.count) / \(total)").font(.caption).monospacedDigit()
                    }
                    Button("Stop", role: .destructive) { running?.cancel(); running = nil }
                } else {
                    Button("Rendern · Render \(words.count * chosenVoices.count) files") { start() }
                        .disabled(chosenVoices.isEmpty)
                }
            } header: {
                Text("Lautpaare · Stimmencheck").themedSectionHeader()
            }
            .themedListRow()

            Section {
                ForEach(chosenVoices) { v in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(v.name)
                        Text(v.id).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Stimmen · Voices").themedSectionHeader()
            }
            .themedListRow()

            if let summary {
                Section {
                    Text(summary)
                        .font(.system(size: 11, design: .monospaced))
                } header: {
                    Text("Ergebnis · Result").themedSectionHeader()
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Stimmencheck")
        .onAppear { voices = DiktatDevice.voices() }
        .task {
            var tries = 0
            while voices.isEmpty && tries < 8 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                voices = DiktatDevice.voices()
                tries += 1
            }
        }
        .onDisappear { running?.cancel() }
    }

    /// The drill's voices, or every installed German voice with the online ones.
    var chosenVoices: [DiktatVoiceOption] {
        guard includeOnline else { return voices }
        return VoiceChoice.voices().filter(\.installed).map { voice in
            DiktatVoiceOption(id: voice.id, name: SystemVoiceCatalog.name(for: voice) + (voice.needsNetwork ? " (online)" : ""),
                              quality: .basic, detail: nil)
        }
    }

    func start() {
        let voiceList = chosenVoices
        let wordList = words
        clips = []
        total = voiceList.count * wordList.count
        summary = nil
        let began = Date()
        running = Task { @MainActor in
            var manifest: [[String: String]] = []
            for voice in voiceList {
                manifest.append(["id": voice.id, "tag": voice.id, "name": voice.name])
                for word in wordList {
                    if Task.isCancelled { break }
                    let url = Self.folder.appendingPathComponent(voice.id).appendingPathComponent("\(word).wav")
                    try? FileManager.default.removeItem(at: url)
                    let ok: Bool = await withCheckedContinuation { done in
                        GermanVoice.shared.synthesize(word, voiceName: voice.id, path: url.path) { done.resume(returning: $0) }
                    }
                    let m = ok ? Self.measure(url) : nil
                    let clip = Clip(voice: voice.id, word: word, ok: ok && m != nil, ms: m?.ms ?? 0,
                                    leadMs: m?.leadMs ?? 0, voicedMs: m?.voicedMs ?? 0)
                    clips.append(clip)
                    logger.info("Lautpaare voice check: \(voice.id) · \(word) · \(ok ? "ok" : "failed") · \(clip.ms) ms · lead \(clip.leadMs) ms · voiced \(clip.voicedMs) ms")
                }
            }
            if let data = try? JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted]) {
                try? data.write(to: Self.folder.appendingPathComponent("voices.json"))
            }
            seconds = Date().timeIntervalSince(began)
            summary = Self.summarise(clips, voices: voiceList, seconds: seconds)
            for line in (summary ?? "").split(separator: "\n") { logger.info("Lautpaare voice check: \(String(line))") }
            running = nil
        }
    }

    static func summarise(_ clips: [Clip], voices: [DiktatVoiceOption], seconds: Double) -> String {
        var lines = ["\(clips.filter(\.ok).count) of \(clips.count) rendered in \(Int(seconds)) s"]
        for v in voices {
            let mine = clips.filter { $0.voice == v.id && $0.ok }
            guard !mine.isEmpty else {
                lines.append("\(v.id): none rendered")
                continue
            }
            let voiced = mine.map(\.voicedMs).sorted()
            let leads = mine.map(\.leadMs).sorted()
            let shortest = mine.min { $0.voicedMs < $1.voicedMs }
            lines.append("\(v.id): \(mine.count) files · voiced \(voiced[0])–\(voiced[voiced.count - 1]) ms (median \(voiced[voiced.count / 2])) · lead \(leads[0])–\(leads[leads.count - 1]) ms · shortest „\(shortest?.word ?? "")“")
        }
        let failed = clips.filter { !$0.ok }
        if !failed.isEmpty {
            lines.append("failed: " + failed.prefix(12).map { "\($0.voice)/\($0.word)" }.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }

    /// A 16-bit PCM WAV's length, its silence before the voice, and the voiced span (first to last
    /// 10 ms frame within 30 dB of the loudest), in milliseconds. Nil when it can't be read.
    static func measure(_ url: URL) -> (ms: Int, leadMs: Int, voicedMs: Int)? {
        guard let data = try? Data(contentsOf: url), data.count > 44 else { return nil }
        let bytes = [UInt8](data)
        func u32(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 | Int(bytes[i + 2]) << 16 | Int(bytes[i + 3]) << 24 }
        func u16(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
        var rate = 0, channels = 1, bits = 16
        var at = 12
        var start = -1, length = 0
        while at + 8 <= bytes.count {
            let tag = String(decoding: bytes[at..<at + 4], as: UTF8.self)
            let size = u32(at + 4)
            if tag == "fmt " {
                channels = u16(at + 10)
                rate = u32(at + 12)
                bits = u16(at + 22)
            } else if tag == "data" {
                start = at + 8
                length = min(size, bytes.count - start)
                break
            }
            at += 8 + size + (size % 2)
        }
        guard start > 0, rate > 0, bits == 16, channels >= 1 else { return nil }
        let frameBytes = 2 * channels
        let samples = length / frameBytes
        guard samples > 0 else { return nil }
        let window = max(1, rate / 100)
        var energies: [Double] = []
        var i = 0
        while i < samples {
            var sum = 0.0
            let end = min(samples, i + window)
            for j in i..<end {
                var v = u16(start + j * frameBytes)
                if v >= 32768 { v -= 65536 }
                sum += Double(v * v)
            }
            energies.append(sum / Double(end - i))
            i += window
        }
        let peak = energies.max() ?? 0
        let ms = samples * 1000 / rate
        guard peak > 0 else { return (ms, ms, 0) }
        let floor = peak / 1000.0
        let first = energies.firstIndex { $0 >= floor } ?? 0
        let last = energies.lastIndex { $0 >= floor } ?? first
        return (ms, first * 10, (last - first + 1) * 10)
    }
}

/// Settings ▸ Developer ▸ Lautpaare screens (Android, debug builds): iOS's `-hoeren.debugOpen
/// lautpaareAnswered|Right|Midway|Finish` states of the linked drill (`LautpaareSetup.debugStage`):
/// it answers by itself and never saves the round, so these are safe on a learner's phone.
struct LautpaareDebugStagesScreen: View {
    @State var running: LautpaareSetup?

    var body: some View {
        List {
            Section {
                ForEach(["answered", "right", "midway", "finish"], id: \.self) { stage in
                    Button("Drill: \(stage)") { open(stage) }
                }
            } footer: {
                Text("The drill in a set state (it answers by itself); never saved as a round.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle("Lautpaare screens")
        .fullScreenCover(item: $running) { setup in
            NavigationStack {
                LautpaareDrillView(setup: setup).id(setup.id)
            }
        }
    }

    func open(_ stage: String) {
        var rng = SystemRandomNumberGenerator()
        var setup = LautpaareSetup.make(content: .bundled, history: HoerenHistory.shared.lautpaare,
                                        voices: DiktatDevice.voices(), rng: &rng)
        setup.debugStage = stage
        running = setup
    }
}
