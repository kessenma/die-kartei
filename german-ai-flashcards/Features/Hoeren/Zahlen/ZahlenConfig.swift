//
//  ZahlenConfig.swift
//  german-ai-flashcards
//
//  One Zahlen-Diktat round as the setup built it. Foundation only, shared with Android.
//

import Foundation

struct ZahlenConfig: Identifiable, Hashable {
    let id = UUID()
    var level: CEFRLevel
    var kinds: [HoerenNumberKind]
    var mode: HoerenNumberMode
    var playback: HoerenPlayback
    var items: [HoerenNumberItem]
    /// "check" for the Hör-Check (roadmap item 11): stored as the round's source prefix.
    var tag: String? = nil
}
