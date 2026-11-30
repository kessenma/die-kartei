import Foundation
import Testing
@testable import DieKarteiCore

/// The Schreiben check's shared flow (`WritingCheckRunner`, WritingTutor.swift) on a scripted
/// tutor: what Android's `TutorStore` and iOS's MLX tutor both run.
@MainActor
@Suite struct WritingCheckRunnerTests {
    final class ScriptedTutor: WritingTutor {
        var modelID: String { "test/scripted" }
        var refusal: String?
        var calls: [(system: String, user: String)] = []

        func prepare() async -> String? { refusal }

        func reply(system: String, user: String, maxTokens: Int) async throws -> String {
            calls.append((system, user))
            if system == WritingTutorCheck.commentSystem {
                return "Clear and well ordered; keep an eye on the Dativ after mit."
            }
            return """
            1: richtig ; - ; - ; -
            2: falsch ; Ich fahre mit dem Bus. ; dative after mit ; dativ
            3: unsicher ; - ; not sure ; -
            """
        }
    }

    static func essay() -> JournalEntryRecord {
        var entry = JournalEntryRecord.essay(de: "Wie kommst du zur Arbeit?", en: nil, promptID: nil, source: .own,
                                             focus: .dativ, target: 3...20, level: .a2)
        entry.text = "Ich wohne in Köln. Ich fahre mit den Bus. Das dauert zwanzig Minuten."
        return entry
    }

    @Test func anEssayIsCheckedScoredAndKept() async throws {
        var entry = Self.essay()
        let tutor = ScriptedTutor()
        let runner = WritingCheckRunner()
        var hint = false
        await runner.run(entry: entry, tutor: tutor, memoryHint: { hint = true; return "Watch: dem/den." }) { check, text in
            entry.record(check, checkedText: text)
        }
        #expect(runner.phase == .finished && hint)
        #expect(tutor.calls.count == 2)
        #expect(tutor.calls[0].system.contains("Watch: dem/den.") && tutor.calls[0].system.contains("Dativ"))
        let check = try #require(entry.check)
        #expect(check.sentences.map(\.outcome) == [.ok, .fix, .unsure])
        #expect(check.sentences[1].corrected == "Ich fahre mit dem Bus." && check.sentences[1].categoryRaw == "dativ")
        #expect(check.comment?.hasPrefix("Clear") == true && !check.commentIsFallback)
        #expect(check.score?.ok == 1 && check.score?.fix == 1 && check.score?.words == 13)
        #expect(entry.checkedModelID == "test/scripted" && !entry.checkIsStale)

        let applied = try #require(WritingCheckRunner.applying(check.sentences[1], to: entry.text, check: entry.check))
        #expect(applied.text == "Ich wohne in Köln. Ich fahre mit dem Bus. Das dauert zwanzig Minuten.")
        #expect(applied.check.sentences[1].applied)
        #expect(WritingCheckRunner.applying(check.sentences[0], to: entry.text, check: entry.check) == nil)
    }

    @Test func aTagebuchLeavesEnglishAloneAndAnUnreadyTutorSaysWhy() async {
        var page = JournalEntryRecord(kind: .tagebuch, level: .a2)
        page.text = "Today was a long day at work. Ich bin sehr müde."
        let tutor = ScriptedTutor()
        let runner = WritingCheckRunner()
        var saved: WritingCheck?
        await runner.run(entry: page, tutor: tutor, memoryHint: { "" }) { check, _ in saved = check }
        #expect(saved?.sentences.first?.outcome == .skipped)
        #expect(saved?.score == nil)

        tutor.refusal = "No tutor is on this phone."
        let second = WritingCheckRunner()
        await second.run(entry: page, tutor: tutor, memoryHint: { "" }) { _, _ in Issue.record("saved") }
        #expect(second.phase == .failed("No tutor is on this phone."))
        #expect(second.statusText == "No tutor is on this phone.")
    }

    @Test func theWordCreditAndTheTimelineAreShared() {
        var entry = JournalEntryRecord(kind: .tagebuch, level: .a2)
        entry.text = "eins zwei drei"
        #expect(JournalEntries.wordsToCredit(entry) == nil)
        entry.text = Array(repeating: "Wort", count: 12).joined(separator: " ")
        #expect(JournalEntries.wordsToCredit(entry) == 12)
        entry.creditedWords = 12
        #expect(JournalEntries.wordsToCredit(entry) == nil)
        let months = JournalEntries.months([entry, Self.essay()])
        #expect(months.count == 1 && months[0].entries.count == 2)
        #expect(JournalEntries.Filter.aufsatz.includes(Self.essay()) && !JournalEntries.Filter.tagebuch.includes(Self.essay()))
    }

    @Test func strayNounsMatchTheWorksheetGate() {
        #expect(WorksheetStrayNouns.find(in: "Ich kaufe ein Brot mit Eiern.", context: ["Ich kaufe ein Brot."]) == ["Eiern"])
        #expect(WorksheetStrayNouns.find(in: "Ich fahre mit dem Bus.", context: ["Ich fahre mit den Bus."]).isEmpty)
    }
}
