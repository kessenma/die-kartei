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

// MARK: - der/die/das

/// Lifetime der/die/das stats for one noun (`ArticleWordStat`), as a plain value. Field names and
/// encodings follow `ArticleWordStatCodec`. Named by its key (the lowercased noun).
nonisolated struct ArticleWordStatRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.articleWordStat }

    var key: String
    var noun: String
    var articleRaw: String
    var english: String
    var timesSeen = 0
    var timesMissed = 0
    var firstTryStreak = 0
    var lastSeenAt: Date
    var lastMissedAt: Date? = nil
    /// Wrong articles picked and how often (payload key `wrongPicks`, one counter per article).
    var wrongPicks: [String: Int] = [:]
    var extra: SyncPayload = [:]

    /// A new row, as iOS's `ArticleWordStat.init` makes one.
    init(key: String, noun: String, articleRaw: String, english: String, lastSeenAt: Date = Date()) {
        self.key = key
        self.noun = noun
        self.articleRaw = articleRaw
        self.english = english
        self.lastSeenAt = lastSeenAt
    }

    init(payload p: SyncPayload) {
        key = p.string("key") ?? ""
        noun = p.string("noun") ?? ""
        articleRaw = p.string("articleRaw") ?? ""
        english = p.string("english") ?? ""
        timesSeen = p.int("timesSeen") ?? 0
        timesMissed = p.int("timesMissed") ?? 0
        firstTryStreak = p.int("firstTryStreak") ?? 0
        lastSeenAt = p.date("lastSeenAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        lastMissedAt = p.date("lastMissedAt")
        wrongPicks = Self.gameTally(p, "wrongPicks")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, naturalKey: key) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("key", key)
        f.set("noun", noun)
        f.set("articleRaw", articleRaw)
        f.set("english", english)
        f.set("timesSeen", timesSeen)
        f.set("timesMissed", timesMissed)
        f.set("firstTryStreak", firstTryStreak)
        f.set("lastSeenAt", lastSeenAt)
        f.set("lastMissedAt", lastMissedAt)
        f.set("wrongPicks", json: Self.gameTallyJSON(wrongPicks))
        return f.payload
    }

    var index: RecordIndex {
        RecordIndex(naturalKey: key, sort: lastSeenAt.timeIntervalSinceReferenceDate)
    }
}

/// One finished der/die/das round (`ArticleRound`), as a plain value. Field names follow
/// `ArticleRoundCodec`. Append-only, named after its content.
nonisolated struct ArticleRoundRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.articleRound }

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

// MARK: - Card Matching

/// Lifetime matching stats for one German ↔ English pair (`MatchingPairStat`), as a plain value.
/// Field names and encodings follow `MatchingPairStatCodec`. Named by its pair key.
nonisolated struct MatchingPairStatRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.matchingPairStat }

    var key: String
    var german: String
    var article: String?
    var english: String
    var timesSeen = 0
    var timesMissed = 0
    var firstTryStreak = 0
    var lastSeenAt: Date
    var lastMissedAt: Date? = nil
    /// Wrong English meanings paired with this word and how often (payload key `confusions`).
    var confusions: [String: Int] = [:]
    var extra: SyncPayload = [:]

    /// A new row, as iOS's `MatchingPairStat.init` makes one.
    init(key: String, german: String, article: String?, english: String, lastSeenAt: Date = Date()) {
        self.key = key
        self.german = german
        self.article = article
        self.english = english
        self.lastSeenAt = lastSeenAt
    }

    init(payload p: SyncPayload) {
        key = p.string("key") ?? ""
        german = p.string("german") ?? ""
        article = p.string("article")
        english = p.string("english") ?? ""
        timesSeen = p.int("timesSeen") ?? 0
        timesMissed = p.int("timesMissed") ?? 0
        firstTryStreak = p.int("firstTryStreak") ?? 0
        lastSeenAt = p.date("lastSeenAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        lastMissedAt = p.date("lastMissedAt")
        confusions = Self.gameTally(p, "confusions")
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, naturalKey: key) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("key", key)
        f.set("german", german)
        f.set("article", article)
        f.set("english", english)
        f.set("timesSeen", timesSeen)
        f.set("timesMissed", timesMissed)
        f.set("firstTryStreak", firstTryStreak)
        f.set("lastSeenAt", lastSeenAt)
        f.set("lastMissedAt", lastMissedAt)
        f.set("confusions", json: Self.gameTallyJSON(confusions))
        return f.payload
    }

    var index: RecordIndex {
        RecordIndex(naturalKey: key, sort: lastSeenAt.timeIntervalSinceReferenceDate)
    }
}

/// One finished matching round (`MatchingRound`), as a plain value. Field names follow
/// `MatchingRoundCodec`. Append-only, named after its content.
nonisolated struct MatchingRoundRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.matchingRound }

    var date: Date
    var topic: String
    var pairCount = 0
    var firstTryCount = 0
    var durationSeconds = 0
    var extra: SyncPayload = [:]

    init(date: Date = Date(), topic: String, pairCount: Int, firstTryCount: Int, durationSeconds: Int) {
        self.date = date
        self.topic = topic
        self.pairCount = pairCount
        self.firstTryCount = firstTryCount
        self.durationSeconds = durationSeconds
    }

    init(payload p: SyncPayload) {
        date = p.date("date") ?? Date(timeIntervalSinceReferenceDate: 0)
        topic = p.string("topic") ?? ""
        pairCount = p.int("pairCount") ?? 0
        firstTryCount = p.int("firstTryCount") ?? 0
        durationSeconds = p.int("durationSeconds") ?? 0
        keepExtra(from: p)
    }

    var name: SyncRecordName {
        SyncRecordName(kind: Self.spec.kind, naturalKey: SyncNaturalKeys.roundKey(
            date: date, topic: topic, counts: [pairCount, firstTryCount, durationSeconds]))
    }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("date", date)
        f.set("topic", topic)
        f.set("pairCount", pairCount)
        f.set("firstTryCount", firstTryCount)
        f.set("durationSeconds", durationSeconds)
        return f.payload
    }

    /// Found by its topic; listed by date.
    var index: RecordIndex {
        RecordIndex(naturalKey: topic, sort: date.timeIntervalSinceReferenceDate)
    }
}

// MARK: - Tallies

nonisolated extension KarteiRecord {
    /// As iOS's `GameStatSync.tallyData`: the flattened counters, with answers merged down to 0 or
    /// below dropped.
    static func gameTally(_ p: SyncPayload, _ key: String) -> [String: Int] {
        (p.json(key)?.objectValue ?? [:])
            .compactMapValues { $0.int64Value.map { Int($0) } }
            .filter { $0.value > 0 }
    }

    /// As iOS's `GameStatSync.tallyJSON`: nil when there is no tally yet.
    static func gameTallyJSON(_ tally: [String: Int]) -> SyncJSON? {
        tally.isEmpty ? nil : SyncJSON.object(tally.mapValues { SyncJSON.int(Int64($0)) })
    }
}
