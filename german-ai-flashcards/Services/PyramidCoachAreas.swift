//
//  PyramidCoachAreas.swift
//  german-ai-flashcards
//
//  The rules behind the Lernpyramide's „Wo du stehst · Where You Stand“ section: one row per
//  skill area, pairing the placement check's chip with the coach's measured verdict, growth areas
//  first. Moved out of PyramidCoachSection.swift so both apps read the same verdicts; each app's
//  view draws the rows and opens a row's route. Foundation only (DieKarteiCore); a row's colour is
//  a name the views map to a `Color`.
//

import Foundation

/// One area row of the section.
struct PyramidCoachArea: Identifiable, Equatable {
    enum Verdict: Equatable {
        case solid, needsWork, watching, unmeasured

        var systemImage: String {
            switch self {
            case .solid:      "checkmark.circle.fill"
            case .needsWork:  "flame.fill"
            case .watching:   "eye"
            case .unmeasured: "circle.dashed"
            }
        }

        /// Growth areas first — that's what the learner came to see.
        var sortRank: Int {
            switch self {
            case .needsWork:  0
            case .watching:   1
            case .unmeasured: 2
            case .solid:      3
            }
        }
    }

    /// Where a tap goes. `.focus` is a grammar focus's own practice (iOS: `GrammarRoute(focus)`).
    enum Route: Equatable {
        case articleGame
        case prepositionHub(verbTrack: Bool)
        case grammarHub
        case focus(GrammarFocus)
        case trickyPairs
        case drillDeck
        case none
    }

    /// The area's icon colour, by name (the views map it).
    enum Tint: String { case blue, purple, orange, indigo, pink }

    let id: String
    let systemImage: String
    let tint: Tint
    let title: String
    let checkChip: String?
    let verdictText: String
    let verdict: Verdict
    let route: Route

    /// What a screen reader says for the row.
    var spokenLabel: String {
        "\(title). \(verdictText)\(checkChip.map { ". \($0)" } ?? "")"
    }
}

enum PyramidCoachAreas {
    /// What the section reads, from either app's stores.
    struct Inputs {
        var grammar: [String: GrammarSkill] = [:]
        /// The applied check (nil: none).
        var placement: PlacementResult? = nil
        /// Words the learner has proven (`PyramidService.learnedWords`).
        var learnedWords = 0
        /// Tricky matching pairs plus tricky article nouns.
        var trickyWords = 0
        /// Tricky article nouns alone.
        var trickyNouns = 0
        var trickyPrepositions = 0
        /// The coach's recurring slips.
        var slips = 0
    }

    /// The structure areas pull these focuses out; everything else is „Strukturen“.
    static let caseFocuses: [GrammarFocus] = [.akkusativ, .dativ, .genitiv,
                                              .praepositionen, .wechselpraepositionen,
                                              .verbenPraepositionen]

    /// Which row reads a grammar focus. `GrammarRoute`'s DEBUG report prints it.
    enum Area { case artikel, faelle, strukturen }

    static func area(for focus: GrammarFocus) -> Area {
        if focus == .artikel { return .artikel }
        return caseFocuses.contains(focus) ? .faelle : .strukturen
    }

    static func hasCheck(_ placement: PlacementResult?) -> Bool {
        guard let placement else { return false }
        return !placement.declaredBeginner
    }

    static func rows(_ inputs: Inputs) -> [PyramidCoachArea] {
        [wortschatzRow(inputs), artikelRow(inputs), faelleRow(inputs), strukturenRow(inputs), ausrutscherRow(inputs)]
            .compactMap { $0 }
            .sorted { $0.verdict.sortRank < $1.verdict.sortRank }
    }

    /// The section's footer.
    static func footer(hasCheck: Bool) -> String {
        hasCheck
            ? "»Check« is your placement snapshot; the rest is what the coach keeps measuring as you practice. Where they disagree, measured wins."
            : "What the coach keeps measuring as you practice. Take the placement check to add a snapshot of what you brought with you."
    }

    // MARK: - The areas

    static func wortschatzRow(_ i: Inputs) -> PyramidCoachArea? {
        let learned = i.learnedWords
        let tricky = i.trickyWords

        let chip: String? = hasCheck(i.placement) ? i.placement.flatMap { p in
            let held = GoetheLevel.allCases.filter { p.vocabKnown($0) > 0 }.map(\.rawValue)
            return held.isEmpty ? nil : "Check \(held.joined(separator: "·"))"
        } : nil

        let verdict: PyramidCoachArea.Verdict
        let text: String
        switch (learned, tricky) {
        case (0, 0):
            guard chip != nil else { return nil }
            verdict = .unmeasured; text = "Not yet measured in the app"
        case (_, 0):
            verdict = .solid; text = "\(learned) words proven"
        case (0, _):
            verdict = .needsWork; text = "\(tricky) tricky right now"
        default:
            verdict = .needsWork; text = "\(learned) words proven · \(tricky) tricky right now"
        }

        return PyramidCoachArea(
            id: "wortschatz", systemImage: "text.book.closed", tint: .blue,
            title: BilingualLabel.text("Wortschatz · Vocabulary"),
            checkChip: chip, verdictText: text, verdict: verdict,
            route: tricky > 0 ? .trickyPairs : .none
        )
    }

    static func artikelRow(_ i: Inputs) -> PyramidCoachArea? {
        let chip = hasCheck(i.placement) ? i.placement.map { "Check \(percent($0.articleAccuracy))" } : nil
        let (verdict, text) = measuredVerdict(
            i.grammar, focuses: [.artikel],
            trickyCount: i.trickyNouns, trickyNoun: "tricky nouns"
        )
        guard chip != nil || verdict != .unmeasured else { return nil }
        return PyramidCoachArea(
            id: "artikel", systemImage: "a.square", tint: .purple,
            title: "Artikel · der, die, das",
            checkChip: chip, verdictText: text, verdict: verdict,
            route: .articleGame
        )
    }

    static func faelleRow(_ i: Inputs) -> PyramidCoachArea? {
        let chip = hasCheck(i.placement) ? i.placement.map { "Check \(percent($0.prepositionAccuracy))" } : nil
        let trickyPreps = i.trickyPrepositions
        let (verdict, measuredText) = measuredVerdict(
            i.grammar, focuses: caseFocuses,
            trickyCount: trickyPreps, trickyNoun: "tricky prepositions"
        )
        guard chip != nil || verdict != .unmeasured else { return nil }
        var text = measuredText

        // The shakiest case opens its own practice (a story, a Schnellrunde, the preposition
        // hub); tricky prepositions alone open the hub; otherwise the Grammatik path.
        let route: PyramidCoachArea.Route
        if let worst = worstShaky(i.grammar, caseFocuses) {
            text = "Needs work: \(worst.germanLabel)" + (trickyPreps > 0 ? " · \(trickyPreps) tricky prepositions" : "")
            route = .focus(worst)
        } else {
            route = trickyPreps > 0 ? .prepositionHub(verbTrack: false) : .grammarHub
        }
        return PyramidCoachArea(
            id: "faelle", systemImage: "arrow.triangle.branch", tint: .orange,
            title: BilingualLabel.text("Fälle & Präpositionen · Cases"),
            checkChip: chip, verdictText: text, verdict: verdict,
            route: route
        )
    }

    static func strukturenRow(_ i: Inputs) -> PyramidCoachArea? {
        let rest = GrammarFocus.allCases.filter { $0 != .artikel && !caseFocuses.contains($0) }
        let measured = rest.compactMap { focus -> (GrammarFocus, GrammarSkill)? in
            i.grammar[focus.rawValue].map { (focus, $0) }
        }
        let worst = measured
            .filter { $0.1.struggle >= GrammarSkill.shakyThreshold }
            .max { $0.1.struggle < $1.1.struggle }

        let chip = hasCheck(i.placement) ? i.placement?.grammarLevel.map { "Check \($0.rawValue) held" } : nil

        let verdict: PyramidCoachArea.Verdict
        let text: String
        var route = PyramidCoachArea.Route.none
        if let worst {
            verdict = .needsWork
            text = "Needs work: \(worst.0.germanLabel)"
            route = .focus(worst.0)
        } else if !measured.isEmpty {
            verdict = .solid
            text = "Measured structures look solid"
        } else {
            guard chip != nil else { return nil }
            verdict = .unmeasured
            text = "Not yet measured in the app"
        }

        return PyramidCoachArea(
            id: "strukturen", systemImage: "checklist", tint: .indigo,
            title: BilingualLabel.text("Strukturen · Grammar structures"),
            checkChip: chip, verdictText: text, verdict: verdict,
            route: route
        )
    }

    static func ausrutscherRow(_ i: Inputs) -> PyramidCoachArea? {
        let slips = i.slips
        guard slips > 0 else { return nil }
        return PyramidCoachArea(
            id: "ausrutscher", systemImage: "bandage", tint: .pink,
            title: BilingualLabel.text("Ausrutscher · Slip-ups"),
            checkChip: nil,
            verdictText: "Watching \(slips) recurring slip\(slips == 1 ? "" : "s")",
            verdict: .watching,
            route: .drillDeck
        )
    }

    // MARK: - Helpers

    /// The shakiest measured focus of a set, if any is shaky.
    static func worstShaky(_ grammar: [String: GrammarSkill], _ focuses: [GrammarFocus]) -> GrammarFocus? {
        focuses
            .compactMap { focus in grammar[focus.rawValue].map { (focus, $0.struggle) } }
            .filter { $0.1 >= GrammarSkill.shakyThreshold }
            .max { $0.1 < $1.1 }?
            .0
    }

    /// The coach's word on a set of grammar focuses: the worst measured one speaks for the area,
    /// unmeasured stays honestly unmeasured, and a tricky-word count rides along either way.
    static func measuredVerdict(
        _ grammar: [String: GrammarSkill], focuses: [GrammarFocus], trickyCount: Int, trickyNoun: String
    ) -> (PyramidCoachArea.Verdict, String) {
        let measured = focuses.compactMap { grammar[$0.rawValue] }
        let trickySuffix = trickyCount > 0 ? " · \(trickyCount) \(trickyNoun)" : ""

        guard !measured.isEmpty else {
            return trickyCount > 0
                ? (.needsWork, "\(trickyCount) \(trickyNoun)")
                : (.unmeasured, "Not yet measured in the app")
        }
        if measured.contains(where: { $0.struggle >= GrammarSkill.shakyThreshold }) {
            return (.needsWork, "The coach says: needs work" + trickySuffix)
        }
        return trickyCount > 0
            ? (.needsWork, "Solid, but \(trickyCount) \(trickyNoun)")
            : (.solid, "The coach says: solid")
    }

    static func percent(_ value: Double) -> String { "\(Int((value * 100).rounded())) %" }
}
