//
//  PlacementQuizStages+Platform.swift
//  german-ai-flashcards
//
//  The placement stages' iOS-only parts: die Figur and the level climb (RealityKit), the Bauplan
//  card (the Lernpyramide), and the copy that names them. The Android app has its own file of this
//  name; the stages themselves (`PlacementQuizStages.swift`) are shared.
//

import SwiftUI

extension PlacementIntroStage {
    static var purposeText: String {
        "About three minutes of quick questions. It decides how much of your Lernpyramide is already standing, and sets the level for stories and conversations."
    }
    static var retakeText: String { "Retake it any time from the Lernpyramide." }
    static var blueprintText: String? {
        "What you already know becomes the pyramid's blueprint — a dashed outline that fills in solid once you prove it here."
    }

    /// die Figur builds herself out of six parts that fall in from off-frame. This is the first
    /// screen a new learner sees, and the assembly says the thing the copy underneath says: you
    /// are not starting from an empty screen, you are starting from pieces that are about to add
    /// up to something. It replaces a static `pyramid` glyph — the pyramid is already the subject
    /// of the two paragraphs below it, and saying it twice bought nothing.
    ///
    /// Tapping replays it. That is the whole interaction budget of a stage whose real job is to
    /// be read, and it is nearly free: `restartToken` re-runs the baked clip without tearing down
    /// the RealityKit surface.
    var hasReplayableAssembly: Bool {
        !reduceMotion && !LightweightGraphics.isActive
    }

    var figurHero: some View {
        FigurSceneView(
            // Motion *is* the content here, so with it switched off we show the finished figure
            // rather than a canvas that plays a clip nobody asked to see. Same trade the
            // preposition canvas makes, and the rest pose is an asset we already ship.
            asset: reduceMotion ? FigurScene.ruhe : FigurScene.aufbau,
            restartToken: figurReplay,
            distance: 5.6,
            // This canvas loads while the sheet is still sliding up, and the opening beat is both
            // legs inside the first second. Waiting out the slide costs nothing and buys the
            // whole assembly.
            settleDelay: .milliseconds(350)
        )
        .frame(height: 200)
        .contentShape(Rectangle())
        .onTapGesture { figurReplay += 1 }
        .accessibilityElement()
        .accessibilityLabel("Die Figur")
        // Only promise a replay where one can actually happen. On a device drawing stills there
        // is no clip to restart, and Reduce Motion asked for none.
        .accessibilityHint(hasReplayableAssembly ? "Double tap to replay the assembly" : "")
    }
}

extension PlacementDeclareStage {
    /// She climbs to the step that's chosen.
    var climbScene: some View {
        LevelClimbScene(selection: level)
            .frame(height: 190)
    }
}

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
                    Text("Dein Bauplan · Your blueprint")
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
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(16)))
    }

    /// The pyramid as this result alone would outline it — the same credit math the real screen
    /// runs, fed empty stats: no earned fill, no refuted items, just the fresh blueprint.
    var blueprintPreview: [PyramidLayerState] {
        PyramidService.layers(from: PyramidService.snapshot(
            prepositionStats: [], cards: [], storyAttempts: [], profile: nil,
            studyDays: [], articleStats: [], matchingStats: [],
            placement: result, conversations: []
        ))
    }
}

/// The check's copy that names iOS's rooms (stories, the Lernpyramide). The Android app has its
/// own `PlacementCopy` in its file of this name.
enum PlacementCopy {
    static var reassurance: String {
        "Nothing is locked in. Change it any time in Settings ▸ Your Level, or pick a different level inside any single story or conversation as you go."
    }
    static var declareSubtitle: String { "This sets how hard the German is in stories and conversations." }
    static func declared(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). Stories and conversations start here from now on."
    }
    static var beginnerResult: String {
        "Nothing assumed. Stories and conversations start at A1, and every layer of your pyramid fills from real work. You can change the level any time in Settings ▸ Your Level."
    }
    static func result(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). Stories and conversations now start here, and you can change that any time in Settings ▸ Your Level."
    }
    static var noTeacher: String {
        "Stories and conversation practice need one. You'll find it in "
            + "Settings ▸ Model & Downloads, any time."
    }
    static func tutorReady(_ model: MLXModel) -> String {
        "\(model.rawValue) is ready. Stories and conversations now run on it."
    }
    static func estimateNote(_ level: CEFRLevel) -> String {
        "\(level.englishLabel). This estimate only ever outlined the Lernpyramide — it was never counted as built."
    }
}
