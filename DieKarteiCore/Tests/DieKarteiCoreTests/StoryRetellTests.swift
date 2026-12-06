import Foundation
import Testing
@testable import DieKarteiCore

/// Nacherzählen's rules (StoryRetell.swift): the setting, the cues, the text and its cap, what
/// the check runs on, the step, and what a finished retelling leaves behind.
@MainActor
@Suite struct StoryRetellTests {

    // MARK: Setting

    @Test func theSettingIsOnUntilTurnedOff() {
        let store = UserDefaults(suiteName: "StoryRetellTests.\(UUID().uuidString)")!
        #expect(StoryRetell.isOn(store))
        store.set(false, forKey: StoryRetell.settingKey)
        #expect(!StoryRetell.isOn(store))
        store.set(true, forKey: StoryRetell.settingKey)
        #expect(StoryRetell.isOn(store))
        #expect(StoryRetell.settingKey == "stories.retell")
    }

    // MARK: Cues

    @Test func picturesComeHeaderFirstThenInReadingOrder() {
        let images = [
            StoryImageRecord(fileName: "03.png", prompt: "", paragraphAnchorIndex: 3),
            StoryImageRecord(fileName: "01.png", prompt: "", paragraphAnchorIndex: 0),
            StoryImageRecord(fileName: "00.png", prompt: "", paragraphAnchorIndex: nil),
            StoryImageRecord(fileName: "02.png", prompt: "", paragraphAnchorIndex: 1),
            StoryImageRecord(fileName: "02.png", prompt: "dupe", paragraphAnchorIndex: 1),
        ]
        let cues = StoryRetell.cues(images: images, glossary: [GlossaryEntry(german: "der Zug", english: "train")],
                                    storyText: "Anna fährt mit dem Zug.")
        guard case .pictures(let pictures) = cues else {
            Issue.record("pictures expected, got \(cues)")
            return
        }
        #expect(pictures.map(\.fileName) == ["00.png", "01.png", "02.png", "03.png"])
    }

    @Test func picturesAreCapped() {
        let images = (0..<9).map { StoryImageRecord(fileName: String(format: "%02d.png", $0), prompt: "", paragraphAnchorIndex: $0) }
        guard case .pictures(let pictures) = StoryRetell.cues(images: images, glossary: [], storyText: "x") else {
            Issue.record("pictures expected")
            return
        }
        #expect(pictures.count == StoryRetell.maxPictures)
    }

    @Test func withoutPicturesTheGlossaryWordsShowInStoryOrder() {
        let text = "Jonas sucht seinen Schlüssel. Er schaut in die Tasche. Dann bellt der Hund unter dem Tisch."
        let glossary = [
            GlossaryEntry(german: "der Hund", english: "dog"),
            GlossaryEntry(german: "die Tasche", english: "bag"),
            GlossaryEntry(german: "der Schlüssel", english: "key"),
            GlossaryEntry(german: "der Bahnhof", english: "station"),   // not in the story
        ]
        let cues = StoryRetell.cues(images: [], glossary: glossary, storyText: text)
        #expect(cues == .words(["der Schlüssel", "die Tasche", "der Hund"]))
    }

    @Test func noPicturesAndNoGlossaryMeansNoCues() {
        #expect(StoryRetell.cues(images: [], glossary: [], storyText: "Ein Text.") == .none)
    }

    @Test func aWordIsFoundOnlyWhole() {
        #expect(StoryRetell.firstWordOffset(of: "Haus", in: "Die Hausaufgabe ist im Haus.") == 23)
        #expect(StoryRetell.firstWordOffset(of: "haus", in: "Haus am See") == 0)
        #expect(StoryRetell.firstWordOffset(of: "Zug", in: "Anzug") == nil)
        #expect(StoryRetell.firstWordOffset(of: "", in: "Text") == nil)
    }

    // MARK: Text

    @Test func theDraftCountsSentencesAndTitlesTheButton() {
        #expect(StoryRetell.draft("").buttonTitle == "Prüfen")
        #expect(!StoryRetell.draft("  ").canCheck)
        let one = StoryRetell.draft("Jonas hat einen Termin.")
        #expect(one.count == 1 && one.canCheck)
        #expect(one.buttonTitle == "Prüfen · 1 Satz")
        let four = StoryRetell.draft("Jonas hat einen Termin. Er findet sein Schlüssel nicht. Er sucht. Der Hund hat ihn.")
        #expect(four.count == 4)
        #expect(four.buttonTitle == "Prüfen · 4 Sätze")
        #expect(four.hint == nil)
    }

    @Test func theHintNamesWhatIsMissingOrLeftOut() {
        #expect(StoryRetell.draft("").hint?.hasPrefix("3–5 Sätze") == true)
        #expect(StoryRetell.draft("Ein Satz.").hint?.hasPrefix("Noch 2") == true)
        #expect(StoryRetell.draft("Eins ist da. Zwei ist da. Drei ist da. Vier ist da. Fünf ist da. Sechs ist da.").hint?.hasPrefix("Mehr als 5") == true)
        let ten = StoryRetell.draft((1...10).map { "Satz Nummer \($0)." }.joined(separator: " "))
        #expect(ten.count == 10)
        #expect(ten.leftOut == 2)
        #expect(ten.hint?.hasPrefix("Die ersten 8") == true)
        #expect(ten.buttonTitle == "Prüfen · 8 Sätze")
        #expect(WritingSentences.split(ten.checkedText).count == 8)
        #expect(!ten.checkedText.contains("Nummer 9"))
    }

    @Test func aTranscriptIsAddedAsSpoken() {
        #expect(StoryRetell.appending("Er sucht", to: "") == "Er sucht")
        #expect(StoryRetell.appending(" Er sucht. ", to: "Jonas hat Zeit.\n") == "Jonas hat Zeit. Er sucht.")
        #expect(StoryRetell.appending("   ", to: "Jonas hat Zeit.") == "Jonas hat Zeit.")
        // No full stop is added for the learner.
        #expect(StoryRetell.appending("und dann", to: "Er sucht") == "Er sucht und dann")
    }

    @Test func theCheckRunsOnAnEssayWithTheTitleOnly() {
        let text = (1...9).map { "Satz \($0) ist hier." }.joined(separator: " ")
        let entry = StoryRetell.checkEntry(title: "Der verlorene Schlüssel", level: .b1, text: text)
        #expect(entry.kind == .aufsatz)
        #expect(entry.level == .b1)
        #expect(entry.promptDE == "Der verlorene Schlüssel")
        #expect(entry.promptFocus == nil)
        #expect(entry.targetMax == 0)
        #expect(WritingSentences.split(entry.text).count == StoryRetell.maxCheckedSentences)
    }

    @Test func theStorysTutorChecksWhenAllowed() {
        #expect(StoryRetell.preferredTutor(story: "e4b", allowed: ["e2b", "e4b"], fallback: "e2b") == "e4b")
        #expect(StoryRetell.preferredTutor(story: "apple", allowed: ["e2b"], fallback: "e2b") == "e2b")
        #expect(StoryRetell.preferredTutor(story: nil, allowed: ["e2b", "e4b"], fallback: "apple") == "e2b")
        #expect(StoryRetell.preferredTutor(story: "e4b", allowed: [String](), fallback: "e4b") == nil)
    }

    // MARK: The step

    static func check(_ outcomes: [(String, WritingSentenceCheck.Outcome, String?)]) -> WritingCheck {
        WritingCheck(
            sentences: outcomes.enumerated().map { i, o in
                WritingSentenceCheck(index: i, original: o.0, outcome: o.1, corrected: o.2)
            },
            comment: nil, score: nil, modelID: "test", checkedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test func aCheckOpensTheKeyPoints() {
        var step = StoryRetell.Step()
        #expect(!step.canFinish)
        step.tick(0, 2, points: 3)   // nothing to tick while writing
        #expect(step.ticks.isEmpty)
        let check = Self.check([("Er sucht.", .ok, nil)])
        step.checked(check, text: "Er sucht.", points: 3)
        #expect(step.phase == .checked)
        #expect(step.ticks == [nil, nil, nil])
        #expect(step.checkedHash == WritingCheck.hash(of: "Er sucht."))
        step.tick(0, 2, points: 3)
        step.tick(2, 1, points: 3)
        step.tick(5, 2, points: 3)   // out of range
        step.tick(1, 7, points: 3)   // not a tick
        #expect(step.ticks == [2, nil, 1])
        #expect(step.halves == 3)
    }

    @Test func editingDropsTheCheckButKeepsTheTicks() {
        var step = StoryRetell.Step()
        step.checked(Self.check([("Er sucht.", .ok, nil)]), text: "Er sucht.", points: 2)
        step.tick(1, 0, points: 2)
        step.textShown = true
        step.edit()
        #expect(step.phase == .writing)
        #expect(step.check == nil && step.checkedHash == nil)
        #expect(!step.textShown)
        #expect(step.ticks == [nil, 0])
        step.checked(Self.check([("Er sucht.", .ok, nil)]), text: "Er sucht.", points: 2)
        #expect(step.ticks == [nil, 0])
    }

    @Test func withoutATutorTheKeyPointsStillCome() {
        var step = StoryRetell.Step()
        step.skipCheck(points: 4)
        #expect(step.phase == .checked)
        #expect(step.skippedCheck)
        #expect(step.check == nil)
        #expect(step.ticks.count == 4)
        #expect(step.canFinish)
    }

    @Test func fertigRunsOnce() {
        var step = StoryRetell.Step()
        let early = step.finish()
        #expect(!early)
        step.skipCheck(points: 0)
        let first = step.finish()
        #expect(first)
        #expect(step.phase == .done)
        let second = step.finish()
        #expect(!second)
        step.edit()   // a finished step stays finished
        #expect(step.phase == .done)
    }

    // MARK: Leaving

    @Test func onlyOneWordFixesGoToTheCoach() {
        let check = Self.check([
            ("Er findet sein Schlüssel nicht.", .fix, "Er findet seinen Schlüssel nicht."),
            ("Er geht zu Hause.", .fix, "Er geht nach Hause heute."),          // two words
            ("Sie findet sein Schlüssel nicht.", .unsure, "Sie findet seinen Schlüssel nicht."),
            ("Er findet sein Schlüssel nicht.", .fix, "Er findet seinen Schlüssel nicht."),   // repeat
            ("Er sucht.", .ok, nil),
        ])
        let pairs = StoryRetell.coachCorrections(check)
        #expect(pairs.count == 1)
        #expect(pairs.first?.corrected == "Er findet seinen Schlüssel nicht.")
        #expect(StoryRetell.coachCorrections(nil).isEmpty)
    }

    @Test func theDayIsCreditedTheWordsAndCappedTime() {
        let credit = StoryRetell.credit(text: "Jonas hat um acht Uhr einen Termin.", seconds: 95)
        #expect(credit?.words == 7)
        #expect(credit?.seconds == 95)
        #expect(StoryRetell.credit(text: "Er sucht.", seconds: 4 * 3600)?.seconds == StoryRetell.maxCreditedSeconds)
        #expect(StoryRetell.credit(text: "  ", seconds: 60) == nil)
    }

    @Test func theSummaryCountsCleanAndUnsure() {
        let check = Self.check([("A.", .ok, nil), ("B.", .fix, "C."), ("D.", .unsure, nil), ("E.", .ok, nil)])
        #expect(StoryRetell.summary(check) == "2 von 3 Sätzen sauber · 1 prüfen")
        #expect(StoryRetell.summary(Self.check([("A.", .ok, nil)])) == "1 von 1 Satz sauber")
    }
}
