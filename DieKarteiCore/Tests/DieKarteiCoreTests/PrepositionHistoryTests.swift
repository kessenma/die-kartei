import Foundation
import Testing
@testable import DieKarteiCore

/// The Präpositionen drill's history and the verb review box as Android runs them: the shared
/// fold (`PrepositionStatFacts`), the round rules and the box's queue over records, against the
/// rows iOS stores (`sync_golden.json`).
@MainActor
@Suite struct PrepositionHistoryTests {
    let now = Date(timeIntervalSinceReferenceDate: 816_900_000)

    init() {
        // The bundled lists come from the app's Resources folder (as in DieKarteiCoreTests).
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    func outcome(_ word: String, _ governs: PrepositionCase, firstTry: Bool, wrong: PrepositionCase? = nil)
        -> PrepositionAnswerOutcome {
        PrepositionAnswerOutcome(word: word, governs: governs, meaning: "m", firstTry: firstTry, wrongPick: wrong)
    }

    @Test func aStatFoldsAnswersAsIOSDoes() {
        var stat = PrepositionStatRecord(key: "mit", word: "mit", caseRaw: "dativ", meaning: "with, by", lastSeenAt: now)
        #expect(stat.fold(outcome("mit", .dativ, firstTry: true), now: now) == nil)
        #expect(stat.timesSeen == 1 && stat.firstTryStreak == 1)

        let first = stat.fold(outcome("mit", .dativ, firstTry: false, wrong: .akkusativ), now: now)
        #expect(first?.timesMissed == 1)
        #expect(first?.repeatedWrongCase == nil, "one wrong pick isn't a pattern yet")
        #expect(!stat.isTricky)

        let second = stat.fold(outcome("mit", .dativ, firstTry: false, wrong: .akkusativ), now: now)
        #expect(second?.repeatedWrongCase == .akkusativ)
        #expect(stat.isTricky && stat.firstTryStreak == 0 && stat.lastMissedAt == now)
        #expect(stat.wrongPicks == ["akkusativ": 2])

        // Three first tries in a row graduate it.
        for _ in 0..<PrepositionService.graduationStreak { _ = stat.fold(outcome("mit", .dativ, firstTry: true), now: now) }
        #expect(!stat.isTricky)
    }

    @Test func theGoldenStatReadsAndFolds() {
        let full = PrepositionStatRecord(payload: SyncRecordTests.golden("PrepositionStat", "full"))
        #expect(full.wrongPicks == ["akkusativ": 2, "genitiv": 1])
        #expect(full.topWrongPick == .akkusativ)
        #expect(full.isTricky, "missed 3 times, streak 1")

        let bare = PrepositionStatRecord(key: "verb:warten auf", word: "warten auf", caseRaw: "akkusativ",
                                         meaning: "to wait for", lastSeenAt: SyncRecordTests.t(816_900_100))
        #expect(bare.payload == SyncRecordTests.golden("PrepositionStat", "bare"))
        let round = PrepositionRoundRecord(date: SyncRecordTests.t(816_900_200), topic: "All Prepositions",
                                           questionCount: 10, firstTryCount: 8, durationSeconds: 75)
        #expect(round.payload == SyncRecordTests.golden("PrepositionRound", "full"))
        #expect(round.name.description == SyncRecordTests.records.first { $0.kind == "PrepositionRound" }?.name)
    }

    @Test func roundRules() {
        func round(_ q: Int, _ hits: Int, _ seconds: Int) -> PrepositionRoundRecord {
            PrepositionRoundRecord(date: now, topic: "t", questionCount: q, firstTryCount: hits, durationSeconds: seconds)
        }
        let perfect = PrepositionRoundResult(
            outcomes: (0..<4).map { _ in outcome("mit", .dativ, firstTry: true) }, durationSeconds: 30)
        #expect(PrepositionRoundRules.isPersonalBest(perfect, prior: [PrepositionRoundRecord]()))
        #expect(PrepositionRoundRules.isPersonalBest(perfect, prior: [round(4, 4, 40), round(4, 3, 10)]),
                "an imperfect round's time doesn't count")
        #expect(!PrepositionRoundRules.isPersonalBest(perfect, prior: [round(4, 4, 25)]))

        #expect(PrepositionRoundRules.recentAccuracy([PrepositionRoundRecord]()) == nil)
        #expect(PrepositionRoundRules.recentAccuracy([round(10, 8, 1), round(10, 5, 1)]) == 65)

        var a = PrepositionStatRecord(key: "a", word: "a", caseRaw: "dativ", meaning: "", lastSeenAt: now)
        a.timesMissed = 2
        var b = a
        b.key = "b"
        b.timesMissed = 4
        var c = a
        c.key = "c"
        c.timesMissed = 5
        c.firstTryStreak = 3
        #expect(PrepositionRoundRules.tricky([a, b, c]).map(\.key) == ["b", "a"])
    }

    @Test func verbRoundsAndBox() throws {
        let session = try #require(VerbPrepositionService.caseSession(count: 10, trickyKeys: nil))
        #expect(session.questionCount == 10 && session.answerCases == [.akkusativ, .dativ])
        #expect(session.statKeyPrefix == VerbPrepositionService.statKeyPrefix)
        #expect(VerbPrepositionService.isVerbTopic(session.topic))

        let pairs = VerbPrepositionService.all()
        let tricky = Set(pairs.prefix(3).map(VerbPrepositionService.statKey(for:)))
        let biased = try #require(VerbPrepositionService.caseSession(count: 6, trickyKeys: tricky))
        #expect(Set(biased.questions.map(\.word)).isSuperset(of: Set(pairs.prefix(3).map(\.verb))),
                "up to half the round is the tricky ones")

        #expect(!VerbPrepositionService.lueckentextCategory().exercises.isEmpty)
        #expect(VerbPrepositionService.falleCategory().exercises.count == VerbPrepositionService.falle().count)

        // The box as records: all new until rated, then due first.
        var cards = pairs.enumerated().map { VerbPrepositionService.cardRecord($0.element, sortOrder: $0.offset) }
        #expect(VerbPrepositionService.boxCounts([CardRecord]()) == .init(due: 0, new: pairs.count, learned: 0))
        #expect(VerbPrepositionService.reviewQueue(cards, now: now).count == VerbPrepositionService.newPerSession)
        cards[5].nextReviewDate = now.addingTimeInterval(-60)
        cards[5].totalReviews = 1
        let queue = VerbPrepositionService.reviewQueue(cards, now: now)
        #expect(queue.first?.germanWord == pairs[5].verb)
        #expect(VerbPrepositionService.boxCounts(cards, now: now) == .init(due: 1, new: pairs.count - 1, learned: 0))
        #expect(cards.allSatisfy { $0.deck == VerbPrepositionService.deckID })
    }
}
