import Foundation

/// One finished Hören round (`HoerenRound`) as a plain value: a Zahlen-Diktat set, a Diktat set or
/// one story's Worum geht's?. Field names and encodings follow `HoerenRoundCodec`
/// (Codecs/HoerenCodecs.swift). Append-only; named by its `roundKey`.
nonisolated struct HoerenRoundRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.hoerenRound }

    var date: Date
    /// A UUID string; the sync key.
    var roundKey = ""
    /// A `HoerenRoundKind` raw value.
    var kindRaw = ""
    var modeRaw = ""
    var playbackRaw = ""
    var levelRaw = ""
    var sourceRaw = ""
    var askedCount = 0
    var correctCount = 0
    var firstPassCount = 0
    var replayCount = 0
    var durationSeconds = 0
    /// The round's `[HoerenItem]` JSON (payload key `items`), nil for none. Read as `items`.
    var itemsJSON: SyncJSON? = nil
    var extra: SyncPayload = [:]

    init(kindRaw: String, date: Date = Date(), roundKey: String = UUID().uuidString) {
        self.kindRaw = kindRaw
        self.date = date
        self.roundKey = roundKey
    }

    init(payload p: SyncPayload) {
        date = p.date("date") ?? Date(timeIntervalSinceReferenceDate: 0)
        if let v = p.string("roundKey") { roundKey = v }
        if let v = p.string("kindRaw") { kindRaw = v }
        if let v = p.string("modeRaw") { modeRaw = v }
        if let v = p.string("playbackRaw") { playbackRaw = v }
        if let v = p.string("levelRaw") { levelRaw = v }
        if let v = p.string("sourceRaw") { sourceRaw = v }
        if let v = p.int("askedCount") { askedCount = v }
        if let v = p.int("correctCount") { correctCount = v }
        if let v = p.int("firstPassCount") { firstPassCount = v }
        if let v = p.int("replayCount") { replayCount = v }
        if let v = p.int("durationSeconds") { durationSeconds = v }
        itemsJSON = p.json("items")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, naturalKey: roundKey) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("roundKey", roundKey)
        f.set("date", date)
        f.set("kindRaw", kindRaw)
        f.set("modeRaw", modeRaw)
        f.set("playbackRaw", playbackRaw)
        f.set("levelRaw", levelRaw)
        f.set("sourceRaw", sourceRaw)
        f.set("askedCount", askedCount)
        f.set("correctCount", correctCount)
        f.set("firstPassCount", firstPassCount)
        f.set("replayCount", replayCount)
        f.set("durationSeconds", durationSeconds)
        f.set("items", json: itemsJSON)
        return f.payload
    }

    /// Found by its source (a Hör-Check's starts with "check:"); listed by date.
    var index: RecordIndex {
        RecordIndex(naturalKey: sourceRaw, sort: date.timeIntervalSinceReferenceDate)
    }
}
