//
//  WriteFaceFeedbackAppTests.swift
//  german-ai-flashcardsTests
//
//  The app side of Kyle's Schreiben feedback (docs/WRITING_RECALL.md ▸ Decided 2026-12-04): the
//  marked answer isn't colour-only, the options share their keys with Settings, the debug
//  screens exist. The rules themselves are tested in DieKarteiCore (WriteFaceFeedbackTests).
//

import Foundation
import SwiftUI
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct WriteFaceFeedbackAppTests {

    /// Each marked run carries a shape besides its colour: an underline (wrong, missing) or a
    /// strikethrough (extra); the letters read back as the learner wrote them, plus the missing ones.
    @Test func theMarkedAnswerIsNotColourOnly() {
        let parts = WrittenAnswerDiff.letters(typed: "Anwenndung", expected: "Anwendungg")
        let text = WriteAnswerFace.diffText(parts, prefix: "You wrote: ")
        #expect(String(text.characters).hasPrefix("You wrote: Anwenn"))
        for run in text.runs {
            let piece = String(text[run.range].characters)
            guard run.foregroundColor == .red || run.foregroundColor == .green else { continue }
            #expect(run.underlineStyle != nil || run.strikethroughStyle != nil, "\(piece) is colour only")
        }
        #expect(text.runs.contains { $0.strikethroughStyle != nil })
        #expect(text.runs.contains { $0.underlineStyle != nil })
    }

    /// The start screen's options and Settings ▸ Flashcards bind the same keys (`@AppStorage`).
    @Test func theOptionsUseTheSharedKeys() {
        #expect(CardStudyPrefs.writeFaceSlipKey == "cards.writeFaceSlip")
        #expect(CardStudyPrefs.writeFaceCardsKey == "cards.writeFaceCards")
        #expect(CardStudyPrefs.writeFaceShowReadingKey == "cards.writeFaceShowReading")
        #expect(CardStudyPrefs.writeFacePadFrameKey == "cards.writeFacePadFrame")
        let defaults = UserDefaults(suiteName: "writeFaceFeedbackApp-\(UUID().uuidString)")!
        #expect(WriteSlipRule.stored(defaults) == .mild)
        #expect(WriteCardFilter.stored(defaults) == .all)
    }

    /// Every new state has its debug screen (docs/WRITING_RECALL.md ▸ Debug launch arguments).
    @Test func theNewStatesHaveDebugScreens() {
        #if DEBUG
        for name in ["writeOptions", "writeOptionsEmpty", "writeLowercase", "writeSpelling", "writeRetry", "writeInk"] {
            #expect(WriteFaceDebugOpen(argument: name) != nil, "\(name)")
        }
        #expect(WriteFaceDebugOpen.writeOptions.showsSetup)
        #expect(WriteFaceDebugOpen.writeInk.script?.ink == "die Berechtigung")
        #expect(WriteFaceDebugOpen.writeRetry.script?.rewrite == "die Berechtigung")
        #endif
    }

    /// The reading line names its reader and quotes what was read (display only).
    @Test func theReadingLineNamesItsReader() {
        #expect(WriteInkReading(text: "Berechtigung", reader: .pencilKit).line == "Gelesen · Read: „Berechtigung“ (PencilKit)")
        #expect(WriteInkReading(text: nil, reader: .vision).line == "Gelesen · Read: nothing readable (Vision)")
    }
}
