//
//  SongTranslationService.swift
//  german-ai-flashcards
//
//  The tutor's English for a song, line by line (docs/SONGS.md ▸ Zeile für Zeile), on iOS: the
//  shared `SongLineTranslator` (SongLineTranslator.swift, also Android's) run on MLX, with the
//  song a SwiftData `Song` saved after every batch. The screens keep this name and API.
//

import Foundation
import SwiftData

@MainActor
final class SongTranslationService {
    typealias Phase = SongLineTranslator.Phase

    private let engine: SongLineTranslator
    private let modelContext: ModelContext

    init(mlxService: MLXGenerationService, modelContext: ModelContext) {
        self.engine = SongLineTranslator(tutor: SongTutor(mlxService))
        self.modelContext = modelContext
    }

    var phase: Phase { engine.phase }
    var progress: Double { engine.progress }
    var statusText: String { engine.statusText }
    /// The line being explained right now.
    var explainingLine: String? { engine.explainingLine }
    /// The line being translated again right now.
    var retranslatingLine: String? { engine.retranslatingLine }
    var isRunning: Bool { engine.isRunning }
    var isTranslatingSong: Bool { engine.isTranslatingSong }
    /// The lines being explained together right now.
    var explainingPassage: [String]? { engine.explainingPassage }
    /// The question being answered right now.
    var askingQuestion: String? { engine.askingQuestion }

    func cancel() { engine.cancel() }

    /// English for every line that has none yet, or only for `only`.
    func translate(_ song: Song, model: MLXModel, only: [String]? = nil) async {
        await engine.translate(SongModelHost(model: song, context: modelContext), model: model, only: only)
    }

    /// One line translated anew (the line sheet's „Translate again“), replacing its English.
    @discardableResult
    func retranslate(_ line: String, in song: Song, model: MLXModel) async -> String? {
        await engine.retranslate(line, in: SongModelHost(model: song, context: modelContext), model: model)
    }

    /// The tutor's note on one line, kept with the song. Returns it, or nil on failure.
    @discardableResult
    func explain(_ line: String, in song: Song, model: MLXModel) async -> String? {
        await engine.explain(line, in: SongModelHost(model: song, context: modelContext), model: model)
    }

    /// A few lines explained together, kept with the song.
    @discardableResult
    func explain(lines: [String], in song: Song, model: MLXModel) async -> String? {
        await engine.explain(lines: lines, in: SongModelHost(model: song, context: modelContext), model: model)
    }

    /// The learner's question about the song, answered and kept with it.
    @discardableResult
    func ask(_ question: String, in song: Song, model: MLXModel) async -> String? {
        await engine.ask(question, in: SongModelHost(model: song, context: modelContext), model: model)
    }
}

/// A SwiftData song for the shared translator: written as the service always wrote it.
@MainActor
struct SongModelHost: SongLineHost {
    let model: Song
    let context: ModelContext

    var song: any SongFacts { model }

    func saveTranslations(_ glosses: [SongLineGloss], model tutor: MLXModel) {
        model.setTranslations(glosses)
        model.translationModelRaw = tutor.rawValue
        try? context.save()
    }

    func saveNote(_ note: String, for line: String) {
        model.setNote(note, for: line)
        try? context.save()
    }
}
