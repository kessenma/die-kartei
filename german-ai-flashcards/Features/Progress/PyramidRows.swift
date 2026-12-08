//
//  PyramidRows.swift
//  german-ai-flashcards
//
//  The Lernpyramide's pieces both apps draw: the 2D glyph, the two-channel fill bar, the Bauhaus
//  icon, the Grammatik-Kern dots, the layer rows, the summary under the scene, the Einstufung
//  section, the coach's area rows and the teasers on Fortschritt and Home. The words come from
//  the core (`PyramidGuide`, `PyramidCoachAreas`); each app's screen gathers the numbers from its
//  own stores. iOS's 3D scene stays in PyramidView.swift; the per-platform bits (where a layer
//  row leads, the icon's image, the check history link) are in PyramidRows+Platform.swift.
//

import SwiftUI

// MARK: - Layer list

/// „Ebenen · Layers“: top of the pyramid first on screen — the peak is what you're working toward.
struct PyramidLayersSection: View {
    let layers: [PyramidLayerState]
    let counts: PyramidGuide.Counts
    /// Where a layer row leads: each layer routes to its own activity.
    let destination: (PyramidLayerID) -> PyramidLayerDestination

    var body: some View {
        let active = PyramidGuide.activeLayer(layers)
        Section {
            // An Array, not the reversed view: SkipUI's ForEach casts its indices to Int.
            ForEach(Array(layers.reversed())) { layer in
                NavigationLink { destination(layer.id) } label: {
                    PyramidLayerRowLabel(layer: layer, isActive: layer.id == active, counts: counts)
                }
                .accessibilityLabel(PyramidGuide.spokenLabel(for: layer))
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Ebenen · Layers")).themedSectionHeader()
        }
        .themedListRow()
    }
}

/// One layer: icon, title (with the done seal or the „Hier weiterbauen“ tag), what it is, where it
/// stands, the tricky count, the Kern's dots, the fill bar and, on the active layer, the next step.
struct PyramidLayerRowLabel: View {
    let layer: PyramidLayerState
    let isActive: Bool
    let counts: PyramidGuide.Counts

    var body: some View {
        HStack(spacing: 12) {
            // The rendered icon stands bare; only the SF fallback keeps a chip, where the
            // active row flips it to solid tint. (An active row with an asset is still
            // unmistakable: the weiterbauen tag and the tinted suggestion line carry it.)
            BauhausIcon(assetName: "pyramid-icon-\(layer.id.rawValue)",
                        fallbackSystemImage: layer.id.systemImage,
                        fallbackTint: isActive ? .white : layer.id.tint,
                        fallbackBackground: isActive ? layer.id.tint : layer.id.tint.opacity(0.14),
                        size: 52)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(layer.id.germanTitle)
                        .themedLabel(.subheadline, size: 15)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    if layer.isComplete {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                            .accessibilityHidden(true)
                    }
                    if isActive {
                        Text("Hier weiterbauen")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(layer.id.tint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(layer.id.tint.opacity(0.14), in: Capsule())
                    }
                }
                Text(layer.id.englishSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(layer.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let tricky = PyramidGuide.trickyCount(for: layer.id, counts), tricky > 0 {
                    Label("\(tricky) tricky right now", decorativeSystemImage: "flame.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                if layer.id == .grammatikKern {
                    CoreStructureDots(grammar: counts.grammar)
                }
                LayerFillBar(earned: layer.earnedFill, blueprint: layer.provisionalFill, tint: layer.id.tint)
                if isActive {
                    Label(PyramidGuide.suggestion(for: layer.id, counts), decorativeSystemImage: "arrow.turn.down.right")
                        .font(.caption)
                        .foregroundStyle(layer.id.tint)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Summary

/// Under the scene: one number, and it only ever means proven. The blueprint (placement credit)
/// deliberately has no percentage here — two percentages of the same pyramid read as a
/// contradiction. It appears as a sentence, and its numbers live in the Einstufung section.
struct PyramidSummaryRow: View {
    let layers: [PyramidLayerState]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("\(PyramidGuide.percent(PyramidService.overallEarnedFill(layers))) gebaut · built",
                      decorativeSystemImage: "pyramid.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(PyramidGuide.completionCaption(layers))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if PyramidGuide.showsBlueprint(layers) {
                Text(verbatim: BilingualLabel.text("Dein Check hat den Bauplan gezeichnet · your check drew the blueprint — build it solid."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

extension PyramidSummaryRow {
    static var header: String { BilingualLabel.text("Deine Pyramide · Your Pyramid") }
    static let footer = "Each layer is built from real skill — prepositions, matured words, understood stories, real conversations. Tap a layer to keep building it."
}

// MARK: - Einstufung

/// The way in and out of the blueprint. Lives on the pyramid because this is where a check
/// visibly does something: the dashed blueprint fill above is the only thing it produces — and
/// this section is where its numbers live, so the header can stay one honest percentage.
struct PyramidPlacementSection: View {
    let placement: PlacementResult?
    let layers: [PyramidLayerState]
    /// The host the check history opens with.
    var host: any PlacementLearner
    let takeCheck: () -> Void

    var body: some View {
        Section {
            Button { takeCheck() } label: {
                HStack(spacing: 12) {
                    BauhausIcon(assetName: "pyramid-icon-bauplan",
                                fallbackSystemImage: "person.crop.circle.badge.questionmark",
                                size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(PyramidGuide.placementTitle(placement))
                            .themedLabel(.subheadline, size: 15)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                        Text(PyramidGuide.placementSubtitle(placement, layers: layers))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            // The history screen owns everything else — taking another check, switching which one
            // applies, reviewing answers, and the (non-destructive) „stop applying“.
            if !PlacementAttemptStore.isEmpty {
                checkHistoryLink
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Einstufung · Placement")).themedSectionHeader()
        } footer: {
            Text("The check draws a blueprint — the dashed outline above — and a blueprint is never counted as built; only studying makes it solid. Every check you take is kept, so you can compare them, switch which blueprint is applied, or put the blueprint away entirely without losing a single brick.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

// MARK: - Coach's areas

/// One „Wo du stehst“ row: the area's icon, its verdict, the check's chip.
struct PyramidCoachAreaLabel: View {
    let area: PyramidCoachArea
    var chevron = false

    @Environment(\.appTheme) var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: area.systemImage)
                .font(.title3)
                .foregroundStyle(area.tint.color)
                .frame(width: 38, height: 38)
                .background(area.tint.color.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(area.title)
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Label(area.verdictText, decorativeSystemImage: area.verdict.systemImage)
                    .font(.caption)
                    .foregroundStyle(area.verdict.tint)
            }
            Spacer(minLength: 8)
            if let chip = area.checkChip {
                Text(chip)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().strokeBorder(ThemeSystemColor.separator, lineWidth: 1))
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(area.spokenLabel)
    }
}

extension PyramidCoachArea.Tint {
    var color: Color {
        switch self {
        case .blue:   .blue
        case .purple: .purple
        case .orange: .orange
        case .indigo: .indigo
        case .pink:   .pink
        }
    }
}

extension PyramidCoachArea.Verdict {
    var tint: Color {
        switch self {
        case .solid:      .green
        case .needsWork:  .orange
        case .watching:   .orange
        case .unmeasured: .secondary
        }
    }
}

extension PyramidCoachAreaLabel {
    static var header: String { BilingualLabel.text("Wo du stehst · Where You Stand") }
}

// MARK: - Teasers

/// Fortschritt's row into the Lernpyramide.
struct PyramidTeaserLabel: View {
    let layers: [PyramidLayerState]

    var body: some View {
        HStack(spacing: 12) {
            PyramidGlyph(layers: layers)
                .frame(width: 44, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: BilingualLabel.text("Lernpyramide · Learning Pyramid"))
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(PyramidGuide.fortschrittCaption(layers))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Fortschritt's row into Gespräche (how well the conversations are held).
struct ConversationQualityTeaserLabel: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.title3)
                .foregroundStyle(PyramidLayerID.spitze.tint)
                .frame(width: 44, height: 38)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: BilingualLabel.text("Gespräche · Conversations"))
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text("How well you're holding them, and what the Spitze asks for")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Home's pyramid row under the level card.
struct PyramidHomeTeaserLabel: View {
    let layers: [PyramidLayerState]

    var body: some View {
        HStack(spacing: 12) {
            PyramidGlyph(layers: layers)
                .frame(width: 38, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: BilingualLabel.text("Deine Pyramide · Your Pyramid"))
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(PyramidGuide.homeCaption(layers))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Bauhaus icon (Blender still, SF Symbol fallback)

/// A rendered Bauhaus icon when its asset has landed in the catalog, the SF Symbol otherwise —
/// the Blender pipeline (`tools/blender/pyramid_icons.py`) can trail the code without ever
/// leaving a hole in the UI. Assets carry their own Any/Dark appearance variants, separately lit.
///
/// The render shows **bare and generous** — the stills carry their own depth and ground shadow,
/// so a tinted chip behind them just muddies the alpha edge. Only the flat SF fallback keeps the
/// chip treatment; without it a bare glyph would leave the row looking unfinished.
struct BauhausIcon: View {
    let assetName: String
    let fallbackSystemImage: String
    var fallbackTint: Color = .secondary
    var fallbackBackground: Color = ThemeSystemColor.tertiaryFill
    var size: CGFloat = 48

    @Environment(\.appTheme) var theme

    var body: some View {
        if let image = Self.assetImage(assetName) {
            image
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            Image(systemName: fallbackSystemImage)
                .font(.title3)
                .foregroundStyle(fallbackTint)
                .frame(width: size * 0.8, height: size * 0.8)
                .background(fallbackBackground,
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Two-channel fill bar

/// The list's rendering of the solid-vs-blueprint distinction: earned fill draws solid in the
/// layer's tint; blueprint fill continues past it as a faint, dash-edged segment. The single
/// solid `ProgressView` this replaces drew the *total* fill, which quietly contradicted the
/// glyph and the 3D scene — the one place the two channels looked like one.
struct LayerFillBar: View {
    let earned: Double
    let blueprint: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let credited = min(1, earned + blueprint)
            ZStack(alignment: .leading) {
                Capsule().fill(ThemeSystemColor.tertiaryFill)
                // The blueprint spans the full credited width; the solid segment covers its
                // proven left edge, so what stays visible is exactly the unproven remainder.
                if blueprint > 0.0001 {
                    Capsule()
                        .fill(tint.opacity(0.16))
                        .overlay(
                            Capsule().strokeBorder(
                                tint.opacity(0.5),
                                style: StrokeStyle(lineWidth: 1, dash: [3, 2.5])
                            )
                        )
                        .frame(width: max(6, width * credited))
                }
                if earned > 0.0001 {
                    Capsule().fill(tint).frame(width: max(4, width * min(1, earned)))
                }
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

// MARK: - 2D glyph (rows, teasers)

/// The pyramid as a flat trapezoid stack — the list-safe rendering, same fill logic as the 3D
/// scene: ghost layers read as empty outline, partial layers carry their tint at low strength,
/// complete layers are solid.
struct PyramidGlyph: View {
    let layers: [PyramidLayerState]

    var body: some View {
        Canvas { context, size in
            let count = layers.count
            guard count > 0 else { return }
            let gap: CGFloat = max(1, size.height * 0.02)
            let layerHeight = (size.height - gap * CGFloat(count - 1)) / CGFloat(count)

            // Draw top → bottom; the top slice is the narrowest.
            for (row, layer) in layers.reversed().enumerated() {
                let k = CGFloat(row)
                let topFraction = 0.14 + 0.72 * (k / CGFloat(count))
                let bottomFraction = 0.14 + 0.72 * ((k + 1) / CGFloat(count))
                let y = k * (layerHeight + gap)

                var path = Path()
                path.move(to: CGPoint(x: size.width * (1 - topFraction) / 2, y: y))
                path.addLine(to: CGPoint(x: size.width * (1 + topFraction) / 2, y: y))
                path.addLine(to: CGPoint(x: size.width * (1 + bottomFraction) / 2, y: y + layerHeight))
                path.addLine(to: CGPoint(x: size.width * (1 - bottomFraction) / 2, y: y + layerHeight))
                path.closeSubpath()

                // Solid = proven. A dashed outline marks a layer standing partly on an estimate,
                // so the glyph carries the same earned/estimated distinction as the full screen.
                let color: Color = layer.earnedFill > 0
                    ? layer.id.tint.opacity(layer.isComplete ? 1 : 0.3 + 0.45 * layer.earnedFill)
                    : ThemeSystemColor.emptyLayer
                context.fill(path, with: .color(color))

                if layer.hasEstimate {
                    context.stroke(
                        path,
                        with: .color(layer.id.tint.opacity(0.6)),
                        style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2])
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Core-structure dots (Grammatik-Kern layer row)

/// The Grammatik-Kern layer's four structures as compact state chips: green = the coach rates it
/// solid, flame = shaky, dashed hollow = not yet measured.
struct CoreStructureDots: View {
    let grammar: [String: GrammarSkill]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(PyramidService.coreGrammar) { focus in
                let state = state(for: focus)
                HStack(spacing: 3) {
                    Image(systemName: state.systemImage)
                        .font(.system(size: 8))
                        .foregroundStyle(state.tint)
                        .accessibilityHidden(true)
                    Text(abbreviation(for: focus))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    enum DotState {
        case solid, shaky, unmeasured

        var systemImage: String {
            switch self {
            case .solid:      "circle.fill"
            case .shaky:      "flame.fill"
            case .unmeasured: "circle.dashed"
            }
        }

        var tint: Color {
            switch self {
            case .solid:      .green
            case .shaky:      .orange
            case .unmeasured: .secondary
            }
        }

        var label: String {
            switch self {
            case .solid:      "solid"
            case .shaky:      "needs work"
            case .unmeasured: "not yet measured"
            }
        }
    }

    func state(for focus: GrammarFocus) -> DotState {
        guard let skill = grammar[focus.rawValue] else { return .unmeasured }
        return skill.struggle >= GrammarSkill.shakyThreshold ? .shaky : .solid
    }

    func abbreviation(for focus: GrammarFocus) -> String {
        String(focus.germanLabel.prefix(4))
    }

    var accessibilitySummary: String {
        PyramidService.coreGrammar
            .map { "\($0.germanLabel): \(state(for: $0).label)" }
            .joined(separator: ", ")
    }
}

// MARK: - Previews

#if !os(Android)
#Preview("Glyph") {
    let layers = PyramidService.layers(from: PyramidSnapshot(
        masteredPrepositions: 20, corePrepositions: 28,
        learnedA1Words: 130, a1WordGoal: 585,
        a1StoriesPassed: 3,
        solidCoreGrammar: 2, coreGrammarCount: 4,
        learnedA2Words: 40, a2WordGoal: 200, a2StoriesPassed: 1,
        conversations: 7, conversationGoal: 20
    ))
    PyramidGlyph(layers: layers)
        .frame(width: 120, height: 100)
        .padding()
}

/// A learner who placed at B1 on day one: vocabulary and grammar credited as estimate (ghost),
/// stories and conversation still untouched — the shape that proves placement can't buy the peak.
#Preview("Glyph · placed, nothing proven") {
    let layers = PyramidService.layers(from: PyramidSnapshot(
        masteredPrepositions: 0, estimatedPrepositions: 24, corePrepositions: 28,
        learnedA1Words: 0, estimatedA1Words: 520, a1WordGoal: 585,
        a1StoriesPassed: 0,
        solidCoreGrammar: 0, estimatedCoreGrammar: 3, coreGrammarCount: 4,
        learnedA2Words: 0, estimatedA2Words: 120, a2WordGoal: 200, a2StoriesPassed: 0,
        conversations: 0, conversationGoal: 20
    ))
    PyramidGlyph(layers: layers)
        .frame(width: 120, height: 100)
        .padding()
}
#endif
