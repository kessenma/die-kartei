import Foundation
import SwiftData

// MARK: - Song

/// A song the learner reads along with (docs/SONGS.md).
/// - `readingSeconds` is a per-device counter.
/// - `updatedAt` and `lastOpenedAt` take the later time.
/// - Looked-up words, line translations and line notes merge entry by entry, matched on the
///   German, so a line translated on the iPad and another on the phone both survive.
/// - `deckIDRaw` travels as it is; the deck id is derived from the song's id, so two devices
///   creating the deck offline make the same one.
enum SongCodec: SyncCodec {
    typealias Model = Song

    static let spec = SyncKinds.song

    static func recordName(for model: Song) -> SyncRecordName {
        SyncRecordName(kind: spec.kind, id: model.id)
    }

    static func known(_ s: Song) -> SyncPayload {
        var f = SyncFields()
        f.set("id", s.id)
        f.set("createdAt", s.createdAt)
        f.set("updatedAt", s.updatedAt)
        f.set("title", s.title)
        f.set("artist", s.artist)
        f.set("album", s.album)
        f.set("durationSeconds", s.durationSeconds)
        f.set("sourceURL", s.sourceURL)
        f.set("sourceKindRaw", s.sourceKindRaw)
        f.set("lyrics", s.lyrics)
        f.set("syncedLyrics", s.syncedLyrics)
        f.set("lyricsProviderRaw", s.lyricsProviderRaw)
        f.set("lyricsProviderID", s.lyricsProviderID)
        f.set("lookups", jsonData: s.lookupsData)
        f.set("lineTranslations", jsonData: s.lineTranslationsData)
        f.set("lineNotes", jsonData: s.lineNotesData)
        f.set("translationModelRaw", s.translationModelRaw)
        f.set("deckIDRaw", s.deckIDRaw)
        f.set("modelRaw", s.modelRaw)
        f.set("readingSeconds", s.readingSeconds)
        f.set("lastOpenedAt", s.lastOpenedAt)
        return f.payload
    }

    static func find(_ name: SyncRecordName, flat: SyncPayload, in context: ModelContext) -> Song? {
        let id = name.id
        var d = FetchDescriptor<Song>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first
    }

    static func insert(_ flat: SyncPayload, name: SyncRecordName, in context: ModelContext) -> Song? {
        let song = Song(title: flat.string("title") ?? "", lyrics: flat.string("lyrics") ?? "")
        song.id = name.id
        context.insert(song)
        update(song, from: flat, in: context)
        return song
    }

    static func update(_ s: Song, from flat: SyncPayload, in context: ModelContext) {
        if let v = flat.date("createdAt") { s.createdAt = v }
        if let v = flat.date("updatedAt") { s.updatedAt = v }
        if let v = flat.string("title") { s.title = v }
        s.artist = flat.string("artist") ?? ""
        s.album = flat.string("album")
        s.durationSeconds = flat.double("durationSeconds")
        s.sourceURL = flat.string("sourceURL")
        if let v = flat.string("sourceKindRaw") { s.sourceKindRaw = v }
        if let v = flat.string("lyrics") { s.lyrics = v }
        s.syncedLyrics = flat.string("syncedLyrics")
        if let v = flat.string("lyricsProviderRaw") { s.lyricsProviderRaw = v }
        s.lyricsProviderID = flat.string("lyricsProviderID")
        s.lookupsData = flat.jsonData("lookups")
        s.lineTranslationsData = flat.jsonData("lineTranslations")
        s.lineNotesData = flat.jsonData("lineNotes")
        s.translationModelRaw = flat.string("translationModelRaw")
        s.deckIDRaw = flat.string("deckIDRaw")
        s.modelRaw = flat.string("modelRaw")
        s.readingSeconds = flat.int("readingSeconds") ?? 0
        s.lastOpenedAt = flat.date("lastOpenedAt")
    }
}

// Field coverage:
//
// Song (record Song:<id>, bootstrap .shared)
//   id                    -> "id" (.lww; also the record name)
//   createdAt             -> "createdAt" (.lww)
//   updatedAt             -> "updatedAt" (.max)
//   title                 -> "title" (.lww)
//   artist                -> "artist" (.lww)
//   album                 -> "album" (.lww)
//   durationSeconds       -> "durationSeconds" (.lww)
//   sourceURL             -> "sourceURL" (.lww)
//   sourceKindRaw         -> "sourceKindRaw" (.lww)
//   lyrics                -> "lyrics" (.lww)
//   syncedLyrics          -> "syncedLyrics" (.lww)
//   lyricsProviderRaw     -> "lyricsProviderRaw" (.lww)
//   lyricsProviderID      -> "lyricsProviderID" (.lww)
//   lookupsData           -> "lookups" (.set by german, lowercased)
//   lineTranslationsData  -> "lineTranslations" (.set by german)
//   lineNotesData         -> "lineNotes" (.set by german)
//   translationModelRaw   -> "translationModelRaw" (.lww)
//   deckIDRaw             -> "deckIDRaw" (.lww)
//   modelRaw              -> "modelRaw" (.lww)
//   readingSeconds        -> "readingSeconds" (.counter)
//   lastOpenedAt          -> "lastOpenedAt" (.max)
