//
//  SongRecord+Facts.swift
//  german-ai-flashcards
//
//  The song side of `SongRecord` (Records/SongRecords.swift, which the sync engine builds on its
//  own and so can't name `GlossaryEntry` or `SongLineGloss`): the lookups, line translations and
//  notes read and written as `Song`'s setters write them, and the record as a `SongFacts`. Android
//  keeps its songs this way. Foundation only.
//

import Foundation

extension SongRecord: SongFacts {
    var lookups: [GlossaryEntry] { StudyStoryRecord.decoded(lookupsJSON, as: [GlossaryEntry].self) ?? [] }
    var lineTranslations: [SongLineGloss] { StudyStoryRecord.decoded(lineTranslationsJSON, as: [SongLineGloss].self) ?? [] }
    var lineNotes: [SongLineGloss] { StudyStoryRecord.decoded(lineNotesJSON, as: [SongLineGloss].self) ?? [] }

    /// `Song.setLookups`.
    mutating func setLookups(_ entries: [GlossaryEntry], now: Date = Date()) {
        lookupsJSON = StudyStoryRecord.encoded(entries)
        updatedAt = now
    }

    /// `Song.recordLookup`: case-insensitively once, a repeat moving back to the top.
    mutating func recordLookup(german: String, english: String, now: Date = Date()) {
        guard let entries = GlossaryEntry.lookups(lookups, adding: german, english: english) else { return }
        setLookups(entries, now: now)
    }

    /// `Song.setTranslations`.
    mutating func setTranslations(_ glosses: [SongLineGloss], now: Date = Date()) {
        lineTranslationsJSON = StudyStoryRecord.encoded(glosses)
        updatedAt = now
    }

    /// `Song.setNote`.
    mutating func setNote(_ note: String, for line: String, now: Date = Date()) {
        lineNotesJSON = StudyStoryRecord.encoded(SongLineGloss.upsert(lineNotes, german: line, english: note))
        updatedAt = now
    }

    var deckID: UUID? {
        get { deckIDRaw.flatMap { UUID(uuidString: $0) } }
        set { deckIDRaw = newValue?.uuidString }
    }

    var model: MLXModel? { modelRaw.flatMap { MLXModel(rawValue: $0) } }
    var translationModel: MLXModel? { translationModelRaw.flatMap { MLXModel(rawValue: $0) } }

    /// A song saved from a lyrics-library match, as iOS's add sheet saves it.
    static func from(_ match: LyricsMatch, link: SongLinkKind?, url: URL?, reference: SongReference?,
                     now: Date = Date()) -> SongRecord {
        var song = SongRecord(title: match.trackName, artist: match.artistName, lyrics: match.text,
                              sourceKindRaw: (link.map(SongSourceKind.init(link:)) ?? .search).rawValue, createdAt: now)
        song.album = match.albumName
        song.durationSeconds = match.duration ?? reference?.durationSeconds
        song.syncedLyrics = match.hasSyncedLyrics ? match.syncedLyrics : nil
        song.lyricsProviderRaw = "lrclib"
        song.lyricsProviderID = String(match.id)
        song.sourceURL = url?.absoluteString
        return song
    }

    /// Pasted lyrics, as iOS's add sheet saves them.
    static func pasted(title: String, artist: String, lyrics: String, link: SongLinkKind?, url: URL?,
                       reference: SongReference?, now: Date = Date()) -> SongRecord {
        var song = SongRecord(title: title, artist: artist, lyrics: SongText.cleaned(lyrics),
                              sourceKindRaw: (link.map(SongSourceKind.init(link:)) ?? .paste).rawValue, createdAt: now)
        song.sourceURL = url?.absoluteString
        song.durationSeconds = reference?.durationSeconds
        return song
    }

    /// The edit sheet's save (iOS `SongEditSheet.save`): a changed text loses its timed copy.
    mutating func edit(title: String, artist: String, lyrics: String, now: Date = Date()) {
        self.title = title.trimmingCharacters(in: .whitespaces)
        self.artist = artist.trimmingCharacters(in: .whitespaces)
        let cleaned = SongText.cleaned(lyrics)
        if cleaned != self.lyrics {
            self.lyrics = cleaned
            syncedLyrics = nil
        }
        updatedAt = now
    }
}
