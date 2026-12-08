import Foundation
import SwiftUI
@testable import DieKarteiCore
import GermanVoice

// Settings ▸ Model ▸ Speech recognition: Parakeet's optional download, the switch, delete
// (docs/SPRECHSPIELE.md ▸ C), and in debug builds the WAV probe that runs test clips through the
// same detector and recognizer as the microphone.

/// The Parakeet row on the models screen, under the tutors.
struct ParakeetModelSection: View {
    @State var store = ParakeetStore.shared
    #if DEBUG
    @State var probeLine = ""
    #endif

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 34, height: 34)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Parakeet")
                            .foregroundStyle(Color.primary)
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if store.isOnDevice && store.enabled {
                        Image(systemName: "checkmark")
                            .spokenAs("In use")
                    }
                }
                progressOrButtons
            }
            if store.isOnDevice {
                Toggle("Listen with Parakeet", isOn: $store.enabled)
            }
            #if DEBUG
            Button("Transcribe test clips (asr-probe)") {
                probeLine = "Running…"
                Task { probeLine = await ParakeetProbe.run("parakeet,ear") }
            }
            .disabled(!store.isOnDevice)
            if !probeLine.isEmpty {
                Text(probeLine).font(.footnote).foregroundStyle(.secondary)
            }
            #endif
        } header: {
            Text("Speech recognition")
        } footer: {
            Text(footer)
        }
        .onAppear { store.refresh() }
    }

    var totalGB: Double { Double(ParakeetCatalog.totalBytes) / 1e9 }

    var detail: String {
        String(format: "%.2f GB", totalGB) + " · German speech to text, offline" + (store.isOnDevice ? " · on this phone" : "")
    }

    var footer: String {
        "Parakeet listens wherever the app does: chats, games, reading aloud. Without it, the app uses "
            + "Android's own speech recognition. Parakeet TDT 0.6B v3 by NVIDIA (CC BY 4.0), run with sherpa-onnx."
    }

    @ViewBuilder
    var progressOrButtons: some View {
        let total = ParakeetCatalog.totalBytes
        if case .running(let bytes) = store.download {
            ProgressView(value: Double(bytes), total: Double(total))
            HStack {
                Text(String(format: "%.2f of %.2f GB", Double(bytes) / 1e9, Double(total) / 1e9))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Stop") { store.cancelDownload() }
                    .buttonStyle(.borderless)
            }
        } else if case .waiting(let saved, let retryIn) = store.download {
            ProgressView(value: Double(saved), total: Double(total))
            HStack {
                Text(String(format: "No connection. Trying again in %d s · %.2f of %.2f GB saved", retryIn,
                            Double(saved) / 1e9, Double(total) / 1e9))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Stop") { store.cancelDownload() }
                    .buttonStyle(.borderless)
            }
        } else if store.isOnDevice {
            Button("Delete") { store.delete() }
                .foregroundStyle(Color.red)
                .buttonStyle(.borderless)
        } else {
            if case .failed(let message) = store.download {
                Text(message).font(.caption).foregroundStyle(Color.red)
            }
            let saved = store.savedBytes
            if saved > 0 {
                Text(String(format: "Paused · %.2f of %.2f GB saved", Double(saved) / 1e9, totalGB))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button(saved > 0 ? "Resume download" : "Download") { store.startDownload() }
                .buttonStyle(.borderless)
        }
    }
}

// MARK: - The WAV probe (debug builds)

/// Runs every WAV in `files/asr-probe/` through Parakeet (`ParakeetEar.transcribeFile`: the same
/// detector and recognizer as the microphone) and Android's recognizer (`GermanEar.recognizeFile`),
/// logging `[asr-probe]` lines (name, seconds, text, resident memory) for the WER script on the Mac.
/// Started from the button above, or at launch with the setting `parakeet.debugProbe` set to a
/// mode list (`parakeet`, `ear`, `tutor`: load the tutor first, for the memory reading).
@MainActor
enum ParakeetProbe {
    static let key = "parakeet.debugProbe"

    static var folder: URL {
        TutorStore.modelsDirectory.deletingLastPathComponent().appendingPathComponent("asr-probe", isDirectory: true)
    }

    static func runAtLaunchIfAsked() {
        #if DEBUG
        guard let mode = UserDefaults.standard.string(forKey: key), !mode.isEmpty else { return }
        UserDefaults.standard.removeObject(forKey: key)
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            let summary = await run(mode)
            logger.info("[asr-probe] \(summary)")
        }
        #endif
    }

    /// Returns a one-line summary.
    static func run(_ mode: String) async -> String {
        let wavs = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { $0.hasSuffix(".wav") }
            .sorted()
        logger.info("[asr-probe] start \(mode) · \(wavs.count) clips · rss \(ParakeetEar.residentMB()) MB")
        if mode.contains("tutor") {
            let ok = await TutorStore.shared.ensureLoaded()
            logger.info("[asr-probe] tutor loaded \(ok) · rss \(ParakeetEar.residentMB()) MB")
        }
        var parakeetSeconds = 0.0
        var audioSeconds = 0.0
        if mode.contains("parakeet") {
            let started = Date()
            let ok = await ParakeetStore.shared.ensureLoaded()
            logger.info("[asr-probe] parakeet loaded \(ok) in \(String(format: "%.1f", Date().timeIntervalSince(started))) s · rss \(ParakeetEar.residentMB()) MB")
            if ok {
                for name in wavs {
                    let path = folder.appendingPathComponent(name).path
                    let (text, audio, decode): (String, Double, Double) = await withCheckedContinuation { continuation in
                        ParakeetEar.shared.transcribeFile(path: path) { text, audio, decode in
                            continuation.resume(returning: (text, audio, decode))
                        }
                    }
                    parakeetSeconds += decode
                    audioSeconds += audio
                    logger.info("[asr-probe] parakeet\t\(name)\t\(String(format: "%.2f", audio))\t\(String(format: "%.2f", decode))\t\(text)")
                }
                logger.info("[asr-probe] parakeet done · rss \(ParakeetEar.residentMB()) MB")
            }
        }
        if mode.contains("ear") {
            for name in wavs {
                let path = folder.appendingPathComponent(name).path
                let text = await recognizeWithAndroid(path)
                logger.info("[asr-probe] ear\t\(name)\t\(text)")
            }
        }
        let rtf = audioSeconds > 0 ? parakeetSeconds / audioSeconds : 0
        return String(format: "%d clips · Parakeet RTF %.2f · rss %d MB", wavs.count, rtf, ParakeetEar.residentMB())
    }

    /// Android's recognizer on a file (on the device first, online when the phone has no German).
    static func recognizeWithAndroid(_ path: String) async -> String {
        guard GermanEar.shared.canRecognizeFiles, let info = GermanMic.wavInfo(path: path) else { return "(no file recognition)" }
        // As Verstanden? on its branch: from where the voice starts, one segmented session.
        let start = GermanMic.speechStart(path: path, dataOffset: info.dataOffset, sampleRate: info.sampleRate)
        for onDevice in [true, false] {
            let (text, code): (String, Int) = await withCheckedContinuation { continuation in
                var heard: [String] = []
                var done = false
                GermanEar.shared.recognizeFile(path: path, dataOffset: start, sampleRate: info.sampleRate,
                                               onDevice: onDevice, segmented: true, onText: { text, isFinal in
                    if isFinal, !text.isEmpty { heard.append(text) }
                }, onEnd: { code in
                    guard !done else { return }
                    done = true
                    continuation.resume(returning: (heard.joined(separator: " "), code))
                })
            }
            GermanEar.shared.releaseFile()
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !text.isEmpty { return text }
            logger.info("[asr-probe] ear error \(code) onDevice \(onDevice)")
            if !onDevice { return code == 0 ? "" : "(error \(code))" }
        }
        return "(no German recognizer)"
    }
}
