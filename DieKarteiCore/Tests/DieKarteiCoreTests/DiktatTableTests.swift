import Foundation
import Testing
@testable import DieKarteiCore

/// Diktat as a table (docs/HOEREN.md ▸ Diktat als Tabelle): the wait before Auto plays the next
/// word, which row a stroke belongs to, and the learner's marks turned into round items.
@MainActor
@Suite struct DiktatTableTests {

    let t0 = Date(timeIntervalSince1970: 1_000_000)

    func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    // MARK: Auto

    @Test func autoPlaysTheFirstWordAndWaitsForWriting() {
        var flow = DiktatTableFlow(count: 3, mode: .auto, pause: 1.5)
        #expect(flow.start() == .play(0))
        #expect(flow.speaking == 0)
        flow.speechEnded(now: at(1))
        // Nothing written yet: no wait, however long.
        #expect(flow.deadline == nil)
        #expect(flow.tick(now: at(30)) == .none)
        #expect(flow.progress(now: at(30)) == nil)
    }

    @Test func thePauseAfterTheLastStrokePlaysTheNextWord() {
        var flow = DiktatTableFlow(count: 3, mode: .auto, pause: 1.5)
        _ = flow.start()
        flow.speechEnded(now: at(1))
        flow.penDown()
        flow.penUp(now: at(2))
        #expect(flow.deadline == at(3.5))
        #expect(flow.tick(now: at(3.4)) == .none)
        #expect(abs((flow.progress(now: at(2.75)) ?? 0) - 0.5) < 0.0001)
        #expect(flow.tick(now: at(3.5)) == .play(1))
        #expect(flow.current == 1)
        #expect(flow.deadline == nil)
        #expect(!flow.wroteSincePlay)
    }

    @Test func anyStrokeStartsTheWaitOver() {
        var flow = DiktatTableFlow(count: 3, mode: .auto, pause: 1.5)
        _ = flow.start()
        flow.speechEnded(now: at(1))
        flow.penDown()
        flow.penUp(now: at(2))
        // The pen goes down again before the wait is over: it holds while the pen is down…
        flow.penDown()
        #expect(flow.deadline == nil)
        #expect(flow.tick(now: at(10)) == .none)
        // …and starts over from the new lift.
        flow.penUp(now: at(10))
        #expect(flow.tick(now: at(11)) == .none)
        #expect(flow.tick(now: at(11.5)) == .play(1))
    }

    @Test func writingWhileTheWordPlaysWaitsForTheVoice() {
        var flow = DiktatTableFlow(count: 2, mode: .auto, pause: 1)
        _ = flow.start()
        flow.penDown()
        flow.penUp(now: at(0.5))
        #expect(flow.deadline == nil)
        #expect(flow.tick(now: at(5)) == .none)
        flow.speechEnded(now: at(6))
        #expect(flow.deadline == at(7))
        #expect(flow.tick(now: at(7)) == .play(1))
    }

    @Test func goOnPlaysTheNextWordAtOnceAndStopsAfterTheLast() {
        var flow = DiktatTableFlow(count: 2, mode: .auto)
        _ = flow.start()
        #expect(flow.goOn() == .play(1))
        #expect(flow.allPlayed)
        #expect(flow.goOn() == .none)
        flow.speechEnded(now: at(1))
        flow.penUp(now: at(2))
        // After the last word nothing more plays by itself.
        #expect(flow.deadline == nil)
        #expect(flow.tick(now: at(10)) == .none)
        #expect(flow.next == nil)
    }

    @Test func aReplayIsCountedAndHoldsTheWait() {
        var flow = DiktatTableFlow(count: 3, mode: .auto, pause: 1.5)
        _ = flow.start()
        flow.speechEnded(now: at(1))
        flow.penUp(now: at(2))
        #expect(flow.tapSpeaker(0, slow: true) == .play(0))
        #expect(flow.plays[0] == 2)
        #expect(flow.slowRows == [0])
        #expect(flow.replays == 1)
        #expect(flow.deadline == nil)
        // The wait comes back once the replay ends, since the row was written.
        flow.speechEnded(now: at(4))
        #expect(flow.deadline == at(5.5))
    }

    // MARK: Ich tippe

    @Test func tapModeWaitsForTheNextSpeakerOnly() {
        var flow = DiktatTableFlow(count: 3, mode: .tap)
        #expect(flow.start() == .none)
        #expect(flow.next == 0)
        // A row further down waits its turn.
        #expect(flow.tapSpeaker(2) == .none)
        #expect(flow.tapSpeaker(0) == .play(0))
        flow.speechEnded(now: at(1))
        flow.penUp(now: at(2))
        #expect(flow.deadline == nil)
        #expect(flow.tick(now: at(60)) == .none)
        #expect(flow.tapSpeaker(1) == .play(1))
    }

    @Test func switchingToAutoArmsTheWaitWhenTheRowIsWritten() {
        var flow = DiktatTableFlow(count: 3, mode: .tap)
        _ = flow.tapSpeaker(0)
        flow.speechEnded(now: at(1))
        flow.penUp(now: at(2))
        flow.setMode(.auto, now: at(3))
        #expect(flow.deadline == at(4.5))
        flow.setMode(.tap, now: at(3.5))
        #expect(flow.deadline == nil)
    }

    @Test func thePauseIsKeptBetweenPointEightAndThreeSeconds() {
        #expect(DiktatTablePause.clamped(0.2) == 0.8)
        #expect(DiktatTablePause.clamped(9) == 3)
        #expect(DiktatTablePause.clamped(.nan) == 1.5)
        #expect(DiktatTablePause.label(1.5) == "1,5 s")
        #expect(DiktatTablePause.label(1) == "1 s")
        #expect(DiktatTablePause.label(0.8) == "0,8 s")
        var flow = DiktatTableFlow(count: 1, pause: 10)
        #expect(flow.pause == 3)
        flow.setPause(0.1)
        #expect(flow.pause == 0.8)
    }

    // MARK: Reveal and marks

    @Test func singlePassRevealsAfterTheLastWordStudyModeAnyTime() {
        var flow = DiktatTableFlow(count: 3, mode: .tap)
        #expect(!flow.canRevealAll(study: true))   // nothing heard yet
        _ = flow.tapSpeaker(0)
        #expect(!flow.canRevealAll(study: false))
        #expect(flow.canRevealAll(study: true))
        _ = flow.tapSpeaker(1)
        _ = flow.tapSpeaker(2)
        #expect(flow.canRevealAll(study: false))
        flow.revealAll()
        #expect(flow.isRevealed)
        #expect(flow.revealedRows == [0, 1, 2])
        #expect(flow.tapSpeaker(0) == .play(0))   // still heard again (counted)
        #expect(flow.goOn() == .none)
    }

    @Test func anEarlyRevealDropsTheRowsNeverPlayed() {
        var flow = DiktatTableFlow(count: 4, mode: .tap)
        _ = flow.tapSpeaker(0)
        _ = flow.tapSpeaker(1)
        flow.revealAll()
        #expect(flow.revealedRows == [0, 1])
        #expect(flow.tapSpeaker(2) == .none)
        let sentences = (0..<4).map { word("Wort\($0)") }
        let items = DiktatTableRound.items(flow: flow, sentences: sentences, typed: [nil, nil, nil, nil],
                                           voices: [], strictSpelling: false)
        #expect(items.map(\.id) == [0, 1])
    }

    @Test func marksToggleAndRestRichtigFillsTheOpenRows() {
        var flow = DiktatTableFlow(count: 3, mode: .tap)
        for row in 0..<3 { _ = flow.tapSpeaker(row) }
        flow.mark(0, right: true)
        #expect(flow.marks[0] == nil)              // not revealed yet: no mark
        flow.revealAll()
        flow.mark(1, right: false)
        #expect(flow.marks == [nil, false, nil])
        #expect(flow.openCount == 2)
        #expect(!flow.canFinish)
        flow.mark(1, right: false)                 // the same mark again opens it
        #expect(flow.marks[1] == nil)
        flow.mark(1, right: false)
        flow.markRestRight()
        #expect(flow.marks == [true, false, true])
        #expect(flow.canFinish)
        #expect(flow.rightCount == 2)
    }

    @Test func studyModeRevealsOneRowAtATime() {
        var flow = DiktatTableFlow(count: 3, mode: .auto)
        _ = flow.start()
        flow.reveal(row: 0)
        flow.reveal(row: 2)                         // not heard: stays hidden
        #expect(flow.revealedRows == [0])
        flow.mark(0, right: true)
        #expect(flow.marks[0] == true)
        #expect(!flow.isRevealed)
        #expect(flow.goOn() == .play(1))            // the dictation goes on
    }

    // MARK: Which row a stroke belongs to

    @Test func aStrokeBelongsToTheRowOfItsMiddle() {
        let g = DiktatTableGeometry(rowHeight: 80, rows: 5)
        #expect(g.row(forStrokeFrom: 10, to: 60) == 0)
        // A capital reaching up into the row above, its middle still in row 2.
        #expect(g.row(forStrokeFrom: 150, to: 230) == 2)
        // A descender running into the next row.
        #expect(g.row(forStrokeFrom: 180, to: 250) == 2)
        // An umlaut dot just over the line belongs where it sits.
        #expect(g.row(forStrokeFrom: 154, to: 158) == 1)
        #expect(g.row(forStrokeFrom: 395, to: 420) == nil)
        #expect(g.row(forStrokeFrom: -40, to: -2) == nil)
        #expect(g.rowsWithInk([(10, 60), (90, 140), (95, 100)]) == [0, 1])
    }

    @Test func rowsFitTheScreenBetween64And96Points() {
        #expect(DiktatTableGeometry.rowHeight(fitting: 10, in: 900) == 90)
        #expect(DiktatTableGeometry.rowHeight(fitting: 5, in: 900) == 96)
        #expect(DiktatTableGeometry.rowHeight(fitting: 30, in: 900) == 64)
        #expect(DiktatTableGeometry.rowHeight(fitting: 0, in: 900) == 96)
    }

    // MARK: Items

    func word(_ text: String, english: String = "en") -> DiktatSentence {
        DiktatSentence(text: text, english: english, levelRaw: "A1", source: .deck,
                       headword: text, headwordEnglish: english)
    }

    @Test func anInkRowIsScoredByTheLearnersMark() {
        let wrong = DiktatTableRound.item(row: 1, sentence: word("die Straße", english: "street"), typed: nil,
                                          mark: false, plays: 3, slow: true, voice: "v1", strictSpelling: false)
        #expect(!wrong.correct)
        #expect(wrong.selfChecked == true)
        #expect(wrong.selfMarked == false)
        #expect(wrong.typed == "")
        #expect(wrong.replays == 2)
        #expect(wrong.slow)
        #expect(wrong.voice == "v1")
        #expect(wrong.diktat?.rightCount == 0)
        #expect(wrong.diktat?.referenceCount == 2)
        // Ink never feeds the ending or umlaut numbers: every miss is a word miss.
        #expect(wrong.diktat?.endingMisses.isEmpty == true)
        #expect(wrong.diktat?.count(.umlautEszett) == 0)
        // The coach hears of the missed word, as for any Diktat miss.
        #expect(DiktatCoachNotes.notes([wrong]).vocab.map(\.german) == ["die Straße"])

        let right = DiktatTableRound.item(row: 0, sentence: word("der Bahnhof"), typed: nil, mark: true,
                                          plays: 1, slow: false, voice: nil, strictSpelling: false)
        #expect(right.correct)
        #expect(right.firstPass)
        #expect(right.diktat?.isPerfect == true)
    }

    @Test func aTypedRowIsScoredAsTodayAndTheLearnerMayChangeTheMark() {
        let s = word("die Verspätung")
        let scored = DiktatTableRound.item(row: 0, sentence: s, typed: "die Verspatung", mark: nil, plays: 1,
                                           slow: false, voice: nil, strictSpelling: false)
        #expect(!scored.correct)
        #expect(scored.selfMarked == nil)
        #expect(scored.selfChecked == nil)
        #expect(scored.diktat?.count(.umlautEszett) == 1)

        // The app's mark, confirmed: nothing extra stored.
        let same = DiktatTableRound.item(row: 0, sentence: s, typed: "die Verspatung", mark: false, plays: 1,
                                         slow: false, voice: nil, strictSpelling: false)
        #expect(same.selfMarked == nil)

        // Changed by the learner: their mark counts, the word-by-word result stays for the stats.
        let changed = DiktatTableRound.item(row: 0, sentence: s, typed: "die Verspatung", mark: true, plays: 1,
                                            slow: false, voice: nil, strictSpelling: false)
        #expect(changed.correct)
        #expect(changed.selfMarked == true)
        #expect(changed.diktat?.count(.umlautEszett) == 1)
    }

    @Test func theFirstWordsCaseCountsInATypedRow() {
        let result = DiktatTableRound.scored(word("Haus"), typed: "haus", strictSpelling: false)
        #expect(result.tokens.map(\.cls) == [.capital])
    }

    @Test func theSummaryAndTheMisses() {
        let items = [
            DiktatTableRound.item(row: 0, sentence: word("der Bahnhof"), typed: nil, mark: true, plays: 1,
                                  slow: false, voice: nil, strictSpelling: false),
            DiktatTableRound.item(row: 1, sentence: word("die Straße"), typed: nil, mark: false, plays: 2,
                                  slow: false, voice: nil, strictSpelling: false),
            DiktatTableRound.item(row: 2, sentence: word("das Gleis"), typed: nil, mark: true, plays: 2,
                                  slow: false, voice: nil, strictSpelling: false),
        ]
        #expect(DiktatTableRound.misses(items) == [1])
        #expect(DiktatTableRound.summary(items) == "2 of 3 right, by your own marks. 2 replays (counted).")
        let stats = DiktatRoundStats(items: items, seconds: 60)
        #expect(stats.rightFirstTry == 2)
        #expect(stats.wordsWritten == 6)
        #expect(stats.replays == 2)
    }

    // MARK: Stored shape

    @Test func selfMarkedIsLeftOutWhenNilSoOlderAppsReadTheRound() throws {
        let plain = HoerenItem(id: 0, expected: "der Bahnhof", spoken: "der Bahnhof")
        let json = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!json.contains("selfMarked"))

        var marked = plain
        marked.selfMarked = false
        let data = try JSONEncoder().encode(marked)
        #expect(String(decoding: data, as: UTF8.self).contains("\"selfMarked\":false"))
        #expect(try JSONDecoder().decode(HoerenItem.self, from: data).selfMarked == false)

        // An app from before the field reads the item and ignores the key.
        struct OldItem: Decodable { var id: Int; var expected: String; var correct: Bool }
        let old = try JSONDecoder().decode(OldItem.self, from: data)
        #expect(old.expected == "der Bahnhof")
    }
}
