// Android's stand-in for iOS's `EndingBlocksScene.swift` (RealityKit, Android-only file): the word
// is drawn by the shared `EndingBlocksFlat`, which is what iOS shows under Stills Only and Reduce
// Motion. The Schnellrunde's strip and Bau das Wort's hero use it.

import SwiftUI
@testable import DieKarteiCore

struct EndingBlocksScene: View {
    let state: EndingBlocksState
    /// iOS frames its camera for these forms; the flat drawing needs nothing.
    var framing: [KasusFormParts] = []

    var body: some View {
        EndingBlocksFlat(state: state)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(state.accessibilityLabel)
    }
}

/// The blocks' inks, as iOS's `EndingBlocksInk` (EndingBlocksScene.swift; its stem is
/// `FigurScene.defaultTint`).
enum EndingBlocksInk {
    /// die Figur's ink: charcoal on a light ground, Grundform cream on a dark one.
    static let stem = Color(light: 0x33383D, dark: 0xECE7DA)
    /// An open slot, a wrong pick, and every ending before it lands.
    static let neutral = Color(light: 0xB9BEC6, dark: 0x6E747D)

    static func ending(_ kasus: GrammarCase?) -> Color {
        kasus.map(CasePalette.color) ?? neutral
    }
}
