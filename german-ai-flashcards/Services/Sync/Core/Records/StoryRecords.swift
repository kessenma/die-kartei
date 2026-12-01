import Foundation

// StudyStory, StoryReadingSession and StoryQuizAttempt as plain values. Field names, encodings and
// merge rules follow `StudyStoryCodec` / `StoryReadingSessionCodec` / `StoryQuizAttemptCodec`
// (Codecs/StoryCodecs.swift); defaults for a missing field follow the models' inits. The story's
// blobs (questions, glossary, speakers, pictures, lookups, key points) are kept as the parsed JSON
// the codec writes: this file also builds in KarteiSyncCore, which can't see the story types.
// StudyStoryRecord+Facts.swift reads and writes them as those types.

/// A story (`StudyStory`): its text, questions and glossary, and the learner's marks on it.
nonisolated struct StudyStoryRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.studyStory }

    var id: UUID
    var createdAt: Date
    var title: String
    var topic: String
    var levelRaw: String
    var genreRaw: String? = nil
    var storyText = ""
    var englishText: String? = nil
    var glossaryJSON: SyncJSON? = nil
    var questionsJSON: SyncJSON? = nil
    var speakersJSON: SyncJSON? = nil
    var imagesJSON: SyncJSON? = nil
    var macPictureRequest: SyncJSON? = nil
    var macPictureResult: SyncJSON? = nil
    /// `.set` on `german` (lowercased): looked-up words merge word by word.
    var lookupsJSON: SyncJSON? = nil
    var modelRaw: String? = nil
    var deckIDRaw: String? = nil
    /// `.or`: a story is only written once it's complete; a running one stays off the store.
    var generationComplete = false
    /// `.max`: the better quiz on either device.
    var bestScore: Int? = nil
    var lastStudiedAsListening = false
    var keyPointsJSON: SyncJSON? = nil
    var easyReading = false
    var extra: SyncPayload = [:]

    /// A new story, as `StudyStory(topic:level:genre:)` starts one.
    init(id: UUID = UUID(), topic: String, levelRaw: String, genreRaw: String, createdAt: Date = Date()) {
        self.id = id
        self.createdAt = createdAt
        self.title = topic
        self.topic = topic
        self.levelRaw = levelRaw
        self.genreRaw = genreRaw
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        createdAt = p.date("createdAt") ?? Date(timeIntervalSinceReferenceDate: 0)
        topic = p.string("topic") ?? ""
        title = p.string("title") ?? topic
        levelRaw = p.string("levelRaw") ?? "A2"
        genreRaw = p.string("genreRaw")
        if let v = p.string("storyText") { storyText = v }
        englishText = p.string("englishText")
        glossaryJSON = p.json("glossary")
        questionsJSON = p.json("questions")
        speakersJSON = p.json("speakers")
        imagesJSON = p.json("images")
        macPictureRequest = p.json("macPictureRequest")
        macPictureResult = p.json("macPictureResult")
        lookupsJSON = p.json("lookups")
        modelRaw = p.string("modelRaw")
        deckIDRaw = p.string("deckIDRaw")
        if let v = p.bool("generationComplete") { generationComplete = v }
        bestScore = p.int("bestScore")
        if let v = p.bool("lastStudiedAsListening") { lastStudiedAsListening = v }
        keyPointsJSON = p.json("keyPoints")
        if let v = p.bool("easyReading") { easyReading = v }
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("createdAt", createdAt)
        f.set("title", title)
        f.set("topic", topic)
        f.set("levelRaw", levelRaw)
        f.set("genreRaw", genreRaw)
        f.set("storyText", storyText)
        f.set("englishText", englishText)
        f.set("glossary", json: glossaryJSON)
        f.set("questions", json: questionsJSON)
        f.set("speakers", json: speakersJSON)
        f.set("images", json: imagesJSON)
        f.set("macPictureRequest", json: macPictureRequest)
        f.set("macPictureResult", json: macPictureResult)
        f.set("lookups", json: lookupsJSON)
        f.set("modelRaw", modelRaw)
        f.set("deckIDRaw", deckIDRaw)
        f.set("generationComplete", generationComplete)
        f.set("bestScore", bestScore)
        f.set("lastStudiedAsListening", lastStudiedAsListening)
        f.set("keyPoints", json: keyPointsJSON)
        f.set("easyReading", easyReading)
        return f.payload
    }

    /// Listed newest first, as iOS's story list sorts them.
    var index: RecordIndex { RecordIndex(sort: createdAt.timeIntervalSinceReferenceDate) }
}

/// One stretch of reading or listening (`StoryReadingSession`). Append-only.
nonisolated struct StoryReadingSessionRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.storyReadingSession }

    var id: UUID
    var date: Date
    /// The story's id; a plain id, the row outlives its story.
    var storyID: UUID
    var storyTitle: String
    var levelRaw: String
    var seconds: Int
    var wasListening: Bool
    var lookups: Int
    var wordsSaved: Int
    var wordsRead = 0
    var extra: SyncPayload = [:]

    init(id: UUID = UUID(), storyID: UUID, storyTitle: String, levelRaw: String, seconds: Int,
         wasListening: Bool, lookups: Int, wordsSaved: Int, date: Date = Date()) {
        self.id = id
        self.date = date
        self.storyID = storyID
        self.storyTitle = storyTitle
        self.levelRaw = levelRaw
        self.seconds = seconds
        self.wasListening = wasListening
        self.lookups = lookups
        self.wordsSaved = wordsSaved
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        date = p.date("date") ?? Date(timeIntervalSinceReferenceDate: 0)
        storyID = p.uuid("storyID") ?? UUID()
        storyTitle = p.string("storyTitle") ?? ""
        levelRaw = p.string("levelRaw") ?? ""
        seconds = p.int("seconds") ?? 0
        wasListening = p.bool("wasListening") ?? false
        lookups = p.int("lookups") ?? 0
        wordsSaved = p.int("wordsSaved") ?? 0
        wordsRead = p.int("wordsRead") ?? 0
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("date", date)
        f.set("storyID", storyID)
        f.set("storyTitle", storyTitle)
        f.set("levelRaw", levelRaw)
        f.set("seconds", seconds)
        f.set("wasListening", wasListening)
        f.set("lookups", lookups)
        f.set("wordsSaved", wordsSaved)
        f.set("wordsRead", wordsRead)
        return f.payload
    }

    /// Found by its story; listed by date.
    var index: RecordIndex {
        RecordIndex(naturalKey: storyID.uuidString, sort: date.timeIntervalSinceReferenceDate)
    }
}

/// One finished comprehension quiz (`StoryQuizAttempt`). Append-only.
nonisolated struct StoryQuizAttemptRecord: KarteiRecord {
    static var spec: SyncKindSpec { SyncKinds.storyQuizAttempt }

    var id: UUID
    var date: Date
    var storyID: UUID
    var storyTitle: String
    var levelRaw: String
    var questionCount: Int
    var correctCount: Int
    var durationSeconds: Int
    var wasListening: Bool
    var writtenCount: Int
    var extra: SyncPayload = [:]

    init(id: UUID = UUID(), storyID: UUID, storyTitle: String, levelRaw: String, questionCount: Int,
         correctCount: Int, durationSeconds: Int, wasListening: Bool, writtenCount: Int, date: Date = Date()) {
        self.id = id
        self.date = date
        self.storyID = storyID
        self.storyTitle = storyTitle
        self.levelRaw = levelRaw
        self.questionCount = questionCount
        self.correctCount = correctCount
        self.durationSeconds = durationSeconds
        self.wasListening = wasListening
        self.writtenCount = writtenCount
    }

    init(payload p: SyncPayload) {
        id = p.uuid("id") ?? UUID()
        date = p.date("date") ?? Date(timeIntervalSinceReferenceDate: 0)
        storyID = p.uuid("storyID") ?? UUID()
        storyTitle = p.string("storyTitle") ?? ""
        levelRaw = p.string("levelRaw") ?? ""
        questionCount = p.int("questionCount") ?? 0
        correctCount = p.int("correctCount") ?? 0
        durationSeconds = p.int("durationSeconds") ?? 0
        wasListening = p.bool("wasListening") ?? false
        writtenCount = p.int("writtenCount") ?? 0
        keepExtra(from: p)
    }

    var name: SyncRecordName { SyncRecordName(kind: Self.spec.kind, id: id) }

    var fields: SyncPayload {
        var f = SyncFields()
        f.set("id", id)
        f.set("date", date)
        f.set("storyID", storyID)
        f.set("storyTitle", storyTitle)
        f.set("levelRaw", levelRaw)
        f.set("questionCount", questionCount)
        f.set("correctCount", correctCount)
        f.set("durationSeconds", durationSeconds)
        f.set("wasListening", wasListening)
        f.set("writtenCount", writtenCount)
        return f.payload
    }

    /// Found by its story; listed by date.
    var index: RecordIndex {
        RecordIndex(naturalKey: storyID.uuidString, sort: date.timeIntervalSinceReferenceDate)
    }
}
