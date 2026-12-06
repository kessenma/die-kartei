//
//  JournalEntry.swift
//  german-ai-flashcards
//
//  One piece of the learner's own writing in the Schreiben room: a dated Tagebuch page (any
//  language, kept over time) or an Aufsatz written to a prompt. The text is the entry; the
//  handwriting, when there is any, is a file beside it (`JournalInkStore`), and the tutor's check
//  and the coach hand-off are recorded on the row so they survive a relaunch and a sync.
//
//  The prompt an essay was written to is frozen on the entry: the bank can change under it and
//  the essay still reads against the question it answered. The level is copied from the
//  learner's declared level when the entry is made and never written back.
//
//  Every property is defaulted so the entity is an additive migration (the app's container
//  deletes the store when a migration fails). See docs/SCHREIBEN.md.
//

import Foundation
import SwiftData

// The kinds, the prompt source and the stored check are in JournalTypes.swift; what the
// fields mean (kind, level, display title, word count, staleness) is `JournalEntryFacts`, which
// Android's journal record adopts too.

// MARK: - The entry

@Model
final class JournalEntry {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    /// Bumped on every save of the text, the ink, the check or the hand-off. Orders the hub.
    var updatedAt: Date = Date()
    /// The day the entry belongs to, local midnight, so "today's entry" is an equality. Travels
    /// as a calendar date, like a class entry's day.
    var day: Date = Calendar.current.startOfDay(for: Date())
    /// `JournalKind` raw value.
    var kindRaw: String = JournalKind.tagebuch.rawValue
    var title: String = ""
    /// The writing itself: typed, or read from the handwriting and confirmed. The check reads
    /// this and nothing else.
    var text: String = ""
    /// `CEFRLevel` raw value, copied from the learner's declared level when the entry is made.
    var levelRaw: String = CEFRLevel.a2.rawValue

    // MARK: Prompt (essays), frozen

    var promptID: String? = nil
    var promptDE: String? = nil
    var promptEN: String? = nil
    /// `JournalPromptSource` raw value.
    var promptSourceRaw: String? = nil
    /// `GrammarFocus` raw value the prompt was written to practise, if any.
    var promptFocusRaw: String? = nil
    var targetMin: Int = 0
    var targetMax: Int = 0

    // MARK: Ink (bytes on disk, never here)

    /// 0 for an entry never written on with the Pencil; else the page's height in points on a
    /// 768-point-wide page. Grows when the learner asks for more room.
    var inkHeight: Int = 0
    /// On the row so a list never has to open the ink file.
    var inkStrokeCount: Int = 0
    /// `PencilPaperStyle` raw value of the paper under the ink.
    var inkPaperRaw: String = "white"
    /// When the handwriting was last read and the transcript confirmed into `text`.
    var transcriptConfirmedAt: Date? = nil

    // MARK: Check

    /// Encoded `WritingCheck`.
    var checkData: Data? = nil
    var checkedAt: Date? = nil
    var checkedModelID: String? = nil
    /// A short hash of the text the check was made on; a mismatch means the check is stale.
    var checkedTextHash: String? = nil

    // MARK: Coach

    /// The last time this entry's slips, words and notes were handed to the coach. Nothing is
    /// sent twice: the hand-off only offers what is newer than this.
    var sharedWithCoachAt: Date? = nil
    /// Encoded `[JournalLookup]`.
    var lookupsData: Data? = nil
    /// Words already credited to the study day, so a reopened entry credits only what was added.
    var creditedWords: Int = 0

    init(kind: JournalKind = .tagebuch, day: Date = .now, level: CEFRLevel = .a2) {
        self.id = UUID()
        let now = Date()
        self.createdAt = now
        self.updatedAt = now
        self.day = Calendar.current.startOfDay(for: day)
        self.kindRaw = kind.rawValue
        self.levelRaw = level.rawValue
    }

    // MARK: Derived (the rest is `JournalEntryFacts`)

    var promptSource: JournalPromptSource? {
        get { promptSourceRaw.flatMap(JournalPromptSource.init(rawValue:)) }
        set { promptSourceRaw = newValue?.rawValue }
    }

    var promptFocus: GrammarFocus? {
        get { promptFocusRaw.flatMap(GrammarFocus.init(rawValue:)) }
        set { promptFocusRaw = newValue?.rawValue }
    }

    // MARK: Check

    var check: WritingCheck? {
        get {
            guard let checkData else { return nil }
            return try? JSONDecoder().decode(WritingCheck.self, from: checkData)
        }
        set {
            checkData = newValue.flatMap { try? JSONEncoder().encode($0) }
        }
    }

    var hasCheck: Bool { checkData != nil }

    // MARK: Lookups

    var lookups: [JournalLookup] {
        get {
            guard let lookupsData else { return [] }
            return (try? JSONDecoder().decode([JournalLookup].self, from: lookupsData)) ?? []
        }
        set {
            lookupsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }

    func touch() { updatedAt = .now }
}

extension JournalEntry: JournalEntryFacts {}
