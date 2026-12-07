//
//  Song.swift
//  german-ai-flashcards
//
//  A German song the learner reads along with (docs/SONGS.md): its lyrics, line by line, with
//  what the learner looked up, the tutor's English for each line, and the song's own deck. The
//  lyrics come from a Spotify / YouTube / Apple Music / SoundCloud link or a search (through LRCLIB), or are
//  pasted in.
//
//  Every property is defaulted or set in `init` so the entity is an additive migration (the app's
//  container deletes the store when a migration fails).
//

import Foundation
import SwiftData

@Model
final class Song {
    var id: UUID
    var createdAt: Date
    /// Bumped on every lookup, save, translation or edit, so the list shows the song being
    /// worked on first.
    var updatedAt: Date
    var title: String
    var artist: String = ""
    var album: String? = nil
    var durationSeconds: Double? = nil
    /// The link the song was brought in from (Spotify, YouTube, Apple Music, SoundCloud), to open it again.
    var sourceURL: String? = nil
    /// Raw `Song.SourceKind`.
    var sourceKindRaw: String = "paste"
    /// The lyrics as read: stanzas split by blank lines.
    var lyrics: String
    /// LRC lyrics with timestamps, when the library had them. Kept for a read-along later.
    var syncedLyrics: String? = nil
    /// Where the lyrics came from: "lrclib" or "paste".
    var lyricsProviderRaw: String = "paste"
    /// The record's id at the provider, so the same lyrics aren't saved twice.
    var lyricsProviderID: String? = nil
    /// Encoded `[GlossaryEntry]`: words looked up in this song, newest first.
    var lookupsData: Data? = nil
    /// Encoded `[SongLineGloss]`: the English of each distinct line (a chorus is translated once).
    var lineTranslationsData: Data? = nil
    /// Encoded `[SongLineGloss]`: the tutor's explanation of a line, asked for one at a time.
    var lineNotesData: Data? = nil
    /// The tutor that translated the lines.
    var translationModelRaw: String? = nil
    /// The song's deck of saved words (`SavedDeck.id`), created on first save.
    var deckIDRaw: String? = nil
    /// The tutor that answered the lookups, kept so later lookups don't swap models.
    var modelRaw: String? = nil
    var readingSeconds: Int = 0
    var lastOpenedAt: Date? = nil

    init(title: String, artist: String = "", lyrics: String, sourceKind: SourceKind = .paste, createdAt: Date = .now) {
        self.id = UUID()
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.title = title
        self.artist = artist
        self.lyrics = lyrics
        self.sourceKindRaw = sourceKind.rawValue
    }

    /// Where the song came from (SongFacts.swift, shared with Android).
    typealias SourceKind = SongSourceKind

    // MARK: Derived

    var model: MLXModel? { modelRaw.flatMap { MLXModel(rawValue: $0) } }
    var translationModel: MLXModel? { translationModelRaw.flatMap { MLXModel(rawValue: $0) } }

    var deckID: UUID? {
        get { deckIDRaw.flatMap { UUID(uuidString: $0) } }
        set { deckIDRaw = newValue?.uuidString }
    }

    var lookups: [GlossaryEntry] {
        guard let lookupsData else { return [] }
        return (try? JSONDecoder().decode([GlossaryEntry].self, from: lookupsData)) ?? []
    }

    func setLookups(_ entries: [GlossaryEntry]) {
        lookupsData = try? JSONEncoder().encode(entries)
        updatedAt = .now
    }

    /// Case-insensitively deduplicated on the German, a repeat lookup moving back to the top.
    func recordLookup(german: String, english: String) {
        let trimmed = german.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !english.isEmpty else { return }
        var entries = lookups.filter { $0.german.caseInsensitiveCompare(trimmed) != .orderedSame }
        entries.insert(GlossaryEntry(german: trimmed, english: english), at: 0)
        setLookups(entries)
    }

    // MARK: Line translations and notes

    var lineTranslations: [SongLineGloss] { Self.decode(lineTranslationsData) }
    var lineNotes: [SongLineGloss] { Self.decode(lineNotesData) }

    func setTranslations(_ glosses: [SongLineGloss]) {
        lineTranslationsData = try? JSONEncoder().encode(glosses)
        updatedAt = .now
    }

    /// Add or replace one line's English.
    func setTranslation(_ english: String, for line: String) {
        setTranslations(SongLineGloss.upsert(lineTranslations, german: line, english: english))
    }

    func setNote(_ note: String, for line: String) {
        lineNotesData = try? JSONEncoder().encode(SongLineGloss.upsert(lineNotes, german: line, english: note))
        updatedAt = .now
    }

    private static func decode(_ data: Data?) -> [SongLineGloss] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([SongLineGloss].self, from: data)) ?? []
    }
}

// The derived members (source kind, stanzas, each line's English, the untranslated lines) are
// `SongFacts`'s (SongFacts.swift), shared with Android's `SongRecord`; so is `SongLineGloss`.
extension Song: SongFacts {}
