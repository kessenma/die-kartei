import Foundation
import Testing
@testable import DieKarteiCore

/// A card for the tests: only the scheduler's fields and the word.
final class FakeCard: ReviewableCard {
    let germanWord: String
    let article: String?
    var sortOrder = 0
    var easeFactor = 2.5
    var interval = 1
    var repetitions = 1
    var nextReviewDate: Date?
    var totalReviews = 1
    var lapses = 0
    var leitnerBox = 0

    init(_ word: String, article: String? = nil, due: Date?) {
        germanWord = word
        self.article = article
        nextReviewDate = due
    }

    func noteReview(correct: Bool, at now: Date) {}
}

/// Spaced re-encounter in a chat (`DueWordReview`), as iOS's tracker and Android's chat use it.
@MainActor
@Suite struct DueWordReviewTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func day(_ n: Double) -> Date { now.addingTimeInterval(n * 86_400) }

    @Test("Picks scheduled, past-due cards, deck first, most overdue first, then the library")
    func pick() {
        let deckOld = FakeCard("Tisch", article: "der", due: day(-5))
        let deckNew = FakeCard("Lampe", article: "die", due: day(-1))
        let deckLater = FakeCard("Haus", article: "das", due: day(3))
        let never = FakeCard("Stuhl", article: "der", due: nil)
        let library = FakeCard("abgeben", due: day(-9))
        let picked = DueWordReview<FakeCard>.pick(deckCards: [deckNew, deckLater, never, deckOld],
                                                  libraryCards: [library, deckOld], topUp: true, now: now)
        #expect(picked.map(\.germanWord) == ["Tisch", "Lampe", "abgeben"])
        let deckOnly = DueWordReview<FakeCard>.pick(deckCards: [deckNew, deckOld], libraryCards: [library],
                                                    topUp: false, now: now)
        #expect(deckOnly.map(\.germanWord) == ["Tisch", "Lampe"])
        let capped = DueWordReview<FakeCard>.pick(deckCards: [], libraryCards: (0..<12).map { FakeCard("w\($0)", due: day(-1)) },
                                                  topUp: true, now: now)
        #expect(capped.count == DueWordReview<FakeCard>.wordCap)
    }

    @Test("A turn that uses a due word correctly advances that card, once")
    func registerTurn() {
        let tisch = FakeCard("Tisch", article: "der", due: day(-2))
        let lampe = FakeCard("Lampe", article: "die", due: day(-2))
        var saved: [[String]] = []
        let review = DueWordReview(pending: [tisch, lampe]) { saved.append($0.map(\.germanWord)) }
        #expect(review.dueDisplayWords == ["der Tisch", "die Lampe"])

        #expect(review.registerTurn(text: "Das ist ein Stuhl.", correctedText: nil) == [])
        #expect(review.registerTurn(text: "Der Tisch ist groß.", correctedText: nil) == ["Tisch"])
        #expect((tisch.nextReviewDate ?? .distantPast) > Date(), "rated Good: scheduled ahead")
        #expect(saved == [["Tisch"]])
        #expect(review.registerTurn(text: "Der Tisch!", correctedText: nil) == [], "only once a chat")
        #expect(review.dueDisplayWords == ["die Lampe"])
        #expect(review.reviewedWords == ["Tisch"])
    }

    @Test("A word the correction rewrote isn't credited")
    func correctedAway() {
        let lampe = FakeCard("Lampe", article: "die", due: day(-2))
        let review = DueWordReview(pending: [lampe]) { _ in }
        #expect(review.registerTurn(text: "Ich habe eine Lampe gekauft.", correctedText: "Ich habe ein Licht gekauft.") == [])
        #expect(lampe.nextReviewDate == day(-2))
        #expect(review.registerTurn(text: "Ich mag die Lampe.", correctedText: "Ich mag die Lampe sehr.") == ["Lampe"])
    }
}
