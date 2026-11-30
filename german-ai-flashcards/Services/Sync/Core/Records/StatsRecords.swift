import Foundation

/// Lifetime Kasus-drill stats for one preposition or verb pair (`PrepositionStat`), as a plain
/// value. Field names and encodings follow `PrepositionStatCodec` (Codecs/StatsCodecs.swift).
/// Named by its key (the lowercased word, `verb:` + the pair for verb pairs).
nonisolated struct PrepositionStatRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.prepositionStat }

    var key: String
    var word: String
    var caseRaw: String
    var meaning: String
    var timesSeen = 0
    var timesMissed = 0
    var firstTryStreak = 0
    var lastSeenAt: Date
    var lastMissedAt: Date? = nil
    /// Wrong cases picked and how often (payload key `wrongPicks`, one counter per case).
    var wrongPicks: [String: Int] = [:]
    var extra: SyncPayload = [:]

    /// A new row, as iOS's `PrepositionStat.init` makes one.
    init(key: String, word: String, caseRaw: String, meaning: String, lastSeenAt: Date = Date()) {
        self.key = key
        self.word = word
        self.caseRaw = caseRaw
        self.meaning = meaning
        self.lastSeenAt = lastSeenAt
    }

    init(payload p: SyncPayload) {
        key = p.string("key") ?? ""
        word = p.string("word") ?? ""
        caseRaw = p.string("caseRaw") ?? ""
        meaning = p.string("meaning") ?? ""
        timesSeen = p.int("timesSeen") ?? 0
        timesMissed = p.int("timesMissed") ?? 0
        firstTryStreak = p.int("firstTryStreak") ?? 0
        lastSeenAt = p.date("lastSeenAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        lastMissedAt = p.date("lastMissedAt")
        // As iOS's `GameStatSync.tallyData`: answers merged down to 0 or below are dropped.
        wrongPicks = (p.json("wrongPicks")?.objectValue ?? [:])
            .compactMapValues { $0.int64Value.map { Int($0) } }
            .filter { $0.value > 0 }
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, naturalKey: key) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("key", key)
        f.set("word", word)
        f.set("caseRaw", caseRaw)
        f.set("meaning", meaning)
        f.set("timesSeen", timesSeen)
        f.set("timesMissed", timesMissed)
        f.set("firstTryStreak", firstTryStreak)
        f.set("lastSeenAt", lastSeenAt)
        f.set("lastMissedAt", lastMissedAt)
        // As iOS's `GameStatSync.tallyJSON`: nil when there is no tally yet.
        f.set("wrongPicks", json: wrongPicks.isEmpty
              ? nil : SyncJSON.object(wrongPicks.mapValues { SyncJSON.int(Int64($0)) }))
        return f.payload
    }

    var index: RecordIndex {
        RecordIndex(naturalKey: key, sort: lastSeenAt.timeIntervalSinceReferenceDate)
    }
}

/// One finished Kasus round (`PrepositionRound`), as a plain value. Field names follow
/// `PrepositionRoundCodec`. Append-only, named after its content.
nonisolated struct PrepositionRoundRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.prepositionRound }

    var date: Date
    var topic: String
    var questionCount = 0
    var firstTryCount = 0
    var durationSeconds = 0
    var extra: SyncPayload = [:]

    init(date: Date = Date(), topic: String, questionCount: Int, firstTryCount: Int, durationSeconds: Int) {
        self.date = date
        self.topic = topic
        self.questionCount = questionCount
        self.firstTryCount = firstTryCount
        self.durationSeconds = durationSeconds
    }

    init(payload p: SyncPayload) {
        date = p.date("date") ?? Date(timeIntervalSinceReferenceDate: 0)
        topic = p.string("topic") ?? ""
        questionCount = p.int("questionCount") ?? 0
        firstTryCount = p.int("firstTryCount") ?? 0
        durationSeconds = p.int("durationSeconds") ?? 0
        keepExtra(from: p)
    }

    var isPerfect: Bool { firstTryCount == questionCount && questionCount > 0 }

    var name: SyncRecordName {
        SyncRecordName(kind: Self.spec.kind, naturalKey: SyncNaturalKeys.roundKey(
            date: date, topic: topic, counts: [questionCount, firstTryCount, durationSeconds]))
    }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("date", date)
        f.set("topic", topic)
        f.set("questionCount", questionCount)
        f.set("firstTryCount", firstTryCount)
        f.set("durationSeconds", durationSeconds)
        return f.payload
    }

    /// Found by its topic; listed by date.
    var index: RecordIndex {
        RecordIndex(naturalKey: topic, sort: date.timeIntervalSinceReferenceDate)
    }
}
