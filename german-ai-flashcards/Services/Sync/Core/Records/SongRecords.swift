import Foundation

// A song read along with, as plain values. `SongRecord` follows `SongCodec` (Codecs/SongCodecs.swift):
// the same field names, encodings and merge rules; defaults for a missing field follow the model's
// init. The lookups, line translations and line notes are kept as the parsed JSON the codec writes
// (this file also builds in KarteiSyncCore, which can't see `GlossaryEntry` or `SongLineGloss`);
// SongRecord+Facts.swift reads and writes them.

/// A German song the learner reads along with (`Song`, docs/SONGS.md).
nonisolated struct SongRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.song }

    var id: UUID
    var createdAt: Date
    /// `.max`: bumped on every lookup, save, translation or edit, so the list shows the song being
    /// worked on first.
    var updatedAt: Date
    var title: String
    var artist = ""
    var album: String? = nil
    var durationSeconds: Double? = nil
    var sourceURL: String? = nil
    var sourceKindRaw = "paste"
    var lyrics: String
    var syncedLyrics: String? = nil
    var lyricsProviderRaw = "paste"
    var lyricsProviderID: String? = nil
    /// `.set` on `german` (lowercased): the encoded `[GlossaryEntry]`.
    var lookupsJSON: SyncJSON? = nil
    /// `.set` on `german`: the encoded `[SongLineGloss]`, each distinct line's English.
    var lineTranslationsJSON: SyncJSON? = nil
    /// `.set` on `german`: the encoded `[SongLineGloss]`, the tutor's note per line.
    var lineNotesJSON: SyncJSON? = nil
    var translationModelRaw: String? = nil
    var deckIDRaw: String? = nil
    var modelRaw: String? = nil
    /// `.counter`: wall-clock seconds on the reader, per device.
    var readingSeconds = 0
    /// `.max`.
    var lastOpenedAt: Date? = nil
    var extra: SyncPayload = [:]

    /// A new song, as `Song(title:artist:lyrics:sourceKind:createdAt:)` starts one.
    init(id: UUID = UUID(), title: String, artist: String = "", lyrics: String, sourceKindRaw: String = "paste",
         createdAt: Date = Date()) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.title = title
        self.artist = artist
        self.lyrics = lyrics
        self.sourceKindRaw = sourceKindRaw
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        title = p.string("title") ?? ""
        artist = p.string("artist") ?? ""
        album = p.string("album")
        durationSeconds = p.double("durationSeconds")
        sourceURL = p.string("sourceURL")
        if let v = p.string("sourceKindRaw") { sourceKindRaw = v }
        lyrics = p.string("lyrics") ?? ""
        syncedLyrics = p.string("syncedLyrics")
        if let v = p.string("lyricsProviderRaw") { lyricsProviderRaw = v }
        lyricsProviderID = p.string("lyricsProviderID")
        lookupsJSON = p.json("lookups")
        lineTranslationsJSON = p.json("lineTranslations")
        lineNotesJSON = p.json("lineNotes")
        translationModelRaw = p.string("translationModelRaw")
        deckIDRaw = p.string("deckIDRaw")
        modelRaw = p.string("modelRaw")
        readingSeconds = p.int("readingSeconds") ?? 0
        lastOpenedAt = p.date("lastOpenedAt")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("title", title)
        f.set("artist", artist)
        f.set("album", album)
        f.set("durationSeconds", durationSeconds)
        f.set("sourceURL", sourceURL)
        f.set("sourceKindRaw", sourceKindRaw)
        f.set("lyrics", lyrics)
        f.set("syncedLyrics", syncedLyrics)
        f.set("lyricsProviderRaw", lyricsProviderRaw)
        f.set("lyricsProviderID", lyricsProviderID)
        f.set("lookups", json: lookupsJSON)
        f.set("lineTranslations", json: lineTranslationsJSON)
        f.set("lineNotes", json: lineNotesJSON)
        f.set("translationModelRaw", translationModelRaw)
        f.set("deckIDRaw", deckIDRaw)
        f.set("modelRaw", modelRaw)
        f.set("readingSeconds", readingSeconds)
        f.set("lastOpenedAt", lastOpenedAt)
        return f.payload
    }

    /// Listed as the song list lists them: the one worked on last first.
    var index: RecordIndex { RecordIndex(sort: updatedAt.timeIntervalSinceReferenceDate) }
}
