//
//  SongNotesTests.swift
//  Lines explained together and questions about a song, kept in the song's notes
//  (SongFacts.swift ▸ SongNoteKey), and their prompts (SongPrompts).
//

import Foundation
import Testing
@testable import DieKarteiCore

@Suite struct SongNotesTests {
    static let lyrics = """
    Ich hab' dich gestern noch geseh'n
    an der Haltestelle, wo wir immer steh'n

    Is' schon okay, is' schon gut
    mir fehlt grad nur ein bisschen Mut
    Is' schon okay, is' schon gut
    """

    @Test func passagesAndQuestionsLiveBesideLineNotes() {
        var song = SongRecord(title: "Haltestelle", lyrics: Self.lyrics)
        song.setNote("A line note", for: "mir fehlt grad nur ein bisschen Mut")
        let passage = ["Is' schon okay, is' schon gut", "mir fehlt grad nur ein bisschen Mut"]
        song.setNote("Together they say…", for: SongNoteKey.passage(passage))
        song.setNote("A break-up.", for: SongNoteKey.question("What is this song about?"))
        song.setNote("Someone at the stop.", for: SongNoteKey.question("Who is singing to whom?"))

        // A line's own note is unchanged; the others don't show up as line notes.
        #expect(song.noteIndex[SongText.lineKey("mir fehlt grad nur ein bisschen Mut")] == "A line note")
        #expect(song.passageNotes.map(\.lines) == [passage])
        #expect(song.passageNote(for: passage) == "Together they say…")
        #expect(song.passageNote(for: Array(passage.reversed())) == nil)
        #expect(song.questions.map(\.question) == ["Who is singing to whom?", "What is this song about?"])

        // Asking again replaces the answer and moves it to the top.
        song.setNote("About courage.", for: SongNoteKey.question("What is this song about? "))
        #expect(song.questions.map(\.answer) == ["About courage.", "Someone at the stop."])
        #expect(song.questions.count == 2)
    }

    @Test func pickedPlacesComeInSongOrder() {
        let song = SongRecord(title: "Haltestelle", lyrics: Self.lyrics)
        #expect(song.stanzaStarts == [0, 2])
        // The chorus line is at 2 and 4: picking 4 takes that one only.
        #expect(song.lines(at: [4, 0, 3]) == [
            "Ich hab' dich gestern noch geseh'n",
            "mir fehlt grad nur ein bisschen Mut",
            "Is' schon okay, is' schon gut",
        ])
        #expect(song.lines(at: [99]).isEmpty)
    }

    @Test func passagePromptCarriesEveryLineAndItsEnglish() {
        let user = SongPrompts.explainPassageUser(
            lines: ["Is' schon okay", "mir fehlt Mut"], english: ["It's okay", nil],
            before: "Ich hab' dich gesehen", after: nil, title: "Haltestelle", artist: "Die Kartei"
        )
        #expect(user.contains("THE LINES:\nIs' schon okay\n   (English: It's okay)\nmir fehlt Mut\n"))
        #expect(user.contains("Line before: Ich hab' dich gesehen"))
        #expect(!user.contains("Line after"))
        #expect(user.contains("„Haltestelle“ by Die Kartei"))
    }

    @Test func askPromptSendsTheLyricsOnceWithinTheLimit() {
        let song = SongRecord(title: "Haltestelle", lyrics: Self.lyrics)
        let user = SongPrompts.askUser(question: "  Wer singt?  ", lines: song.distinctLines, title: "Haltestelle", artist: "",
                                       earlier: [(question: "Q1", answer: "A1"), (question: "Q2", answer: "A2"), (question: "Q3", answer: "A3")])
        #expect(user.components(separatedBy: "Is' schon okay, is' schon gut").count == 2)
        #expect(user.contains("The learner asks: Wer singt?"))
        // Only the last two earlier questions go along.
        #expect(!user.contains("Q1") && user.contains("Q2") && user.contains("Q3"))

        let long = (1...400).map { "Zeile Nummer \($0) mit ein paar Wörtern" }
        let capped = SongPrompts.askUser(question: "?", lines: long, title: "Lang", artist: "")
        #expect(capped.contains("…\n"))
        #expect(capped.count < SongPrompts.askLyricsLimit + 600)
    }
}
