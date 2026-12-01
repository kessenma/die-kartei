// Android-only (a real file, not a link into the app): the Lebenslauf as Android keeps it. iOS
// keeps the same fields on its `Resume` (SwiftData), which is on the device only: not in
// `SyncRegistry`, never in cloud pictures or the coach hand-off (docs/JOB_PREP.md ▸ Lebenslauf).
// This record is local-only the same way (`LocalOnlyRecord`): no sync copy, never uploaded.
// Field names follow the iOS model's properties.

import Foundation

/// The Lebenslauf (`Resume`): on this device only, never uploaded.
nonisolated struct ResumeRecord: KarteiRecord, LocalOnlyRecord {
    static var spec: SyncKindSpec { SyncKindSpec(kind: "Resume", rules: ["updatedAt": .max]) }

    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    /// Everything imported, uncapped.
    var fullText = ""
    /// "paste", "pdf", "photo".
    var sourceRaw = ""
    /// The digest the tutor reads.
    var kurzprofil = ""
    /// The encoded `[ResumeFact]`, nil when there are none (as `Resume.facts`'s setter).
    var factsJSON: SyncJSON? = nil
    var extra: SyncPayload = [:]

    init(id: UUID = UUID(), now: Date = Date()) {
        self.id = id
        self.createdAt = now
        self.updatedAt = now
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        fullText = p.string("fullText") ?? ""
        sourceRaw = p.string("sourceRaw") ?? ""
        kurzprofil = p.string("kurzprofil") ?? ""
        factsJSON = p.json("facts")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("fullText", fullText)
        f.set("sourceRaw", sourceRaw)
        f.set("kurzprofil", kurzprofil)
        f.set("facts", json: factsJSON)
        return f.payload
    }

    /// The newest first, as `ResumeStore.current` picks it.
    var index: RecordIndex { RecordIndex(sort: updatedAt.timeIntervalSinceReferenceDate) }
}

extension ResumeRecord {
    /// `Resume.facts`: nil when empty.
    var facts: [ResumeFact] {
        get { StudyStoryRecord.decoded(factsJSON, as: [ResumeFact].self) ?? [] }
        set { factsJSON = newValue.isEmpty ? nil : StudyStoryRecord.encoded(newValue) }
    }
}
