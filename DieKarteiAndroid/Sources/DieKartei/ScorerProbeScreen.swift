@testable import DieKarteiCore
import Foundation
import SwiftUI

/// Settings ▸ Developer ▸ Scorer probe (iOS `ScorerProbeView`, docs/ON_DEVICE_AI.md ▸ 1): the 331
/// bundled keyed gaps (`ScorerProbe.items`, shared) through the app's own llama.cpp scorer
/// (`TutorStore.scoreCandidates`), to compare with iOS/MLX (E2B: 323 of 331) and to time this
/// phone. Touches no study data. The rows go to `files/scorer-probe-<model>.json` (the iOS probe's
/// fields), the summary to the screen and to logcat.
struct ScorerProbeScreen: View {
    @State var tutors = TutorStore.shared
    @State var modelID: String = ""
    @State var done = 0
    @State var total = 0
    @State var summary: String?
    @State var running: Task<Void, Never>?
    @State var copied = false
    /// Only the first N gaps (0 = all), for a quick timing.
    @State var limit = 0

    var onDevice: [MLXModel] { TutorScorerPrefs.loadOrder.filter { tutors.isOnDevice($0) } }
    var model: MLXModel? { onDevice.first { $0.rawValue == modelID } ?? onDevice.first }

    var body: some View {
        List {
            Section {
                if onDevice.isEmpty {
                    Text("No German tutor on this phone. Download one under Settings ▸ Model & Downloads.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Tutor", selection: $modelID) {
                        ForEach(onDevice, id: \.rawValue) { Text($0.displayName).tag($0.rawValue) }
                    }
                    Picker("Gaps", selection: $limit) {
                        Text("All").tag(0)
                        Text("First 20").tag(20)
                        Text("First 50").tag(50)
                    }
                    if running != nil {
                        HStack {
                            ProgressView(value: Double(done), total: Double(max(total, 1)))
                            Text("\(done) / \(total)").font(.caption).monospacedDigit()
                        }
                        Button("Stop", role: .destructive) { running?.cancel() }
                    } else {
                        Button("Run \(limit > 0 ? limit : Self.bundledItems().count) gaps") { start() }
                    }
                }
            } footer: {
                Text("Fills every bundled keyed gap with each option and lets the tutor score the sentences, with the English as context. Reference (MLX, desktop): E2B 323 of 331. Loads the tutor if it isn't in memory; a tutor other than your chosen one becomes the chosen one.")
                    .font(.caption2)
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
        }
        .themedListScreen()
        .navigationTitle("Scorer probe")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard modelID.isEmpty else { return }
            let preferred = tutors.readyModel ?? tutors.selected
            modelID = (preferred.flatMap { p in onDevice.first { $0 == p } } ?? onDevice.first)?.rawValue ?? ""
        }
        .onDisappear { running?.cancel() }
    }

    /// The bundled items, in the probe's order (the same three files iOS reads).
    static func bundledItems() -> [ScorerProbeItem] {
        func data(_ name: String) -> Data? {
            Bundle.module.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        }
        return ScorerProbe.items(gapChoice: data("gap_choice_items"), placement: data("placement_grammar"),
                                 exercises: data("grammar_exercises"))
    }

    func start() {
        guard let model else { return }
        var items = Self.bundledItems()
        if limit > 0 { items = Array(items.prefix(limit)) }
        total = items.count
        done = 0
        summary = nil
        copied = false
        let tutors = self.tutors
        running = Task { @MainActor in
            let loadStart = Date()
            if tutors.readyModel != model { await tutors.loadTutor(model) }
            guard tutors.readyModel == model else {
                summary = "Couldn't load \(model.displayName): \(tutors.loadFailure ?? "unknown")"
                running = nil
                return
            }
            let loadSeconds = Date().timeIntervalSince(loadStart)
            tutors.resetScoreTotals()
            var rows: [ScorerProbeRow] = []
            var failures = 0
            let start = Date()
            for (index, item) in items.enumerated() {
                if Task.isCancelled { break }
                do {
                    rows.append(try await ScorerProbe.run(item, scorer: tutors, model: model))
                } catch {
                    failures += 1
                    logger.warning("scorer probe: \(item.id) failed: \(String(describing: error))")
                }
                done = index + 1
            }
            let seconds = Date().timeIntervalSince(start)
            let file = Self.write(rows, model: model)
            var text = ScorerProbe.summary(rows, label: "\(model.rawValue) on \(DeviceInfo.deviceModel) [llama.cpp]")
            text += "\n" + tutors.scoreTimingLine(calls: rows.count)
            text += String(format: "\nload %.1f s · %d rows, %d failed, %.1f s total", loadSeconds, rows.count, failures, seconds)
            if let file { text += "\nrows: files/\(file)" }
            summary = text
            for line in text.split(separator: "\n") { logger.info("scorer probe: \(String(line))") }
            running = nil
        }
    }

    /// The rows as the iOS probe writes them (sorted keys), in the app's files folder.
    static func write(_ rows: [ScorerProbeRow], model: MLXModel) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(rows) else { return nil }
        let name = "scorer-probe-\(model.rawValue).json"
        let folder = TutorStore.modelsDirectory.deletingLastPathComponent()
        do {
            try data.write(to: folder.appendingPathComponent(name))
            return name
        } catch {
            logger.warning("scorer probe: couldn't write \(name): \(String(describing: error))")
            return nil
        }
    }
}
