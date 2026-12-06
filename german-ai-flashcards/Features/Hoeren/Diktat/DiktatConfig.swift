//
//  DiktatConfig.swift
//  german-ai-flashcards
//
//  One Diktat round as the setup built it, and a course the setup can offer as its source.
//  Foundation only, shared with Android.
//

import Foundation

struct DiktatConfig: Identifiable, Hashable {
    let id = UUID()
    var level: CEFRLevel
    var playback: HoerenPlayback
    var sentences: [DiktatSentence]
    /// "vocab,perfekt,kasus" or "course:<id>".
    var sourceRaw: String
    /// Written as a table (iPad, Diktat ▸ Wörter: `DiktatTableView`); else one item at a time.
    var table = false
}

/// A Deutschkurs course in Diktat's setup: its name and how many sentences it has at the level.
struct DiktatCourseChoice: Identifiable, Hashable {
    let id: UUID
    var name: String
    var sentenceCount: Int

    /// Below this a course cannot fill a round, and the picker says why.
    static let minimum = 5
}
