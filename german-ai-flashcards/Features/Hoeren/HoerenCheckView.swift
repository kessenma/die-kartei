//
//  HoerenCheckView.swift
//  german-ai-flashcards
//
//  Hör-Check (roadmap item 11): a short, fixed listening check Today offers every four weeks, so
//  the Hören stats can show how the ear moves over time. Eight numbers in sentences and three
//  dictated sentences at the learner's level, single pass. Its rounds are ordinary Hören rounds
//  tagged "check:" in `sourceRaw`; nothing here writes the learner's level or the pyramid.
//
//  The roadmap names DLI's Online Diagnostic Assessment as the model. Its site could not be reached
//  (2026-11-20), so this cites nothing from it and claims no level: the stats show the numbers.
//
//  The rules (`HoerenCheck`) are HoerenCheck.swift. Shared with the Android app (linked into
//  DieKarteiAndroid/Sources/DieKartei/SharedViews): the level comes from any `GermanLevelAnchor`
//  (iOS: `MLXModelManager`; Android: `LearnerSettings`).
//

import SwiftUI

struct HoerenCheckView: View {
    let modelManager: any GermanLevelAnchor

    @State var zahlen: ZahlenConfig?
    @State var diktat: DiktatConfig?

    private var level: CEFRLevel { HoerenCheck.level(modelManager.germanLevel) }

    var body: some View {
        List {
            Section {
                Text("Two short parts at \(level.rawValue), each heard once. The results go into Hören ▸ Statistik next to your earlier checks, so you can see your ear change.")
                    .font(.callout)
            }
            .themedListRow()
            Section {
                Button {
                    var rng = SystemRandomNumberGenerator()
                    let kinds = HoerenNumberKind.kinds(for: level)
                    zahlen = ZahlenConfig(level: level, kinds: kinds, mode: .carrier, playback: .singlePass,
                                          items: HoerenNumberGenerator.round(kinds: kinds, level: level, mode: .carrier, count: 8, rng: &rng),
                                          tag: HoerenCheck.tag)
                } label: {
                    Label("1 · Zahlen: eight numbers in sentences", decorativeSystemImage: "number.circle")
                }
                Button {
                    var rng = SystemRandomNumberGenerator()
                    let sources: Set<DiktatSourceKind> = [.vocab, .perfekt, .kasus]
                    diktat = DiktatConfig(level: level, playback: .singlePass,
                                          sentences: DiktatSentenceBank.round(level: level, sources: sources, count: 3, rng: &rng),
                                          sourceRaw: HoerenCheck.tag + ":" + sources.map(\.rawValue).sorted().joined(separator: ","))
                } label: {
                    Label("2 · Diktat: three sentences", decorativeSystemImage: "text.cursor")
                }
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle("Hör-Check")
        // Keyed per round: Skip keeps a cover's @State between presentations.
        .fullScreenCover(item: $zahlen) { config in
            NavigationStack { ZahlenDiktatView(config: config).id(config.id) }
        }
        .fullScreenCover(item: $diktat) { config in
            NavigationStack { DiktatView(config: config).id(config.id) }
        }
    }
}
