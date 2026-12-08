//
//  PyramidGuide.swift
//  german-ai-flashcards
//
//  The Lernpyramide screen's words, from its numbers: the completion caption, the one concrete
//  next step for the layer being built, the tricky counts a layer row shows, the placement row's
//  title and subtitle, the teasers' captions and what a screen reader says for a layer. Moved out
//  of PyramidView.swift, FortschrittView.swift and LevelCardSection.swift so both apps say the
//  same; Foundation only (DieKarteiCore).
//

import Foundation

enum PyramidGuide {
    /// The counts the layer rows read, from either app's stores.
    struct Counts {
        var trickyPrepositions = 0
        var trickyNouns = 0
        var trickyPairs = 0
        /// Cards due for review now.
        var dueCards = 0
        var grammar: [String: GrammarSkill] = [:]
    }

    static func percent(_ value: Double) -> String { "\(Int((value * 100).rounded())) %" }

    /// The lowest unfinished layer — the same rule the 3D scene's breathing slab follows, so the
    /// list and the canvas always point at the same „build here next“.
    static func activeLayer(_ layers: [PyramidLayerState]) -> PyramidLayerID? {
        layers.first(where: { !$0.isComplete })?.id
    }

    /// A friendly sense of where the build stands — German flavor, English gloss.
    static func completionCaption(_ layers: [PyramidLayerState]) -> String {
        let done = layers.filter(\.isComplete).count
        if done == layers.count { return BilingualLabel.text("Vollendet! · Complete — stark!") }
        if done > 0 { return "\(done) of \(layers.count) layers complete" }
        return BilingualLabel.text("Der Grundstein ist gelegt · The foundation stone is laid")
    }

    /// Whether the placement estimate shows on the pyramid at all (the blueprint sentence).
    static func showsBlueprint(_ layers: [PyramidLayerState]) -> Bool {
        PyramidService.overallFill(layers) > PyramidService.overallEarnedFill(layers) + 0.005
    }

    /// Tricky-item counts where a layer has a live „keeps being missed“ list. Word tricky lists
    /// aren't level-tagged, so they surface on the vocabulary home layer (A1) only — showing the
    /// same number on A2 too would double-report it.
    static func trickyCount(for id: PyramidLayerID, _ counts: Counts) -> Int? {
        switch id {
        case .fundament:    counts.trickyPrepositions
        case .wortschatzA1: counts.trickyNouns + counts.trickyPairs
        default:            nil
        }
    }

    /// The one concrete next thing for the active layer — the reason to tap, ahead of the row's
    /// existing destination. Concrete where the data is cheap, honest-generic where it isn't.
    static func suggestion(for id: PyramidLayerID, _ counts: Counts) -> String {
        switch id {
        case .fundament:
            let tricky = counts.trickyPrepositions
            return tricky > 0 ? "Next: drill the cases — \(tricky) tricky" : "Next: a Kasus round"
        case .wortschatzA1:
            let due = counts.dueCards
            return due > 0 ? "Next: review \(due) due cards" : "Next: learn new A1 words"
        case .geschichtenA1:
            return "Next: read one more A1 story"
        case .grammatikKern:
            let weakest = PyramidService.coreGrammar
                .compactMap { focus in counts.grammar[focus.rawValue].map { (focus, $0.struggle) } }
                .filter { $0.1 >= GrammarSkill.shakyThreshold }
                .max { $0.1 < $1.1 }
            if let weakest { return "Next: drill \(weakest.0.germanLabel)" }
            return "Next: drill Akkusativ & Dativ"
        case .vertiefungA2:
            return "Next: A2 words · A2 stories"
        case .spitze:
            return "Next: hold a conversation"
        }
    }

    static func spokenLabel(for layer: PyramidLayerState) -> String {
        let earned = "\(Int((layer.earnedFill * 100).rounded())) percent built"
        guard layer.hasEstimate else { return "\(layer.id.germanTitle), \(earned)" }
        return "\(layer.id.germanTitle), \(earned), \(Int((layer.provisionalFill * 100).rounded())) percent on the blueprint"
    }

    // MARK: - Placement row

    static func placementTitle(_ placement: PlacementResult?) -> String {
        guard let placement else { return "Already know some German?" }
        if placement.declaredBeginner { return "Starting from zero" }
        return "Placed at \(placement.estimatedLevel.rawValue)"
    }

    static func placementSubtitle(_ placement: PlacementResult?, layers: [PyramidLayerState]) -> String {
        guard let placement else {
            return "Take a three-minute check to draft a blueprint of what you already know."
        }
        if placement.declaredBeginner {
            return "No blueprint — you're building from scratch. Take the check any time."
        }
        let when = placement.takenAt.formatted(date: .abbreviated, time: .omitted)
        // This is where the blueprint's number lives — beside its explanation, not in the header.
        let blueprint = PyramidService.overallFill(layers) - PyramidService.overallEarnedFill(layers)
        guard blueprint > 0.005 else {
            return "Checked \(when) — the blueprint is fully built over. Retake it to re-measure."
        }
        return "Checked \(when) · the blueprint covers about \(percent(blueprint)) of the pyramid. Retake any time — it redraws."
    }

    static func reviewLabel(checks: Int) -> String {
        checks > 1 ? "See what you missed · \(checks) checks" : "See what you missed"
    }

    // MARK: - Teasers

    /// Fortschritt's teaser line: „N% built — k of 6 layers“, and a note when a blueprint applies.
    static func fortschrittCaption(_ layers: [PyramidLayerState]) -> String {
        let fill = PyramidService.overallEarnedFill(layers)
        let estimated = PyramidService.overallFill(layers) - fill
        return "\(Int((fill * 100).rounded()))% built — \(layers.filter(\.isComplete).count) of \(layers.count) layers"
            + (estimated > 0.005 ? " · blueprint applied" : "")
    }

    /// Home's teaser line. „Built“ always means proven; an estimate is reported beside it, never
    /// folded into it — the teaser must not quietly inflate the headline.
    static func homeCaption(_ layers: [PyramidLayerState]) -> String {
        let earned = PyramidService.overallEarnedFill(layers)
        let total = PyramidService.overallFill(layers)
        let built = "\(Int((earned * 100).rounded()))% built"
        guard total > earned + 0.005 else { return built }
        return "\(built) · blueprint from your check"
    }
}
