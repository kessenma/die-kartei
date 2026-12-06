import Foundation

// Job prep as plain values. `JobPostingRecord` follows `JobPostingCodec` (Codecs/ChatCodecs.swift):
// the same field names, encodings and merge rules; defaults for a missing field follow the
// model's init. The lookups are kept as the parsed JSON the codec writes (this file also builds in
// KarteiSyncCore, which can't see `GlossaryEntry`); JobPostingRecord+Facts.swift reads them.
// The résumé, which iOS doesn't sync, is Android's local-only `ResumeRecord`
// (DieKarteiCore/Platform/ResumeRecord+Android.swift).

/// A job ad the learner studies (`JobPosting`).
nonisolated struct JobPostingRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.jobPosting }

    var id: UUID
    var createdAt: Date
    /// `.max`: bumped on every lookup, save or edit, so the hub lists the posting being worked on first.
    var updatedAt: Date
    var title: String
    var company: String? = nil
    var location: String? = nil
    var sourceURL: String? = nil
    var sourceKindRaw = "paste"
    var text: String
    /// A file name; the PDF syncs separately under it.
    var snapshotFile: String? = nil
    /// `.set` on `german` (lowercased): the encoded `[GlossaryEntry]`.
    var lookupsJSON: SyncJSON? = nil
    var deckIDRaw: String? = nil
    var modelRaw: String? = nil
    /// `.counter`: wall-clock seconds on the reading screen, per device.
    var readingSeconds = 0
    /// `.max`.
    var lastOpenedAt: Date? = nil
    var adoptedFromChatIDRaw: String? = nil
    var extra: SyncPayload = [:]

    /// A new posting, as `JobPosting(title:text:sourceKind:createdAt:)` starts one.
    init(id: UUID = UUID(), title: String, text: String, sourceKindRaw: String = "paste", createdAt: Date = Date()) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.title = title
        self.text = text
        self.sourceKindRaw = sourceKindRaw
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        title = p.string("title") ?? ""
        company = p.string("company")
        location = p.string("location")
        sourceURL = p.string("sourceURL")
        if let v = p.string("sourceKindRaw") { sourceKindRaw = v }
        text = p.string("text") ?? ""
        snapshotFile = p.string("snapshotFile")
        lookupsJSON = p.json("lookups")
        deckIDRaw = p.string("deckIDRaw")
        modelRaw = p.string("modelRaw")
        readingSeconds = p.int("readingSeconds") ?? 0
        lastOpenedAt = p.date("lastOpenedAt")
        adoptedFromChatIDRaw = p.string("adoptedFromChatIDRaw")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("title", title)
        f.set("company", company)
        f.set("location", location)
        f.set("sourceURL", sourceURL)
        f.set("sourceKindRaw", sourceKindRaw)
        f.set("text", text)
        f.set("snapshotFile", snapshotFile)
        f.set("lookups", json: lookupsJSON)
        f.set("deckIDRaw", deckIDRaw)
        f.set("modelRaw", modelRaw)
        f.set("readingSeconds", readingSeconds)
        f.set("lastOpenedAt", lastOpenedAt)
        f.set("adoptedFromChatIDRaw", adoptedFromChatIDRaw)
        return f.payload
    }

    /// Listed as the hub lists them: the one worked on last first.
    var index: RecordIndex { RecordIndex(sort: updatedAt.timeIntervalSinceReferenceDate) }
}
