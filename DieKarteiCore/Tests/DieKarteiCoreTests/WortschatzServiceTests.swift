import Foundation
import Testing
@testable import DieKarteiCore

/// The Wortschatz box's reading of a card (`WortschatzService`), as both apps run it: iOS on
/// `SavedCard`, Android on `CardRecord`.
@MainActor
@Suite struct WortschatzServiceTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var day: TimeInterval { 86_400 }

    init() {
        // The word lists come from the app's Resources folder (as in DieKarteiCoreTests).
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    /// A Wortschatz card for a real A1 word, with the iOS id and content.
    func card(_ word: String = "Haus", reviews: Int = 0, interval: Int = 0, repetitions: Int = 0,
              next: Date? = nil, box: Int = 0, lapses: Int = 0, last: Date? = nil, right: Bool? = nil,
              first: Date? = nil) -> CardRecord {
        var card = WortschatzRecords.card(for: word) ?? CardRecord(deck: nil, germanWord: word, englishTranslation: "x")
        card.totalReviews = reviews
        card.interval = interval
        card.repetitions = repetitions
        card.nextReviewDate = next
        card.leitnerBox = box
        card.lapses = lapses
        card.lastReviewedAt = last
        card.lastReviewWasCorrect = right
        card.firstReviewedAt = first
        return card
    }

    @Test("Status: new, due, known, then days until the next review")
    func status() {
        #expect(WortschatzService.status(card(), style: .anki, leitnerSession: 0, now: now) == .new)
        #expect(WortschatzService.status(card(reviews: 1, next: now.addingTimeInterval(-60)), style: .anki,
                                         leitnerSession: 0, now: now) == .due)
        #expect(WortschatzService.status(card(reviews: 1, next: nil), style: .anki, leitnerSession: 0, now: now) == .due,
                "reviewed only under Leitner: no Anki schedule, so due")
        #expect(WortschatzService.status(card(reviews: 4, interval: 30, next: now.addingTimeInterval(30 * day)),
                                         style: .anki, leitnerSession: 0, now: now) == .known)
        #expect(WortschatzService.status(card(reviews: 3, repetitions: 3, next: now.addingTimeInterval(9 * day)),
                                         style: .anki, leitnerSession: 0, now: now) == .known)
        let later = card(reviews: 2, interval: 6, repetitions: 2, next: now.addingTimeInterval(5 * day))
        #expect(WortschatzService.status(later, style: .anki, leitnerSession: 0, now: now) == .scheduled(daysUntil: 5))
        #expect(WortschatzService.badgeText(later, style: .anki, leitnerSession: 0, now: now) == "in 5 days")
        let tomorrow = card(reviews: 1, interval: 1, next: now.addingTimeInterval(day))
        #expect(WortschatzService.badgeText(tomorrow, style: .anki, leitnerSession: 0, now: now) == "tomorrow")
        #expect(WortschatzService.badgeText(card(), style: .anki, leitnerSession: 0, now: now) == "new")
    }

    @Test("Leitner: a box is due on its sessions, and the badge names the box")
    func leitner() {
        let box2 = card(reviews: 2, box: 2)
        #expect(WortschatzService.isDue(box2, style: .leitner, leitnerSession: 2, now: now))
        #expect(!WortschatzService.isDue(box2, style: .leitner, leitnerSession: 3, now: now))
        #expect(WortschatzService.badgeText(box2, style: .leitner, leitnerSession: 3, now: now) == "Box 2")
        #expect(WortschatzService.bucketIndex(box2, style: .leitner) == 2)
    }

    @Test("Der Karteikasten: seven buckets, zeros included, labelled by style")
    func karteikasten() {
        let cards = [card(), card(reviews: 1, interval: 1), card(reviews: 2, interval: 3),
                     card(reviews: 2, interval: 6), card(reviews: 2, interval: 10),
                     card(reviews: 2, interval: 18), card(reviews: 5, interval: 25)]
        let anki = WortschatzService.karteikasten(cards, style: .anki)
        #expect(anki.map(\.count) == [1, 1, 1, 1, 1, 1, 1])
        #expect(anki.map(\.label).first == "New" && anki.map(\.label).last == "Known")
        #expect(anki[1].label == "1 day")
        let empty = WortschatzService.karteikasten([CardRecord](), style: .leitner)
        #expect(empty.count == 7 && empty.allSatisfy { $0.count == 0 })
        #expect(empty[1].label == "Box 1")
    }

    @Test("Today: per word, missed first, met today counted")
    func today() {
        let start = Calendar.current.startOfDay(for: now)
        let missed = card("Haus", reviews: 1, last: start.addingTimeInterval(60), right: false, first: start.addingTimeInterval(60))
        let right = card("Hund", reviews: 3, last: start.addingTimeInterval(120), right: true, first: now.addingTimeInterval(-9 * day))
        let yesterday = card("Katze", reviews: 1, last: start.addingTimeInterval(-60), right: true)
        let summary = WortschatzService.today([missed, right, yesterday], now: now)
        #expect(summary == .init(reviewed: 2, right: 1, met: 1))
        #expect(summary.missed == 1)
        #expect(WortschatzService.todaysCards([right, yesterday, missed], now: now).map(\.germanWord) == ["Haus", "Hund"])
    }

    @Test("Summary: due, unseen and known in scope; new capped by today's budget")
    func summary() {
        let a1Only = WortschatzScope(levels: [.a1], wordTypes: WortschatzScope.all.wordTypes)
        let words = GoetheVocabService.words(in: a1Only).prefix(4).map(\.word)
        let outside = GoetheVocabService.orderedWords.first { !a1Only.contains($0) }!.word
        let cards = [card(words[0]), card(words[1]), card(words[2], reviews: 1, next: now.addingTimeInterval(-60)),
                     card(words[3], reviews: 3, repetitions: 3, next: now.addingTimeInterval(4 * day)),
                     card(outside, reviews: 1, next: now.addingTimeInterval(-60))]
        let s = WortschatzService.summary(cards: cards, scope: a1Only, style: .anki, leitnerSession: 0,
                                          budgetRemaining: 1, now: now)
        #expect(s.total == 4, "the B1-only word is out of scope")
        #expect(s.due == 1 && s.known == 1 && s.unseen == 2)
        #expect(s.new == min(1, s.unseen))
        #expect(s.todo == s.due + s.new)
        let none = WortschatzService.summary(cards: cards, scope: a1Only, style: .anki, leitnerSession: 0,
                                             budgetRemaining: -3, now: now)
        #expect(none.new == 0, "a spent budget never goes negative")
    }
}
