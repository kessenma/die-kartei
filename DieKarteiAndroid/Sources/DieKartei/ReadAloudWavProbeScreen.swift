@testable import DieKarteiCore
import Foundation
import SwiftUI

/// Settings ▸ Developer ▸ Vorlese-Probe aus Dateien (Android, debug builds): the read-aloud probe's
/// sentences recognised from WAV files instead of the microphone, so the phone's real recognizer
/// can be tested without a person (docs/ON_DEVICE_AI.md ▸ 3 ▸ Android). Put 16-bit mono WAV files
/// in the app's `files/readaloud-wav/`, named by the probe item they read (`07-….wav` = item 7,
/// `ReadAloudProbe.items`; other names are recognised but not scored), e.g.
/// `adb exec-in "run-as com.kessenma.diekartei sh -c 'cat > files/readaloud-wav/07.wav'" < 07.wav`.
/// Each file goes through `ReadAloudRecognizer.recognize(fileAt:)`, the same route as a reading;
/// the results use the probe's own comparison and summary and go to logcat
/// ("ReadAloud WAV probe: …"). Touches no study data.
struct ReadAloudWavProbeScreen: View {
    struct Row: Identifiable {
        let id: String
        let file: URL
        let item: ReadAloudProbeItem?
        var heard: String?
        var seconds: Double = 0
        var audio: Double = 0
    }

    @State var recognizer = ReadAloudRecognizer()
    @State var rows: [Row] = []
    @State var running: Task<Void, Never>?
    @State var summary: String?
    @State var copied = false

    static var folder: URL {
        TutorStore.modelsDirectory.deletingLastPathComponent().appendingPathComponent("readaloud-wav")
    }

    var body: some View {
        List {
            Section {
                Text("Recognises the WAV files in files/readaloud-wav/ (16-bit mono; named 07-….wav for probe item 7) with the same recognizer route as Verstanden?. Never given the sentence.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if rows.isEmpty {
                    Text("No WAV files there yet.").font(.callout)
                } else if running != nil {
                    HStack {
                        ProgressView()
                        Text("\(rows.filter { $0.heard != nil }.count) / \(rows.count)").font(.caption).monospacedDigit()
                    }
                    Button("Stop", role: .destructive) { running?.cancel(); recognizer.cancel(); running = nil }
                } else {
                    Button("Erkennen · Recognise \(rows.count) files") { start() }
                }
                Button("Reload the folder") { load() }
            } header: {
                Text("Vorlese-Probe aus Dateien · WAV probe").themedSectionHeader()
            }
            .themedListRow()

            if let summary {
                Section {
                    Text(summary)
                        .font(.system(size: 11, design: .monospaced))
                    Button(copied ? "Kopiert · Copied" : "Copy") {
                        UIPasteboard.general.string = summary
                        copied = true
                    }
                }
                .themedListRow()
            }

            Section {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.file.lastPathComponent).font(.caption.weight(.semibold))
                        if let item = row.item {
                            Text(item.toRead).font(.callout)
                        }
                        if let heard = row.heard {
                            Text("Gehört: " + (heard.isEmpty ? "(nothing)" : heard)).font(.caption)
                            Text(Self.verdict(row)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle("WAV probe")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onDisappear {
            running?.cancel()
            recognizer.cancel()
        }
    }

    func load() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        rows = files.filter { $0.pathExtension.lowercased() == "wav" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let digits = url.lastPathComponent.prefix { $0.isNumber }
                let item = Int(digits).flatMap { n in ReadAloudProbe.items.first { $0.id == n } }
                return Row(id: url.lastPathComponent, file: url, item: item)
            }
        summary = nil
    }

    func start() {
        summary = nil
        copied = false
        for i in rows.indices { rows[i].heard = nil }
        running = Task { @MainActor in
            // The recognizer service wants the microphone permission even for a file.
            if !recognizer.isAvailable {
                guard await recognizer.requestAuthorization() else {
                    summary = recognizer.unavailableMessage ?? "The microphone permission is needed."
                    running = nil
                    return
                }
            }
            for i in rows.indices {
                if Task.isCancelled { break }
                let started = Date()
                let heard: String = await withCheckedContinuation { done in
                    recognizer.recognize(fileAt: rows[i].file) { done.resume(returning: $0) }
                }
                rows[i].heard = heard
                rows[i].seconds = Date().timeIntervalSince(started)
                rows[i].audio = recognizer.lastAudioSeconds
                logger.info("ReadAloud WAV probe: \(rows[i].id) · \(recognizer.lastRoute ?? "?") · \(String(format: "%.1f", rows[i].seconds)) s for \(String(format: "%.1f", rows[i].audio)) s audio · heard „\(heard)“ · \(Self.verdict(rows[i]))")
            }
            summary = Self.summary(rows, route: recognizer.lastRoute)
            for line in (summary ?? "").split(separator: "\n") { logger.info("ReadAloud WAV probe: \(String(line))") }
            running = nil
        }
    }

    /// One file's outcome, as the probe reports it.
    static func verdict(_ row: Row) -> String {
        guard let heard = row.heard else { return "" }
        guard let item = row.item else { return "(no probe item)" }
        if item.slip != nil, let outcome = ReadAloudProbe.outcome(item, heard: heard) {
            switch outcome {
            case .caught: return "Slip caught (heard as read)"
            case .repaired: return "Slip repaired (heard as the correct form)"
            case .other: return "Slip heard as something else"
            }
        }
        let check = ReadAloudCheck.compare(reference: item.sentence, heard: heard)
        let missed = check.words.filter { !$0.understood }
        return missed.isEmpty ? "All \(check.total) words understood"
            : "Missed: " + missed.map { $0.text + ($0.heardAs.map { " (\($0))" } ?? "") }.joined(separator: ", ")
    }

    /// The probe's summary over the files that read a probe item, plus the timings.
    static func summary(_ rows: [Row], route: String?) -> String {
        let results = rows.compactMap { row -> ReadAloudProbeResult? in
            guard let item = row.item, let heard = row.heard else { return nil }
            return ReadAloudProbeResult(id: item.id, heard: heard, seconds: row.seconds)
        }
        let s = ReadAloudProbe.summary(results)
        let audio = rows.reduce(0) { $0 + $1.audio }
        let wait = rows.reduce(0) { $0 + $1.seconds }
        return [
            "WAV probe on \(DeviceInfo.deviceModel), \(DeviceInfo.osVersion) · route: \(route ?? "?")",
            "files: \(rows.count), probe items: \(results.count)",
            "correctly read words missed: \(s.normalMissed) of \(s.normalWords) (\(ReadAloudProbe.percent(s.missRate)))",
            "slips repaired: \(s.repaired) of \(s.slips) (\(ReadAloudProbe.percent(s.repairRate))), caught \(s.caught), other \(s.other)",
            String(format: "recognition: %.1f s for %.1f s of audio (%.2f× real time)", wait, audio, audio > 0 ? wait / audio : 0),
        ].joined(separator: "\n")
    }
}
