// Android stand-ins for two iOS types the linked Galgenmännchen views name (Android-only file).

import Foundation
import SwiftUI
@testable import DieKarteiCore

/// iOS's `CardImageStore` (Services/CardImageStore.swift) keeps card pictures by deck. Android
/// keeps no card pictures yet (Phase 9, Pictures), so no file is ever there and the Galgenmännchen
/// clue falls back to the English, as iOS does for a card whose picture is gone.
enum CardImageStore {
    static func url(fileName: String, deckID: UUID) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("no-card-images", isDirectory: true)
            .appendingPathComponent(deckID.uuidString, isDirectory: true)
            .appendingPathComponent(fileName)
    }

    static func loadImage(fileName: String, deckID: UUID, maxPixelSize: Int) -> UIImage? { nil }
}

/// iOS's `FigurScene` (FigurSceneView.swift, RealityKit) for its ink: die Figur's charcoal on a
/// light ground, Grundform cream on a dark one, as the flat Galgenmännchen motifs draw it.
enum FigurScene {
    static let defaultTint = Color(light: 0x33383D, dark: 0xECE7DA)
    /// iOS's flat stand-in for the canvas: the rendered still, light and dark (Dein Weg's header).
    static let still = "figur-still"
}
