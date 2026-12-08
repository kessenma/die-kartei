//
//  WriteInkReader.swift
//  german-ai-flashcards
//
//  "Gelesen · Read: …" under a revealed Pencil answer on the Schreiben face (Kyle, 2026-12-04:
//  while testing, show what the device read). PencilKit's own recognizer on iOS 27 (German,
//  always tried, as the ink probe does: no `supportedLanguages` gate), else Vision with language
//  correction off (`WorksheetInkReader`, the worksheet check's reader). Display only: nothing here
//  grades or pre-selects (invariant 4). Runs off the main actor; PencilKit's recognizer is its own
//  actor and Vision runs detached.
//

import Foundation
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// What the device read from the pad, and which reader read it.
struct WriteInkReading: Equatable {
    enum Reader: String { case pencilKit = "PencilKit", vision = "Vision" }
    /// Nil: nothing readable.
    var text: String?
    var reader: Reader

    /// The line the face shows.
    var line: String {
        let found = text.map { "„\($0)“" }
        let tail = " (\(reader.rawValue))"
        return BilingualLabel.choose(both: "Gelesen · Read: \(found ?? "nothing readable")" + tail,
                                     de: "Gelesen: \(found ?? "nichts Lesbares")" + tail,
                                     en: "Read: \(found ?? "nothing readable")" + tail)
    }
}

#if canImport(PencilKit) && os(iOS)
nonisolated enum WriteInkReader {
    /// PencilKit gets this long before Vision reads instead.
    static let timeout: Double = 10

    static func read(_ drawing: PKDrawing) async -> WriteInkReading {
        if #available(iOS 27, *) {
            let recognizer = PKStrokeRecognizer(preferredLanguages: InkProbeReader.preferredLanguages)
            let outcome = await InkProbeTimeout.run(seconds: timeout) { () -> String? in
                await recognizer.updateDrawing(drawing)
                return await recognizer.recognizedText()
            }
            if case .value(let text?) = outcome {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return WriteInkReading(text: trimmed, reader: .pencilKit) }
            }
        }
        let text = await Task.detached(priority: .userInitiated) { () -> String? in
            guard !drawing.bounds.isNull,
                  let image = WorksheetInkReader.inkOnWhite(drawing, area: drawing.bounds.insetBy(dx: -12, dy: -12))
            else { return nil }
            return WorksheetInkReader.recognize(image).0.first
        }.value
        return WriteInkReading(text: text, reader: .vision)
    }
}
#endif
