//
//  WritingRecallTests.swift
//  german-ai-flashcardsTests
//
//  Written recall on the app side (docs/WRITING_RECALL.md): the trust rule against the bundled
//  lists, the gap planner over every bundled example, no answer in what a screen reader hears
//  before Aufdecken, and a render of the face. The pure rules have their own suite in
//  DieKarteiCore (WrittenRecallCoreTests).
//

import Foundation
import SwiftUI
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct WritingRecallTests {

    // MARK: Trust from the bundled lists

    @Test func aGoetheExampleIsTrustedInAnyDeck() {
        let sentence = "Da ist ein Brief für dich ohne Absender."
        #expect(ExampleTrust.bundledSource(german: "Absender", example: sentence) == .goethe)
        #expect(ExampleTrust.bundledSource(german: "der Absender", example: "  \(sentence) ") == .goethe)
        let bundled = ExampleTrust.bundledSource(german: "Absender", example: sentence)
        #expect(ExampleTrust.level(deckKind: .generated, bundled: bundled) == .trusted)
        // The same word with the model's own sentence stays ungeprüft in an AI deck.
        let own = ExampleTrust.bundledSource(german: "Absender", example: "Der Absender fehlt auf dem Brief.")
        #expect(own == nil)
        #expect(ExampleTrust.level(deckKind: .generated, bundled: own) == .ungeprueft)
    }

    @Test func onlyTatoebaPastTenseSentencesAreTrusted() {
        let tatoeba = ExampleTrust.bundledSource(german: "abgeben", example: "Du hast ein schlechtes Beispiel abgegeben.")
        #expect(tatoeba == .tatoeba)
        #expect(ExampleTrust.level(deckKind: .pastTenseSRS, bundled: tatoeba) == .trusted)
        let older = ExampleTrust.bundledSource(german: "abfahren", example: "Der Zug ist um 10 Uhr abgefahren.")
        #expect(older == .olderPastTense)
        #expect(ExampleTrust.level(deckKind: .pastTenseSRS, bundled: older) == .ungeprueft)
    }

    // MARK: The gap planner over the bundled lists

    /// Every Goethe example the planner accepts blanks exactly the headword, once, and leaves no
    /// trace of it elsewhere in the sentence. Prints how many cards get a gap.
    @Test func goetheGapsBlankTheHeadwordOnly() {
        var gaps = 0, withExample = 0
        for word in GoetheVocabService.orderedWords {
            guard let example = word.example, !example.isEmpty else { continue }
            withExample += 1
            let card = WriteRecallCard(german: word.word, english: word.translation ?? "", article: word.article,
                                       wordType: word.rawWordType, example: example)
            let prompt = WriteRecallPlanner.prompt(for: card, trust: .trusted)
            guard prompt.kind == .sentence, let gap = prompt.gap else { continue }
            gaps += 1
            #expect(gap.answer.lowercased() == WrittenAnswerCheck.cleaned(CardKind.split(word.word).word).lowercased(),
                    "\(word.word): \(gap.sentence)")
            let rest = (gap.before + " " + gap.after).lowercased()
            #expect(!rest.contains(gap.answer.lowercased()), "\(word.word): \(gap.sentence)")
            #expect(WrittenAnswerCheck.check(gap.answer, against: prompt.expected).verdict == .right)
        }
        print("[writingRecall] Goethe examples \(withExample), gaps \(gaps)")
        #expect(withExample > 700)
        #expect(gaps > 350)
    }

    @Test func tatoebaParticipleGaps() {
        var gaps = 0
        for verb in PastTenseVerbService.allEntries where verb.exampleSource == "tatoeba" {
            guard let example = verb.example else { continue }
            let card = WriteRecallCard(german: verb.infinitive, english: verb.translation, wordType: "verb",
                                       example: example, pastParticiple: verb.pastParticiple)
            let prompt = WriteRecallPlanner.prompt(for: card, trust: .trusted)
            if prompt.kind == .sentence {
                gaps += 1
                #expect(prompt.gap?.answer == verb.pastParticiple)
            }
        }
        print("[writingRecall] Tatoeba participle gaps \(gaps)")
        #expect(gaps > 350)
    }

    // MARK: Nothing gives the answer away

    @Test func theQuestionNeverSpeaksTheAnswer() {
        for word in GoetheVocabService.orderedWords.prefix(800) {
            let card = WriteRecallCard(german: word.word, english: word.translation ?? "", article: word.article,
                                       wordType: word.rawWordType, example: word.example)
            let prompt = WriteRecallPlanner.prompt(for: card, trust: .ungeprueft)
            guard let answer = prompt.expected.forms.first, answer.count >= 3,
                  !card.english.lowercased().contains(answer.lowercased()),
                  // The face's own words ("mit Artikel", "Auf Deutsch") are not the card's answer.
                  !WriteAnswerFace.cueLine(for: prompt).lowercased().contains(answer.lowercased()) else { continue }
            // The face's fixed words ("Unchecked sentence" holds "ecke") are not the card's.
            let label = WriteAnswerFace.questionLabel(for: prompt).lowercased()
                .replacingOccurrences(of: "unchecked sentence.", with: "")
            #expect(!label.contains(answer.lowercased()), "\(word.word): \(label)")
        }
    }

    @Test func cueLinesAskForTheArticleOnlyOnNouns() {
        let noun = WriteRecallPlanner.prompt(for: WriteRecallCard(german: "Berechtigung", english: "permission",
                                                                  article: "die", wordType: "noun"), trust: .trusted)
        #expect(WriteAnswerFace.cueLine(for: noun).contains("mit Artikel"))
        let verb = WriteRecallPlanner.prompt(for: WriteRecallCard(german: "beheben", english: "to fix",
                                                                  wordType: "verb"), trust: .trusted)
        #expect(!WriteAnswerFace.cueLine(for: verb).contains("Artikel"))
        let phrase = WriteRecallPlanner.prompt(for: WriteRecallCard(german: "der Meinung sein", english: "to think",
                                                                    wordType: CardKind.phrase), trust: .trusted)
        #expect(!WriteAnswerFace.cueLine(for: phrase).contains("Artikel"))
    }

    @Test func theSettingIsOffByDefault() {
        let defaults = UserDefaults(suiteName: "writingRecallTests-\(UUID().uuidString)")!
        #expect(CardStudyPrefs.writeFace(defaults) == false)
        defaults.set(true, forKey: CardStudyPrefs.writeFaceKey)
        #expect(CardStudyPrefs.writeFace(defaults))
    }
}

/// What a session deals (`WriteRecallPlanner.prompts`, the one call iOS and Android both make).
@MainActor
@Suite struct WriteRecallSessionTests {
    /// With the face on, every card gets a question, so no card in the player or its full screen
    /// falls back to the flip card, whose front would show the German before Aufdecken.
    @Test func everyCardOfASessionIsAskedWithoutItsAnswer() {
        var cards = GoetheVocabService.orderedWords.prefix(300).map { word in
            WriteRecallCard(german: word.word, english: word.translation ?? "", article: word.article,
                            wordType: word.rawWordType, example: word.example)
        }
        cards += [
            WriteRecallCard(german: "eine Störung beheben", english: "to fix a fault", article: nil, wordType: CardKind.phrase),
            WriteRecallCard(german: "sich freuen auf", english: "to look forward to", article: nil, wordType: CardKind.phrase),
            WriteRecallCard(german: "der Meinung sein", english: "to be of the opinion", article: nil, wordType: CardKind.phrase),
        ]
        let prompts = WriteRecallPlanner.prompts(for: cards, trust: { _ in .trusted }, isVerb: { _ in false })
        #expect(prompts.count == cards.count)
        for (index, prompt) in prompts {
            let asked = WriteFaceRules.questionLabel(for: prompt)
            for form in prompt.expected.forms where form.count > 3 {
                // The English may share a word with the German ("Hotel"); the gap and cue may not.
                if prompt.english.localizedCaseInsensitiveContains(form) { continue }
                #expect(!asked.contains(form), "\(cards[index].german): \(asked)")
            }
        }
    }

    @Test func exampleTrustReadsTheCardsOwnDeck() {
        let goethe = "Da ist ein Brief für dich ohne Absender."
        #expect(ExampleTrust.of(example: nil, german: "Absender", deckKind: .goethe) == .ungeprueft)
        #expect(ExampleTrust.of(example: goethe, german: "Absender", deckKind: nil) == .trusted)
        #expect(ExampleTrust.of(example: "Der Absender fehlt.", german: "Absender", deckKind: nil) == .ungeprueft)
        #expect(ExampleTrust.of(example: "Der Absender fehlt.", german: "Absender", deckKind: .document) == .teacher)
    }
}

/// Renders the face before Aufdecken (cue, scored gap, ungeprüft gap) to PNGs under the
/// simulator's temporary folder (the path is printed), for looking at without driving the UI.
@MainActor
@Suite struct WriteAnswerFaceRenderTests {
    @Test func rendersTheFace() throws {
        let prompts: [(String, WriteRecallPrompt)] = [
            ("cue", WriteRecallPlanner.prompt(for: WriteRecallCard(german: "Berechtigung", english: "permission, access right",
                                                                  article: "die", wordType: "noun"), trust: .trusted)),
            ("gap", WriteRecallPlanner.prompt(for: WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die",
                                                                  wordType: "noun", example: "Die Bereitstellung der Software erfolgt automatisch."),
                                              trust: .teacher)),
            ("unchecked", WriteRecallPlanner.prompt(for: WriteRecallCard(german: "Bereitstellung", english: "deployment", article: "die",
                                                                        wordType: "noun", example: "Nach der Bereitstellung prüfen wir die Anwendung."),
                                                    trust: .ungeprueft)),
        ]
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("write-face")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, prompt) in prompts {
            let renderer = ImageRenderer(content: WriteAnswerFace(prompt: prompt) { _ in }
                .frame(width: 390).padding(.vertical, 20).background(Color(white: 0.96)))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            try #require(image.pngData()).write(to: dir.appendingPathComponent("\(name).png"))
        }
        print("[writeFace.render] \(dir.path)")
    }
}
