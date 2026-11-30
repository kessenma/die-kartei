//
//  StudyStoryRecord+Facts.swift
//  german-ai-flashcards
//
//  The story side of the story records (Records/StoryRecords.swift, which the sync engine builds
//  on its own and so can't name story types): a record read through `StudyStoryFacts`, and its
//  blobs written as `StudyStory`'s setters write them (a default `JSONEncoder`, carried as the
//  parsed JSON the codec writes). Android keeps its stories this way; the rows, the filters and the
//  reader read them as they read iOS's `StudyStory`. Foundation only.
//

import Foundation

extension StudyStoryRecord {
    /// A new story, as `StudyStory(topic:level:genre:)` starts one.
    init(topic: String, level: CEFRLevel, genre: StoryGenre, createdAt: Date = Date()) {
        self.init(topic: topic, levelRaw: level.rawValue, genreRaw: genre.rawValue, createdAt: createdAt)
    }

    mutating func setQuestions(_ questions: [StoryQuestion]) { questionsJSON = Self.encoded(questions) }
    mutating func setGlossary(_ entries: [GlossaryEntry]) { glossaryJSON = Self.encoded(entries) }
    mutating func setSpeakers(_ speakers: [StorySpeaker]) { speakersJSON = Self.encoded(speakers) }
    mutating func setImages(_ records: [StoryImageRecord]) { imagesJSON = Self.encoded(records) }
    mutating func setLookups(_ entries: [GlossaryEntry]) { lookupsJSON = Self.encoded(entries) }

    /// `StudyStory.keyPoints`'s setter: nil when empty.
    mutating func setKeyPoints(_ points: [String]) {
        keyPointsJSON = points.isEmpty ? nil : Self.encoded(points)
    }

    /// `StudyStory.recordLookup`.
    mutating func recordLookup(german: String, english: String) {
        guard let entries = GlossaryEntry.lookups(lookups, adding: german, english: english) else { return }
        setLookups(entries)
    }

    static func encoded<T: Encodable>(_ value: T) -> SyncJSON? {
        (try? JSONEncoder().encode(value)).flatMap { try? SyncJSON(data: $0) }
    }

    /// The inverse of `encoded`, and of the codec's base64 fallback for data that wasn't JSON.
    static func decoded<T: Decodable>(_ json: SyncJSON?, as type: T.Type) -> T? {
        guard let json else { return nil }
        if let s = json.stringValue, s.hasPrefix("base64:") {
            return Data(base64Encoded: String(s.dropFirst(7))).flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        return try? JSONDecoder().decode(type, from: json.canonicalData)
    }
}

extension StudyStoryRecord: StudyStoryFacts {
    var questions: [StoryQuestion] { Self.decoded(questionsJSON, as: [StoryQuestion].self) ?? [] }
    var glossary: [GlossaryEntry] { Self.decoded(glossaryJSON, as: [GlossaryEntry].self) ?? [] }
    var speakers: [StorySpeaker] { Self.decoded(speakersJSON, as: [StorySpeaker].self) ?? [] }
    var images: [StoryImageRecord] { Self.decoded(imagesJSON, as: [StoryImageRecord].self) ?? [] }
    var lookups: [GlossaryEntry] { Self.decoded(lookupsJSON, as: [GlossaryEntry].self) ?? [] }
    var keyPoints: [String] { Self.decoded(keyPointsJSON, as: [String].self) ?? [] }
}

extension StoryReadingSessionRecord: StoryReadingFacts {}
extension StoryQuizAttemptRecord: StoryQuizFacts {}

/// A story record being written (StoryWriter.swift): the record in a box, since the writer fills
/// in one story across its steps. Android saves `record` after each step, as iOS saves the model.
@MainActor
final class StoryRecordDraft: StoryDraft {
    var record: StudyStoryRecord

    init(_ record: StudyStoryRecord) { self.record = record }

    var id: UUID { record.id }
    var createdAt: Date { record.createdAt }
    var topic: String { record.topic }
    var levelRaw: String { record.levelRaw }
    var genreRaw: String? { record.genreRaw }
    var questions: [StoryQuestion] { record.questions }
    var glossary: [GlossaryEntry] { record.glossary }
    var speakers: [StorySpeaker] { record.speakers }
    var images: [StoryImageRecord] { record.images }
    var lookups: [GlossaryEntry] { record.lookups }
    var deckIDRaw: String? { record.deckIDRaw }
    var bestScore: Int? { record.bestScore }
    var lastStudiedAsListening: Bool { record.lastStudiedAsListening }
    var easyReading: Bool { record.easyReading }

    var title: String {
        get { record.title }
        set { record.title = newValue }
    }
    var storyText: String {
        get { record.storyText }
        set { record.storyText = newValue }
    }
    var englishText: String? {
        get { record.englishText }
        set { record.englishText = newValue }
    }
    var keyPoints: [String] {
        get { record.keyPoints }
        set { record.setKeyPoints(newValue) }
    }
    var modelRaw: String? {
        get { record.modelRaw }
        set { record.modelRaw = newValue }
    }
    var generationComplete: Bool {
        get { record.generationComplete }
        set { record.generationComplete = newValue }
    }

    func setQuestions(_ questions: [StoryQuestion]) { record.setQuestions(questions) }
    func setGlossary(_ entries: [GlossaryEntry]) { record.setGlossary(entries) }
    func setSpeakers(_ speakers: [StorySpeaker]) { record.setSpeakers(speakers) }
}
