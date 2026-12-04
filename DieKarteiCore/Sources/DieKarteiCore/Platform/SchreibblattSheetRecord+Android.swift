// Android-only (a real file, not a link into the app): a Schreibblatt sheet as Android keeps it.
// iOS keeps the same fields on its `SchreibblattSheet` (SwiftData), which is local-only: not in
// `SyncRegistry`, so it never leaves the device. This record is local-only the same way
// (`LocalOnlyRecord`): the record store keeps no server or pending copy for it, so no transport
// ever sends it. Field names follow the iOS model's properties.

import Foundation

/// A record that stays on the device that made it: written without a sync copy, never uploaded,
/// and deleted without a tombstone.
protocol LocalOnlyRecord {}

nonisolated struct SchreibblattSheetRecord: KarteiRecord, LocalOnlyRecord {
    static var spec: SyncKindSpec { SyncKindSpec(kind: "SchreibblattSheet") }

    var id: UUID
    var createdAt: Date
    /// Bumped on every save, so the hub lists what is being worked on first.
    var updatedAt: Date
    var title = ""
    var repetitions = 5
    var prefillEnglish = true
    /// "a4" upright, "a4-landscape" on its side (`SchreibblattSheetCodes`).
    var paperRaw = "a4"
    var arrangementRaw = "pages"
    var notebookLines = false
    /// Abruf: the Vorlage's German blank too. Written only when on, so older payloads match.
    var hideGerman = false
    /// Abruf's Lösung table: its passes' order seed; 0 for none. Written only when set.
    var recallSeed = 0
    /// `SchreibblattRecallMarks` JSON, nil for none.
    var recallMarksData: Data? = nil
    var englishColumnWidth: Double = 0
    /// `[SchreibblattWord]` as JSON, frozen at creation.
    var wordsData: Data? = nil
    /// `[UUID]` of the decks the words came from, as JSON.
    var sourceDeckIDsData: Data? = nil
    /// Kept for the shape of iOS's sheet; Android has no ink yet.
    var inkFileName: String? = nil
    var strokeCount = 0
    var finishedAt: Date? = nil
    /// The first Fertig, when the words went into the day's log.
    var loggedAt: Date? = nil
    var seriesID: UUID? = nil
    var partIndex = 0
    var partCount = 0
    var seriesTitle = ""
    var extra: SyncPayload = [:]

    init(id: UUID = UUID(), createdAt: Date = Date()) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        updatedAt = p.date("updatedAt") ?? createdAt
        if let v = p.string("title") { title = v }
        if let v = p.int("repetitions") { repetitions = v }
        if let v = p.bool("prefillEnglish") { prefillEnglish = v }
        if let v = p.string("paperRaw") { paperRaw = v }
        if let v = p.string("arrangementRaw") { arrangementRaw = v }
        if let v = p.bool("notebookLines") { notebookLines = v }
        if let v = p.bool("hideGerman") { hideGerman = v }
        if let v = p.int("recallSeed") { recallSeed = v }
        recallMarksData = p.jsonData("recallMarksData")
        if let v = p.double("englishColumnWidth") { englishColumnWidth = v }
        wordsData = p.jsonData("wordsData")
        sourceDeckIDsData = p.jsonData("sourceDeckIDsData")
        inkFileName = p.string("inkFileName")
        if let v = p.int("strokeCount") { strokeCount = v }
        finishedAt = p.date("finishedAt")
        loggedAt = p.date("loggedAt")
        seriesID = p.uuid("seriesID")
        if let v = p.int("partIndex") { partIndex = v }
        if let v = p.int("partCount") { partCount = v }
        if let v = p.string("seriesTitle") { seriesTitle = v }
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("updatedAt", updatedAt)
        f.set("title", title)
        f.set("repetitions", repetitions)
        f.set("prefillEnglish", prefillEnglish)
        f.set("paperRaw", paperRaw)
        f.set("arrangementRaw", arrangementRaw)
        f.set("notebookLines", notebookLines)
        if hideGerman { f.set("hideGerman", true) }
        if recallSeed != 0 { f.set("recallSeed", recallSeed) }
        if let recallMarksData { f.set("recallMarksData", jsonData: recallMarksData) }
        f.set("englishColumnWidth", englishColumnWidth)
        f.set("wordsData", jsonData: wordsData)
        f.set("sourceDeckIDsData", jsonData: sourceDeckIDsData)
        f.set("inkFileName", inkFileName)
        f.set("strokeCount", strokeCount)
        f.set("finishedAt", finishedAt)
        f.set("loggedAt", loggedAt)
        f.set("seriesID", seriesID)
        f.set("partIndex", partIndex)
        f.set("partCount", partCount)
        f.set("seriesTitle", seriesTitle)
        return f.payload
    }

    /// A set's parts are found by their series; the hub lists by the last save, newest first.
    var index: RecordIndex {
        RecordIndex(naturalKey: seriesID?.uuidString, sort: -updatedAt.timeIntervalSinceReferenceDate)
    }
}

extension SchreibblattSheetRecord: SchreibblattSheetFacts {
    var format: SchreibblattFormat {
        SchreibblattFormat(orientation: SchreibblattSheetCodes.orientation(paperRaw: paperRaw),
                           arrangement: SchreibblattSheetCodes.arrangement(raw: arrangementRaw))
    }
}
