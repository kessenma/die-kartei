import Foundation
import Testing
@testable import DieKarteiCore

/// The flashcard session as iOS's player runs it (`DeckSession`, `LeitnerRules`), shared with
/// Android's player.
@MainActor
@Suite struct DeckSessionTests {
    func advanced(_ session: inout DeckSession, repeatMissed: Bool = true) -> DeckSession.Applied? {
        session.advance(repeatMissed: repeatMissed)
    }

    @Test("Each style deals its cards: all, the due ones, the Leitner boxes due this session")
    func dealing() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        let dates: [Date?] = [nil, now.addingTimeInterval(60), now, nil]
        let boxes = [0, 1, 2, 3]
        func order(_ style: FlashcardStyle, session: Int) -> [Int] {
            DeckSession.start(style: style, nextReviewDates: dates, leitnerBoxes: boxes, leitnerSession: session,
                              now: now, shuffle: false).order
        }
        #expect(order(.default, session: 0) == [0, 1, 2, 3])
        #expect(order(.anki, session: 0) == [0, 2, 3])
        #expect(order(.leitner, session: 0) == [0, 1, 2, 3], "session 0: every box")
        #expect(order(.leitner, session: 1) == [0, 1], "box 2 every 2nd, box 3 every 4th session")
        #expect(order(.leitner, session: 2) == [0, 1, 2])
        #expect(LeitnerRules.nextBox(after: 5) == 5 && LeitnerRules.nextBox(after: 0) == 1)
        #expect(LeitnerRules.boxDistribution([0, 0, 2, 5]).map(\.count) == [2, 1, 1])
        #expect(LeitnerRules.boxLabel(5) == "Box 5 (Mastered)")
    }

    @Test("A rating is picked first, Next applies it; Didn't know comes back three cards later")
    func ankiFlow() {
        var session = DeckSession(style: .anki, cardCount: 6, order: Array(0..<6))
        #expect(!session.canAdvance)
        let firstPick = session.pick(.hard)
        let changed = session.pick(.again)
        #expect(!firstPick)
        #expect(changed, "changing to Didn't know is a new miss")
        #expect(session.canAdvance)
        #expect(advanced(&session) == .anki(index: 0, rating: .again))
        #expect(session.order == [0, 1, 2, 3, 0, 4, 5])
        #expect(session.counter == "1 / 6", "a missed card is not done until it comes back")
        for _ in 0..<3 {
            session.pick(.good)
            _ = advanced(&session)
        }
        #expect(session.current == 0)
        #expect(session.pickedRating == nil, "the returning card asks afresh")
        #expect(session.counter == "4 / 6", "a returning card counts once")
        session.pick(.easy)
        _ = advanced(&session)
        session.pick(.good); _ = advanced(&session)
        #expect(!session.isFinished && session.isLastPosition)
        session.pick(.good); _ = advanced(&session)
        #expect(session.isFinished && session.current == nil)
        #expect(session.tally.correct == 5 && session.tally.total == 6 && session.tally.missed == [0])
        #expect(session.firstRatings[0] == .again && session.firstRatings[1] == .good)
    }

    @Test("Leitner: Wrong comes back, Correct moves on; back steps through the queue")
    func leitnerFlow() {
        var session = DeckSession(style: .leitner, cardCount: 3, order: [0, 1, 2])
        session.mark(false)
        #expect(advanced(&session) == .leitner(index: 0, correct: false))
        session.previous()
        #expect(session.current == 0 && session.pickedResult == nil)
        session.mark(true)
        #expect(advanced(&session) == .leitner(index: 0, correct: true))
        session.mark(true); _ = advanced(&session)
        session.mark(true); _ = advanced(&session)
        #expect(session.current == 0, "the miss is back after the queue's end")
        session.mark(true); _ = advanced(&session)
        #expect(session.isFinished)
        #expect(session.tally.missed == [0] && session.tally.total == 3)
    }

    @Test("Default: every card once, the score is its ✓ and ✗, nothing is applied")
    func defaultFlow() {
        var session = DeckSession(style: .default, cardCount: 3, order: [2, 0, 1])
        #expect(session.counter == "1 / 3")
        session.mark(true)
        #expect(advanced(&session) == nil)
        session.mark(false); _ = advanced(&session)
        session.mark(true); _ = advanced(&session)
        #expect(session.isFinished)
        #expect(session.tally.correct == 2 && session.tally.missed == [0])
        #expect(session.defaultAnswers == [2: true, 0: false, 1: true])
    }

    @Test("Review Missed plays the misses; Try Again replays the whole session")
    func summaryRounds() {
        var session = DeckSession(style: .anki, cardCount: 4, order: [0, 1, 2, 3])
        for rating in [AnkiRating.again, .good, .again, .good] {
            session.pick(rating)
            _ = advanced(&session, repeatMissed: false)
        }
        #expect(session.isFinished && session.tally.missed == [0, 2])
        session.reviewMissed()
        #expect(session.isReviewingMissed && Set(session.order) == [0, 2] && session.dueCount == 2)
        #expect(!session.isFinished && session.counter == "1 / 2")
        session.tryAgain()
        #expect(!session.isReviewingMissed && Set(session.order) == [0, 1, 2, 3] && session.order.count == 4)

        var plain = DeckSession(style: .default, cardCount: 3, order: [0, 1, 2])
        plain.mark(false); _ = advanced(&plain)
        plain.mark(true); _ = advanced(&plain)
        plain.mark(true); _ = advanced(&plain)
        plain.reviewMissed()
        #expect(plain.order == [0] && plain.tally.total == 1)
    }

    @Test("A paused session comes back where it was; a review round isn't saved")
    func pause() throws {
        var session = DeckSession(style: .anki, cardCount: 5, order: [0, 1, 2, 3, 4])
        session.pick(.again); _ = advanced(&session)
        session.pick(.hard)
        let progress = try #require(session.progress(elapsedSeconds: 42, germanFirst: false, words: ["a", "b", "c", "d", "e"]))
        let data = try JSONEncoder().encode(progress)
        let back = try JSONDecoder().decode(DeckSessionProgress.self, from: data)
        let resumed = try #require(DeckSession(resuming: back, cardCount: 5))
        #expect(resumed.current == 1 && resumed.pickedRating == .hard)
        #expect(resumed.order == session.order && resumed.lapses == [0] && resumed.dueCount == 5)
        #expect(back.elapsedSeconds == 42 && back.showGermanFirst == false)
        #expect(DeckSession(resuming: back, cardCount: 1) == nil, "the deck lost cards")

        var plain = DeckSession(style: .default, cardCount: 3, order: [2, 0, 1])
        plain.mark(true); _ = advanced(&plain)
        let saved = try #require(plain.progress(elapsedSeconds: 5, germanFirst: true, words: []))
        let again = try #require(DeckSession(resuming: saved, cardCount: 3))
        #expect(again.order == [2, 0, 1] && again.current == 0 && again.results == [2: true])

        plain.mark(false); _ = advanced(&plain)
        plain.mark(false); _ = advanced(&plain)
        plain.reviewMissed()
        #expect(plain.progress(elapsedSeconds: 1, germanFirst: true, words: []) == nil)
        #expect(AnkiSessionRules.clock(65) == "1:05")
    }
}
