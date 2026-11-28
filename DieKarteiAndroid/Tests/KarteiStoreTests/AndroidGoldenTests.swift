//
//  AndroidGoldenTests.swift
//  KarteiStoreTests
//
//  What Android writes, for iOS to read (database plan step 10). A study session runs through
//  the Android stores (the code the app calls), and every record it leaves is written to
//  `android_golden.json`: `payload` as a sync transport hands it to iOS's applier (the pending
//  copy, flattened), `known` as Android keeps it.
//  `records` holds each record's first version, `updates` the later versions of records the
//  session changed again. iOS's `AndroidGoldenTests` applies them through the codecs
//  (`insert`, then `find` + `update`) and checks nothing changes on the way.
//
//  Changed what Android writes on purpose? Regenerate, review the diff, then run the iOS test:
//    ANDROID_GOLDEN_WRITE=1 swift test --package-path DieKarteiAndroid --filter AndroidGolden
//

import Foundation
import Testing
@testable import DieKarteiCore
@testable import KarteiStore

/// The card the shared scheduler works on, as the app's `StudyCard`.
@MainActor
private final class GoldenStudyCard: SRSCardState {
    var record: CardRecord
    init(_ record: CardRecord) { self.record = record }
    var sortOrder: Int { record.sortOrder }
    var easeFactor: Double { get { record.easeFactor } set { record.easeFactor = newValue } }
    var interval: Int { get { record.interval } set { record.interval = newValue } }
    var repetitions: Int { get { record.repetitions } set { record.repetitions = newValue } }
    var nextReviewDate: Date? { get { record.nextReviewDate } set { record.nextReviewDate = newValue } }
    var totalReviews: Int { get { record.totalReviews } set { record.totalReviews = newValue } }
    var lapses: Int { get { record.lapses } set { record.lapses = newValue } }
    var leitnerBox: Int { get { record.leitnerBox } set { record.leitnerBox = newValue } }
    func noteReview(correct: Bool, at now: Date) { record.noteReview(correct: correct, at: now) }
}

@MainActor
@Suite struct AndroidGoldenTests {
    static let goldenURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("android_golden.json")

    /// Parents before children, so iOS can insert in file order.
    static let kindOrder = ["SavedDeck", "SavedCard", "QuizResult", "StudyDay", "LearnerProfile",
                            "ChatConversation", "ChatMessage", "LearnedPhrase", "KasusRound", "ArchivedMemoryItem"]

    static func t(_ s: Double) -> Date { Date(timeIntervalSinceReferenceDate: s) }
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()
    static let day1 = t(817_000_000)          // a morning in Berlin
    static let day2 = t(817_090_000)          // the next day
    static let importedDeckID = UUID(uuidString: "A0D1E5C0-0000-4000-8000-00000000CAFE")!
    static let chatID = UUID(uuidString: "C4A70000-0000-4000-8000-000000000001")!
    static let phraseID = UUID(uuidString: "F4A5E000-0000-4000-8000-000000000001")!

    // MARK: The session

    private static func rate(_ card: CardRecord, _ rating: AnkiRating, at now: Date, in store: RecordStore) throws -> CardRecord {
        let study = GoldenStudyCard(card)
        SRSScheduling.apply(rating: rating, to: study, now: now, calendar: calendar)
        try store.put(study.record, now: now)
        return study.record
    }

    /// A deck from iOS, as its `.kartei` file arrives: encoded, decoded, taken in with Replace.
    private static func importedDeck() throws -> (deck: DeckRecord, cards: [CardRecord]) {
        var deck = DeckRecord(id: importedDeckID, topic: "Im Café", generatorRaw: "gemma-4-e4b", createdAt: t(816_900_000))
        deck.wordCount = 3
        deck.includeExamples = true
        deck.selectedTenses = ["Präsens"]
        let words = [("der Kaffee", "the coffee", "noun", "der"), ("bestellen", "to order", "verb", nil),
                     ("die Rechnung", "the bill", "noun", "die")]
        let cards = words.enumerated().map { i, w in
            var c = CardRecord(id: UUID(), deck: deck.id, germanWord: w.0, englishTranslation: w.1, sortOrder: i)
            c.wordType = w.2
            c.article = w.3
            c.exampleSentence = i == 0 ? "Einen Kaffee, bitte." : nil
            return c
        }
        let envelope = try #require(DeckTransferRecords.envelope(deck: deck, cards: cards,
                                                                 app: .init(name: "Die Kartei"), exportedAt: t(816_950_000)))
        let file = try DeckTransferFormat.decode(DeckTransferFormat.encode(envelope))
        return DeckTransferRecords.records(from: file, mode: .replace)
    }

    private static func chat() -> (MemoryChatRecord, ChatConversationRecord) {
        var config = ConversationConfig(model: MLXModel.allCases.first!)
        config.inputMode = .speak
        config.mode = .scenario
        config.scenario = ConversationScenario.allCases.first
        let base = ChatConversationRecord(id: chatID, setup: ChatSetup(config: config), createdAt: day1)
        let memory = MemoryChatRecord(id: chatID, inputMode: .speak)
        memory.updatedAt = day1
        let hello = MemoryChatMessage(id: UUID(uuidString: "C4A70000-0000-4000-8000-0000000000A1")!,
                                      role: .assistant, text: "Hallo! Was darf es sein?", sortOrder: 0, createdAt: day1)
        let reply = MemoryChatMessage(id: UUID(uuidString: "C4A70000-0000-4000-8000-0000000000B1")!,
                                      role: .user, text: "Ich möchte ein Kaffee.", sortOrder: 1, createdAt: day1 + 20)
        reply.correctedText = "Ich möchte einen Kaffee."
        reply.correctionNote = "der Kaffee → einen (Akkusativ)"
        memory.messages = [hello, reply]
        return (memory, base)
    }

    /// Two days on an Android phone. Returns the flattened records after day 1 and at the end.
    static func session() throws -> (first: [Entry], last: [Entry]) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("kartei-golden-\(UUID().uuidString)")
        let store = RecordStore(database: try KarteiDatabase(url: dir.appendingPathComponent("kartei.sqlite")), replica: "android-golden")

        // Day 1. Wortschatz: the deck (as StudyStore makes it on first launch), two words rated.
        let card: (String) -> CardRecord? = { word in
            switch word {
            case "der Hund": CardRecord.wortschatz(word: word, translation: "the dog", wordType: "noun", article: "der", example: "Der Hund bellt.", sortOrder: 41)
            case "Sie": CardRecord.wortschatz(word: word, translation: "you (formal)", wordType: nil, article: nil, example: nil, sortOrder: 7)
            default: nil
            }
        }
        _ = try WortschatzMigration.run(blob: nil, into: store, deck: DeckRecord.wortschatz(wordCount: 2825, createdAt: day1),
                                        card: card, now: day1)
        let hund = try rate(try #require(card("der Hund")), .good, at: day1 + 60, in: store)
        _ = try rate(try #require(card("Sie")), .again, at: day1 + 70, in: store)
        try store.recordStudy(.cards(2), seconds: 45, now: day1 + 70, calendar: calendar)
        try store.recordNewWords(2, now: day1 + 70, calendar: calendar)

        // A deck from iOS, an Anki session on it, and its result (Kaffee missed, then known).
        let imported = try importedDeck()
        try store.transaction {
            try store.put(imported.deck, now: day1 + 100)
            try store.put(imported.cards, now: day1 + 100)
        }
        let ratings: [AnkiRating] = [.again, .good, .easy]
        for (c, r) in zip(imported.cards, ratings) { _ = try rate(c, r, at: day1 + 200, in: store) }
        let tally = AnkiSessionRules.tally(dueCount: 3, lapses: [0])
        try store.put(QuizResultRecord.cardSession(
            deck: imported.deck.id, correct: tally.correct, total: tally.total, missed: tally.missed, seconds: 130,
            mode: .anki, ankiRatings: AnkiSessionRules.firstRatings([0: .good, 1: .good, 2: .easy], lapses: [0]),
            subDeckLabel: nil, date: day1 + 230, id: UUID(uuidString: "0B5E5510-0000-4000-8000-000000000001")!), now: day1 + 230)
        try store.recordStudy(.cards(3), seconds: 130, now: day1 + 230, calendar: calendar)

        // A chat with the tutor, its memory, a saved phrase, a grammar lesson read.
        let (memory, base) = chat()
        memory.saveVocab(german: "die Rechnung", english: "the bill")
        memory.durationSeconds = 240
        _ = try store.saveChat(memory, base: base, now: day1 + 600)
        try store.applySession(summaryRaw: "WEAK: akkusativ", lines: [
            SessionLine(isUser: true, text: "Ich möchte ein Kaffee.", correctedText: "Ich möchte einen Kaffee."),
            SessionLine(isUser: false, text: "Gern!", correctedText: nil),
        ], savedVocab: [SavedVocabItem(german: "die Rechnung", english: "the bill")], wordsPracticed: ["Kaffee"],
           now: day1 + 600, calendar: calendar)
        try store.recordStudyTime(.conversation, seconds: 240, now: day1 + 600, calendar: calendar)
        try store.savePhrase(LearnedPhraseRecord(id: phraseID, german: "Sonst noch etwas?", english: "Anything else?",
                                                 createdAt: day1 + 650), now: day1 + 650)
        try store.recordLessonRead(topicKey: "akkusativ", seconds: 95, now: day1 + 700, calendar: calendar)
        let first = try snapshot(store)

        // Day 2: the same word again, the chat goes on, the phrase comes up, the memory fills up
        // and archives its oldest word.
        _ = try rate(hund, .good, at: day2, in: store)
        try store.recordStudy(.cards(1), seconds: 15, now: day2, calendar: calendar)
        memory.messages.append(MemoryChatMessage(id: UUID(uuidString: "C4A70000-0000-4000-8000-0000000000A2")!,
                                                 role: .assistant, text: "Sonst noch etwas?", sortOrder: 2, createdAt: day2))
        memory.durationSeconds = 300
        memory.updatedAt = day2
        _ = try store.saveChat(memory, base: base, now: day2)
        try store.markSurfaced([phraseID], at: day2)
        try store.updateLearnerMemory(now: day2) {
            $0.vocab = (0..<LearnerMemory.vocabCap).map {
                VocabTouch(german: "Wort\($0)", english: "", lastSeen: t(816_000_000 + Double($0)), timesUsed: 1)
            }
            return []
        }
        try store.updateLearnerMemory(now: day2 + 10) { $0.noteVocabEncounters([("Katze", "cat")], now: day2 + 10) }
        return (first, try snapshot(store))
    }

    struct Entry {
        let name: SyncRecordName
        /// What a transport hands iOS's applier: the pending copy, flattened (empty fields left out).
        let sent: SyncPayload
        /// Android's full record (`KarteiRecord.payload`, iOS's `known` shape).
        let known: SyncPayload
    }

    /// Every record, parents first.
    static func snapshot(_ store: RecordStore) throws -> [Entry] {
        let rows = try store.database.context.selectAll(sql: "SELECT kind, id, payload FROM record ORDER BY parent, sort, updated_at, id")
        var out: [Entry] = []
        for row in rows {
            guard case .text(let kind) = row[0], case .text(let id) = row[1], let uuid = UUID(uuidString: id),
                  case .blob(let stored) = row[2], let known = try SyncJSON(data: stored).objectValue else { continue }
            let name = SyncRecordName(kind: kind, id: uuid)
            let spec = try #require(SyncKinds.byKind[kind], "\(kind) isn't a synced kind")
            let copies = try #require(store.copies(of: name))
            let sent = SyncMerge.flatten(try #require(copies.pending ?? copies.server), spec: spec)
            // The copy only leaves out what's empty; everything it carries is what the store keeps.
            for (key, value) in sent {
                #expect(known[key] == value, "\(name).\(key)")
            }
            for (key, value) in known where sent[key] == nil {
                #expect(value == .null || value == .int(0) || value == .object([:]), "\(name).\(key) missing from the copy")
            }
            out.append(Entry(name: name, sent: sent, known: known))
        }
        return out.sorted { order($0.name) < order($1.name) }
    }

    static func order(_ name: SyncRecordName) -> Int { kindOrder.firstIndex(of: name.kind) ?? 99 }

    static func document() throws -> SyncJSON {
        let (first, last) = try session()
        let firstByName = Dictionary(uniqueKeysWithValues: first.map { ($0.name.description, $0) })
        var records = first
        for entry in last where firstByName[entry.name.description] == nil { records.append(entry) }
        records.sort { order($0.name) < order($1.name) }
        let updates = last.filter { entry in
            firstByName[entry.name.description].map { $0.known != entry.known } ?? false
        }
        func entries(_ list: [Entry]) -> SyncJSON {
            .array(list.map { .object(["kind": .string($0.name.kind), "name": .string($0.name.description),
                                       "payload": .object($0.sent), "known": .object($0.known)]) })
        }
        return .object(["records": entries(records), "updates": entries(updates)])
    }

    /// Ids made fresh on each run (imported cards, the archive entry, the lesson round) become
    /// placeholders, numbered in order of appearance; everything else must match exactly.
    static func normalized(_ json: SyncJSON) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let text = String(decoding: try encoder.encode(json), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}")
        var seen: [String: String] = [:]
        var out = ""
        var last = text.startIndex
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            let range = Range(match.range, in: text)!
            let id = String(text[range])
            let placeholder = seen[id] ?? "uuid-\(seen.count)"
            seen[id] = placeholder
            out += text[last..<range.lowerBound] + placeholder
            last = range.upperBound
        }
        return out + text[last...]
    }

    @Test("Android's records are the ones in android_golden.json (iOS reads that file)")
    func androidWritesTheGoldenRecords() throws {
        let document = try Self.document()
        if ProcessInfo.processInfo.environment["ANDROID_GOLDEN_WRITE"] == "1" {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(document).write(to: Self.goldenURL)
        }
        let golden = try SyncJSON(data: Data(contentsOf: Self.goldenURL))
        #expect(try Self.normalized(golden) == Self.normalized(document),
                "Android writes something else now: regenerate android_golden.json (see the header) and rerun iOS's AndroidGoldenTests")

        let records = document["records"]?.arrayValue ?? []
        let kinds = Set(records.compactMap { $0["kind"]?.stringValue })
        #expect(kinds == Set(Self.kindOrder), "every synced kind Android writes is in the file")
        #expect(Set((document["updates"]?.arrayValue ?? []).compactMap { $0["kind"]?.stringValue })
                == ["SavedCard", "LearnerProfile", "ChatConversation", "LearnedPhrase"])
    }
}
