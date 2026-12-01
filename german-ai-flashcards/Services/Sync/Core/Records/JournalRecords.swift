import Foundation

// JournalEntry as a plain value. Field names, encodings and merge rules follow `JournalEntryCodec`
// (Codecs/JournalCodecs.swift); defaults for a missing field follow the model's init. The check
// and the looked-up words are kept as the parsed JSON the codec writes: this file also builds in
// KarteiSyncCore, which can't see the Schreiben types. JournalEntryRecord+Facts.swift reads and
// writes them as those types. The ink files beside an entry don't travel here.

/// One piece of the learner's writing (`JournalEntry`): a Tagebuch page or an essay.
nonisolated struct JournalEntryRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.journalEntry }

    var id: UUID
    var createdAt: Date
    /// `.max`: bumped on every save of the text, the check or the hand-off. Orders the hub.
    var updatedAt: Date
    /// `yyyy-MM-dd` (`SyncDayKey`): the day the entry belongs to.
    var dayKey: String
    var kindRaw = "tagebuch"
    var title = ""
    var text = ""
    var levelRaw = "A2"
    var promptID: String? = nil
    var promptDE: String? = nil
    var promptEN: String? = nil
    var promptSourceRaw: String? = nil
    var promptFocusRaw: String? = nil
    var targetMin = 0
    var targetMax = 0
    var inkHeight = 0
    var inkStrokeCount = 0
    var inkPaperRaw = "white"
    var transcriptConfirmedAt: Date? = nil
    /// The encoded `WritingCheck`; travels as one group with the three fields after it.
    var checkJSON: SyncJSON? = nil
    var checkedAt: Date? = nil
    var checkedModelID: String? = nil
    var checkedTextHash: String? = nil
    /// `.max`: a hand-off made on either device isn't made again.
    var sharedWithCoachAt: Date? = nil
    /// `.set` on `german` (lowercased): the encoded `[JournalLookup]`.
    var lookupsJSON: SyncJSON? = nil
    /// `.max`: words already credited to the study day.
    var creditedWords = 0
    var extra: SyncPayload = [:]

    /// A new entry, as `JournalEntry(kind:day:level:)` starts one.
    init(id: UUID = UUID(), kindRaw: String, levelRaw: String, dayKey: String, now: Date = Date()) {
        self.id = id
        self.createdAt = now
        self.updatedAt = now
        self.dayKey = dayKey
        self.kindRaw = kindRaw
        self.levelRaw = levelRaw
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        dayKey = p.string("day") ?? SyncDayKey.key(for: createdAt)
        if let v = p.string("kindRaw") { kindRaw = v }
        if let v = p.string("title") { title = v }
        if let v = p.string("text") { text = v }
        if let v = p.string("levelRaw") { levelRaw = v }
        promptID = p.string("promptID")
        promptDE = p.string("promptDE")
        promptEN = p.string("promptEN")
        promptSourceRaw = p.string("promptSourceRaw")
        promptFocusRaw = p.string("promptFocusRaw")
        if let v = p.int("targetMin") { targetMin = v }
        if let v = p.int("targetMax") { targetMax = v }
        if let v = p.int("inkHeight") { inkHeight = v }
        if let v = p.int("inkStrokeCount") { inkStrokeCount = v }
        if let v = p.string("inkPaperRaw") { inkPaperRaw = v }
        transcriptConfirmedAt = p.date("transcriptConfirmedAt")
        checkJSON = p.json("check")
        checkedAt = p.date("checkedAt")
        checkedModelID = p.string("checkedModelID")
        checkedTextHash = p.string("checkedTextHash")
        sharedWithCoachAt = p.date("sharedWithCoachAt")
        lookupsJSON = p.json("lookups")
        if let v = p.int("creditedWords") { creditedWords = v }
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("day", dayKey)
        f.set("kindRaw", kindRaw)
        f.set("title", title)
        f.set("text", text)
        f.set("levelRaw", levelRaw)
        f.set("promptID", promptID)
        f.set("promptDE", promptDE)
        f.set("promptEN", promptEN)
        f.set("promptSourceRaw", promptSourceRaw)
        f.set("promptFocusRaw", promptFocusRaw)
        f.set("targetMin", targetMin)
        f.set("targetMax", targetMax)
        f.set("inkHeight", inkHeight)
        f.set("inkStrokeCount", inkStrokeCount)
        f.set("inkPaperRaw", inkPaperRaw)
        f.set("transcriptConfirmedAt", transcriptConfirmedAt)
        f.set("check", json: checkJSON)
        f.set("checkedAt", checkedAt)
        f.set("checkedModelID", checkedModelID)
        f.set("checkedTextHash", checkedTextHash)
        f.set("sharedWithCoachAt", sharedWithCoachAt)
        f.set("lookups", json: lookupsJSON)
        f.set("creditedWords", creditedWords)
        return f.payload
    }

    /// Found by its day (today's Tagebuch page); listed by the last save, newest first.
    var index: RecordIndex { RecordIndex(day: dayKey, sort: updatedAt.timeIntervalSinceReferenceDate) }
}
