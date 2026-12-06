import Foundation
import Testing
@testable import DieKarteiCore

/// The shared line-by-line translator (SongLineTranslator.swift) on a scripted tutor: numbered
/// batches of eight, a lost numbering asked again line by line, the German handed back caught
/// (`SongPrompts.isEcho`) and asked again on its own, a chorus translated once, and the explain
/// and translate-again calls. iOS's `SongTranslationService` and Android's reader both run it.
@MainActor
@Suite struct SongLineTranslatorTests {
    final class ScriptedTutor: TutorGenerating {
        var readyModel: MLXModel?
        var loadFailure: String?
        var calls: [String] = []
        var answer: (_ user: String) -> String

        init(loaded: MLXModel? = .gemma4_E2B_german, answer: @escaping (_ user: String) -> String) {
            readyModel = loaded
            self.answer = answer
        }

        func wasEvicted(_ model: MLXModel) -> Bool { false }
        func loadTutor(_ model: MLXModel) async { readyModel = model }
        func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String {
            calls.append(user)
            return answer(user)
        }
        func streamReply(history: [(role: ChatRole, content: String)], system: String, model: MLXModel,
                         maxTokens: Int, temperature: Float, onPartial: @escaping (String) -> Void) async throws -> String { "" }
    }

    /// A record kept in memory, written back as Android's library writes it.
    final class Box: SongLineHost {
        var record: SongRecord
        var saves = 0
        init(_ record: SongRecord) { self.record = record }
        var song: any SongFacts { record }
        func saveTranslations(_ glosses: [SongLineGloss], model: MLXModel) {
            record.setTranslations(glosses)
            record.translationModelRaw = model.rawValue
            saves += 1
        }
        func saveNote(_ note: String, for line: String) { record.setNote(note, for: line) }
    }

    /// The numbered lines of a batch prompt.
    static func numberedLines(_ user: String) -> [String] {
        user.components(separatedBy: "\n").filter { $0.range(of: #"^\d+\. "#, options: .regularExpression) != nil }
    }

    static let lyrics = """
    Ich hab' dich gestern noch geseh'n
    An der Haltestelle stand ich lang
    Refrain hier und da
    Refrain hier und da

    Weil ich nicht wusste, wohin
    """

    @Test func linesComeBackInEnglishAndTheChorusOnce() async {
        let tutor = ScriptedTutor { user in
            Self.numberedLines(user).enumerated().map { "\($0.offset + 1). English \($0.offset + 1)" }.joined(separator: "\n")
        }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: Self.lyrics))
        let translator = SongLineTranslator(tutor: tutor)
        await translator.translate(box, model: .gemma4_E2B_german)
        #expect(translator.phase == .done)
        #expect(box.record.isTranslated)
        #expect(box.record.lineTranslations.count == 4)  // the chorus line once
        #expect(tutor.calls.count == 1 && box.saves == 1)
        #expect(box.record.translationModelRaw == MLXModel.gemma4_E2B_german.rawValue)
    }

    /// Kyle's tutor handed the first verse back in German: those lines are asked again one by one.
    @Test func germanHandedBackIsAskedAgainOnItsOwn() async {
        let tutor = ScriptedTutor { user in
            if user.contains("German: ") {
                // The one-line prompt: answer in English.
                return "English: I saw you just yesterday"
            }
            let lines = Self.numberedLines(user)
            return lines.enumerated().map { item in
                let german = String(item.element.drop { $0 != " " }.dropFirst())
                // The first line echoed (commas added), the rest in English.
                return item.offset == 0 ? "1. \(german.replacingOccurrences(of: " noch", with: ", noch"))" : "\(item.offset + 1). Line \(item.offset + 1)"
            }.joined(separator: "\n")
        }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: Self.lyrics))
        let translator = SongLineTranslator(tutor: tutor)
        await translator.translate(box, model: .gemma4_E2B_german)
        #expect(translator.phase == .done)
        #expect(box.record.english(for: "Ich hab' dich gestern noch geseh'n") == "I saw you just yesterday")
        #expect(tutor.calls.count == 2)
        #expect(tutor.calls[1].contains("German: Ich hab' dich gestern noch geseh'n"))
    }

    @Test func aLostNumberingFallsBackToOneLineAtATime() async {
        let tutor = ScriptedTutor { user in
            user.contains("German: ") ? "In English" : "Sorry, here is a summary."
        }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: Self.lyrics))
        let translator = SongLineTranslator(tutor: tutor)
        await translator.translate(box, model: .gemma4_E2B_german)
        #expect(translator.phase == .done)
        #expect(tutor.calls.count == 1 + 4)
        #expect(box.record.untranslatedLines.isEmpty)
    }

    @Test func aLineThatStaysGermanIsLeftForLater() async {
        let tutor = ScriptedTutor { user in
            if let range = user.range(of: "German: ", options: .backwards) {
                return String(user[range.upperBound...].prefix { $0 != "\n" })
            }
            return "nonsense"
        }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: "Ich hab' dich gestern noch geseh'n"))
        let translator = SongLineTranslator(tutor: tutor)
        await translator.translate(box, model: .gemma4_E2B_german)
        #expect(translator.phase == .failed("1 line didn't come back translated. Try again to fill them in."))
        #expect(box.record.lineTranslations.isEmpty)
        // Translate again says so too.
        let again = await translator.retranslate("Ich hab' dich gestern noch geseh'n", in: box, model: .gemma4_E2B_german)
        #expect(again == nil && translator.phase == .failed("The tutor gave the German back. Try again."))
    }

    @Test func explainKeepsTheNoteAndLoadsTheTutorFirst() async {
        let tutor = ScriptedTutor(loaded: nil) { _ in "Explanation: **Stand** is the past of stehen." }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: Self.lyrics))
        let translator = SongLineTranslator(tutor: tutor)
        let note = await translator.explain("An der Haltestelle stand ich lang", in: box, model: .gemma4_E2B_german)
        #expect(note == "Stand is the past of stehen.")
        #expect(box.record.noteIndex[SongText.lineKey("An der Haltestelle stand ich lang")] == note)
        #expect(translator.phase == .done && translator.explainingLine == nil)
        #expect(tutor.calls.first?.contains("Line before: Ich hab' dich gestern noch geseh'n") == true)
        #expect(tutor.calls.first?.contains("THE LINE: An der Haltestelle stand ich lang") == true)
    }

    @Test func aTutorThatDoesntLoadSaysWhy() async {
        final class Broken: TutorGenerating {
            var readyModel: MLXModel? { nil }
            var loadFailure: String? { "No room for the tutor." }
            func wasEvicted(_ model: MLXModel) -> Bool { false }
            func loadTutor(_ model: MLXModel) async {}
            func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String { "" }
            func streamReply(history: [(role: ChatRole, content: String)], system: String, model: MLXModel,
                             maxTokens: Int, temperature: Float, onPartial: @escaping (String) -> Void) async throws -> String { "" }
        }
        let box = Box(SongRecord(title: "Haltestelle", lyrics: Self.lyrics))
        let translator = SongLineTranslator(tutor: Broken())
        await translator.translate(box, model: .gemma4_E2B_german)
        #expect(translator.phase == .failed("No room for the tutor."))
    }
}
