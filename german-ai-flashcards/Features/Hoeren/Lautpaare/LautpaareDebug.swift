//
//  LautpaareDebug.swift
//  german-ai-flashcards
//
//  Launch arguments for Lautpaare (DEBUG only), reached through `-hoeren.debugOpen`:
//  `lautpaare` (the start screen as it is), `lautpaareSeeded` (twelve rounds seeded first, so the
//  bars, percentages and „Heute“ have something to show; refuses while sync runs),
//  `lautpaareDrill` (a fresh round, full screen), `lautpaareAnswered` (the first item answered
//  wrong), `lautpaareRight` (answered right), `lautpaareMidway` (nine of twenty, the ninth right),
//  `lautpaareFinish` (the finish screen). Add `-hoeren.debugVoices 1` for five named voices (the
//  simulator has one German voice); `-hoeren.lautpaareShown 0` hides the row in Hören.
//

#if DEBUG
import SwiftData
import SwiftUI

@MainActor
enum LautpaareDebug {
    static let seedSource = "lautpaare:debug"

    /// Twelve rounds over the last twelve days: ü / u and i / ü weak, lang / kurz strong, e / ö
    /// never heard. Seeded once (a second launch finds them).
    static func seed(in context: ModelContext) -> String {
        if SyncManager.shared.isRunning { return SyncManager.seedRefusal }
        let source = seedSource
        let existing = (try? context.fetchCount(FetchDescriptor<HoerenRound>(predicate: #Predicate { $0.sourceRaw == source }))) ?? 0
        guard existing == 0 else { return "lautpaare already seeded" }
        let content = LautpaareContent.bundled
        // Share right per contrast.
        let right: [String: Double] = ["lang-kurz": 0.92, "u-ue": 0.6, "o-oe": 0.75, "umlaut-plural": 0.83,
                                       "i-ue": 0.5, "ch-sch": 0.97, "e-er": 0.8]
        var rng = SeededGenerator(seed: 7)
        for day in 0..<12 {
            let date = Calendar.current.date(byAdding: .day, value: -(12 - day), to: Date()) ?? Date()
            let items = LautpaarePlanner.round(content: content, count: 20, rng: &rng)
                .filter { right[$0.contrastID] != nil }
            var round = LautpaareRound(items: items)
            while let item = round.current {
                let p = right[item.contrastID] ?? 0.8
                let ok = Double.random(in: 0..<1, using: &rng) < p
                round.answer(choice: ok ? item.target : 1 - item.target, replays: ok ? 0 : Int.random(in: 0...1, using: &rng),
                             content: content)
                round.advance()
            }
            let r = HoerenRound(kind: .lautpaare, date: date)
            r.sourceRaw = seedSource
            r.askedCount = round.answers.count
            r.correctCount = round.right
            r.firstPassCount = round.firstPass
            r.replayCount = round.replays
            r.durationSeconds = 120
            r.items = round.answers
            context.insert(r)
        }
        try? context.save()
        return "lautpaare seeded 12 rounds"
    }
}

/// The screen a Lautpaare `-hoeren.debugOpen` value names.
struct LautpaareDebugScreen: View {
    let open: HoerenDebugOpen
    let modelManager: MLXModelManager
    @Environment(\.modelContext) private var modelContext
    @State private var seeded: String?

    var body: some View {
        switch open {
        case .lautpaare:
            LautpaareView(modelManager: modelManager)
        case .lautpaareSeeded:
            Group {
                if let seeded, seeded == SyncManager.seedRefusal {
                    Text(seeded)
                } else {
                    LautpaareView(modelManager: modelManager)
                }
            }
            .onAppear {
                guard seeded == nil else { return }
                seeded = LautpaareDebug.seed(in: modelContext)
                print("[hoeren] \(seeded ?? "")")
            }
        default:
            let stage: String? = switch open {
            case .lautpaareAnswered: "answered"
            case .lautpaareRight: "right"
            case .lautpaareMidway: "midway"
            case .lautpaareFinish: "finish"
            default: nil
            }
            DiktatDebugCover {
                LautpaareDrillView(setup: Self.setup(stage: stage))
            }
        }
    }

    /// A fixed round (seed 11) in the device's voices.
    static func setup(stage: String?) -> LautpaareSetup {
        var rng = SeededGenerator(seed: 11)
        var setup = LautpaareSetup.make(content: .bundled, history: [], voices: DiktatDevice.voices(), rng: &rng)
        setup.debugStage = stage
        return setup
    }
}
#endif
