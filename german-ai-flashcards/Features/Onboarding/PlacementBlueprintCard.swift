//
//  PlacementBlueprintCard.swift
//  german-ai-flashcards
//
//  The placement result's Bauplan card: the blueprint this check just drew on the Lernpyramide,
//  in the pyramid's own glyph, with the vocabulary it credited. Both apps show it (PyramidRows.swift
//  has the glyph); the empty stats are the core's record types, which mean the same on either side.
//

import SwiftUI

extension PlacementResultStage {
    var blueprintCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The quiz's payoff, visible the moment it's earned: the blueprint this
            // check just drew, rendered with the same glyph the pyramid uses. Built
            // from the result alone (empty stats), so it shows pure blueprint — the
            // real pyramid folds it into any earned progress the moment this closes.
            HStack(spacing: 14) {
                PyramidGlyph(layers: blueprintPreview)
                    .frame(width: 64, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: BilingualLabel.text("Dein Bauplan · Your blueprint"))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("The dashed outline this check drew on your Lernpyramide.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ForEach(GoetheLevel.allCases) { level in
                let known = result.vocabKnown(level)
                if known > 0.01 {
                    HStack {
                        Text("\(level.rawValue) vocabulary")
                            .font(.subheadline)
                        Spacer()
                        Text("\(Int((known * 100).rounded()))%")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if result.estimatedLevel == .b2 {
                Text("B2 comes from your grammar. Vocabulary credit tops out at the B1 list — the bundled word lists end there.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("A blueprint is drawn, not built: it stays a dashed outline until you prove it here, and building is what makes it solid. Stories and conversations are never on the blueprint.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(ThemeSystemColor.materialCard, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(16)))
    }

    /// The pyramid as this result alone would outline it — the same credit math the real screen
    /// runs, fed empty stats: no earned fill, no refuted items, just the fresh blueprint.
    var blueprintPreview: [PyramidLayerState] {
        PyramidService.layers(from: PyramidService.snapshot(
            prepositionStats: [PrepositionStatRecord](), cards: [CardRecord](),
            storyAttempts: [StoryQuizAttemptRecord](), grammar: [:], conversationsLogged: 0,
            articleStats: [ArticleWordStatRecord](), matchingStats: [MatchingPairStatRecord](),
            placement: result, conversationSummaries: []
        ))
    }
}
