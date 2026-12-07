//
//  AndroidGoldenTests.swift
//  german-ai-flashcardsTests
//
//  iOS reads what Android writes (database plan step 10). `android_golden.json` holds the
//  records a two-day study session left on Android, made by the Android stores themselves
//  (DieKarteiAndroid `AndroidGoldenTests`, which fails if Android starts writing something
//  else). Here each record goes in the way iOS sync applies a server copy: `insert` for new
//  ones, parents first, then `find` + `update` for the later versions. The rows iOS ends up
//  with must read back as exactly what Android has (`known`), and hang together: cards in their
//  decks, the session result on its deck, messages in their chat.
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct AndroidGoldenTests {
    static let goldenURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("DieKarteiAndroid/Tests/KarteiStoreTests/android_golden.json")

    struct Entry {
        let name: SyncRecordName
        let payload: SyncPayload
        let known: SyncPayload
    }

    /// Synced kinds Android writes now but `android_golden.json` (2026-11-28) predates. Regenerate
    /// the golden from a session that touches them (DieKarteiAndroid `AndroidGoldenTests`) and
    /// empty this list.
    static let notYetInGolden: Set<String> = [
        "ArticleWordStat", "ArticleRound", "PrepositionRound", "PrepositionStat", "MatchingRound",
        "MatchingPairStat", "HoerenRound", "StudyStory", "StoryQuizAttempt", "StoryReadingSession",
        "JournalEntry", "ClassCourse", "ClassEntry", "ClassMaterial", "JobPosting", "Song",
    ]

    static func entries(_ key: String) throws -> [Entry] {
        let golden = try #require(SyncJSON(data: Data(contentsOf: goldenURL)).objectValue)
        return try (golden[key]?.arrayValue ?? []).map {
            Entry(name: try #require($0["name"]?.stringValue.flatMap(SyncRecordName.init)),
                  payload: try #require($0["payload"]?.objectValue),
                  known: try #require($0["known"]?.objectValue))
        }
    }

    @Test func iOSTakesInWhatAndroidWrote() throws {
        let context = ModelContext(ModelContainer.inMemory(SyncGoldenTests.models))
        let records = try Self.entries("records")
        let updates = try Self.entries("updates")
        // Every kind Android writes (the spine and the Kasus/archive kinds). The golden is from
        // 2026-11-28; the kinds parity tasks 5.x-8.x added since are listed, so a new synced model
        // still fails here until it's either in a regenerated golden or in this list.
        #expect(Set(records.map(\.name.kind)) ==
                Set(SyncGoldenTests.models.map { String(describing: $0) }).subtracting(Self.notYetInGolden))

        for entry in records {
            let handler = try #require(SyncRegistry.byKind[entry.name.kind], "\(entry.name.kind)")
            let model = try #require(handler.insert(entry.payload, name: entry.name, in: context), "\(entry.name) didn't insert")
            #expect(handler.recordName(for: model) == entry.name)
            #expect(handler.known(model) == entry.known, "\(entry.name) reads back differently on iOS")
        }
        try context.save()

        for entry in updates {
            let handler = try #require(SyncRegistry.byKind[entry.name.kind])
            let model = try #require(handler.find(entry.name, flat: entry.payload, in: context), "\(entry.name) not found")
            handler.update(model, from: entry.payload, in: context)
            #expect(handler.known(model) == entry.known, "\(entry.name) update reads back differently on iOS")
        }
        try context.save()

        // It hangs together the way the app expects.
        let decks = try context.fetch(FetchDescriptor<SavedDeck>())
        let wortschatz = try #require(decks.first { $0.id == SyncSingletonDecks.wortschatzDeckID })
        #expect(wortschatz.generatorRaw == "goethe-srs")
        #expect(Set(wortschatz.cards.map(\.germanWord)) == ["der Hund", "Sie"])
        let hund = try #require(wortschatz.cards.first { $0.germanWord == "der Hund" })
        #expect(hund.totalReviews == 2)
        #expect(hund.id == SyncSingletonDecks.cardID(deckID: wortschatz.id, germanWord: "der Hund"))

        let cafe = try #require(decks.first { $0.topic == "Im Café" })
        #expect(cafe.cards.sorted { $0.sortOrder < $1.sortOrder }.map(\.germanWord) == ["der Kaffee", "bestellen", "die Rechnung"])
        let result = try #require(cafe.quizResults.first)
        #expect(cafe.quizResults.count == 1)
        #expect(result.studyModeRaw == FlashcardStyle.anki.rawValue)
        #expect(result.correctCount == 2 && result.totalCards == 3 && result.incorrectCardIndices == [0])

        let chat = try #require(try context.fetch(FetchDescriptor<ChatConversation>()).first)
        let messages = chat.messages.sorted { $0.sortOrder < $1.sortOrder }
        #expect(messages.map(\.text) == ["Hallo! Was darf es sein?", "Ich möchte ein Kaffee.", "Sonst noch etwas?"])
        #expect(messages[1].correctedText == "Ich möchte einen Kaffee.")

        let days = try context.fetch(FetchDescriptor<StudyDay>())
        #expect(days.count == 2)
        #expect(days.map(\.cardsReviewed).sorted() == [1, 5])
        #expect(try context.fetch(FetchDescriptor<ArchivedMemoryItem>()).count == 1)
    }
}
