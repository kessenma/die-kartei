//
//  ScorerProbeView.swift
//  german-ai-flashcards
//
//  Settings ▸ Developer ▸ Scorer probe, and the Mac's `-scorer.debugProbe <out.json>` launch
//  argument: the 331 bundled keyed gaps through the app's own scorer (`ScorerProbe`,
//  `MLXGenerationService.scoreCandidates`), to compare with the Python probe
//  (docs/on-device-ai/probes/scorer_probe.py; E2B with the English: 323 of 331, 67 ms a gap on the
//  Mac mini) and to measure a phone. docs/ON_DEVICE_AI.md ▸ 1.
//

import SwiftUI

@MainActor
enum ScorerProbeRunner {

    /// The bundled items, in the Python probe's order.
    static func bundledItems() -> [ScorerProbeItem] {
        func data(_ name: String) -> Data? { AppResources.url(name, "json").flatMap { try? Data(contentsOf: $0) } }
        return ScorerProbe.items(gapChoice: data("gap_choice_items"), placement: data("placement_grammar"),
                                 exercises: data("grammar_exercises"))
    }

    /// Scores every item; stops early when the task is cancelled. A failing item is skipped and
    /// counted in `failures`.
    static func run(_ items: [ScorerProbeItem], scorer: any TutorScoring, model: MLXModel,
                    progress: (Int) -> Void = { _ in }) async -> (rows: [ScorerProbeRow], failures: Int) {
        var rows: [ScorerProbeRow] = []
        var failures = 0
        for (index, item) in items.enumerated() {
            if Task.isCancelled { break }
            do {
                rows.append(try await ScorerProbe.run(item, scorer: scorer, model: model))
            } catch {
                failures += 1
            }
            progress(index + 1)
        }
        return (rows, failures)
    }

    static func json(_ rows: [ScorerProbeRow]) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(rows)
    }

    /// The model a probe argument names (`e2b`, `e4b`, `granite2b`, `granite3b`), E2B by default.
    static func model(named name: String?) -> MLXModel {
        switch name?.lowercased() {
        case "e4b": .gemma4_E4B_german
        case "granite2b", "g2b": .granite2B_german
        case "granite3b", "g3b": .granite41_3B_german
        default: .gemma4_E2B_german
        }
    }

    #if DEBUG
    /// `-scorer.debugProbe <out.json>` (Mac): loads the tutor (`-scorer.debugProbeModel e2b|e4b|
    /// granite2b|granite3b`, default E2B) from the Hugging Face cache, scores the gaps
    /// (`-scorer.debugProbeLimit N` for the first N), writes the rows as JSON, prints the summary
    /// and, with `-scorer.debugProbeQuit 1`, quits.
    static func runFromLaunchArguments(mlxService: MLXGenerationService) async {
        let defaults = UserDefaults.standard
        guard let path = defaults.string(forKey: "scorer.debugProbe"), !path.isEmpty else { return }
        let model = model(named: defaults.string(forKey: "scorer.debugProbeModel"))
        print("[scorer probe] \(model.rawValue): cached \(model.isDownloaded) at \(HubCacheLocation.repoDirectory(repoID: model.repoID).path)")
        let loadStart = Date()
        await mlxService.loadModel(model)
        guard mlxService.loadedModel == model else {
            print("[scorer probe] could not load \(model.rawValue): \(mlxService.loadError ?? "unknown")")
            return
        }
        print("[scorer probe] loaded in \(String(format: "%.1f", Date().timeIntervalSince(loadStart))) s")
        var items = bundledItems()
        let limit = defaults.integer(forKey: "scorer.debugProbeLimit")
        if limit > 0 { items = Array(items.prefix(limit)) }
        let start = Date()
        ScorerTiming.reset()
        let result = await run(items, scorer: mlxService, model: model) { done in
            if done % 50 == 0 { print("[scorer probe] \(done)/\(items.count)") }
        }
        let seconds = Date().timeIntervalSince(start)
        if let data = json(result.rows) {
            try? data.write(to: URL(fileURLWithPath: (path as NSString).expandingTildeInPath))
        }
        print(ScorerProbe.summary(result.rows, label: "\(model.rawValue) [Swift, en]"))
        print("[scorer probe] timing: \(ScorerTiming.line)")
        print("[scorer probe] \(result.rows.count) rows, \(result.failures) failed, \(String(format: "%.1f", seconds)) s total → \(path)")
        if defaults.bool(forKey: "scorer.debugProbeQuit") { exit(0) }
    }
    #endif
}

/// Settings ▸ Developer ▸ Scorer probe: the same run on this device, with its summary to copy.
struct ScorerProbeView: View {
    let mlxService: MLXGenerationService

    @State private var model: MLXModel = .gemma4_E2B_german
    @State private var done = 0
    @State private var total = 0
    @State private var summary: String?
    @State private var running: Task<Void, Never>?
    @State private var copied = false

    private var tutors: [MLXModel] { TutorScorerPrefs.loadOrder.filter { $0.isDownloaded } }

    var body: some View {
        List {
            Section {
                if tutors.isEmpty {
                    Text("No German tutor on this device. Download one under Settings ▸ Model & Downloads.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Picker("Tutor", selection: $model) {
                        ForEach(tutors) { Text($0.displayName).tag($0) }
                    }
                    if let running, !running.isCancelled {
                        HStack {
                            ProgressView(value: Double(done), total: Double(max(total, 1)))
                            Text("\(done) / \(total)").font(.caption.monospacedDigit())
                        }
                        Button("Stop", role: .destructive) { running.cancel() }
                    } else {
                        Button("Run \(ScorerProbeRunner.bundledItems().count) gaps") { start() }
                    }
                }
            } footer: {
                Text("Fills every bundled keyed gap with each option and lets the tutor score the sentences, with the English as context. Python on the Mac: E2B 323 of 331, 67 ms a gap. Loads the tutor if it isn't in memory.")
                    .font(.caption2)
            }
            if let summary {
                Section {
                    Text(summary)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                    Button(copied ? "Kopiert · Copied" : "Copy") {
                        UIPasteboard.general.string = summary
                        copied = true
                    }
                }
            }
        }
        .navigationTitle("Scorer probe")
        .onAppear {
            if let loaded = mlxService.loadedModel, tutors.contains(loaded) { model = loaded }
            else if let first = tutors.first { model = first }
        }
        .onDisappear { running?.cancel() }
    }

    private func start() {
        let items = ScorerProbeRunner.bundledItems()
        total = items.count
        done = 0
        summary = nil
        copied = false
        let model = model
        running = Task { @MainActor in
            if mlxService.loadedModel != model { await mlxService.loadModel(model) }
            guard mlxService.loadedModel == model else {
                summary = "Couldn't load \(model.displayName): \(mlxService.loadError ?? "unknown")"
                running = nil
                return
            }
            ScorerTiming.reset()
            let result = await ScorerProbeRunner.run(items, scorer: mlxService, model: model) { done = $0 }
            summary = ScorerProbe.summary(result.rows, label: "\(model.rawValue) on \(ThisDevice.name)")
                + "\n" + ScorerTiming.line
                + (result.failures > 0 ? "\n\(result.failures) items failed (tutor busy?)" : "")
            running = nil
        }
    }
}
