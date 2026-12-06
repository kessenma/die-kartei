//
//  SongTranslationService.swift
//  german-ai-flashcards
//
//  The tutor's English for a song, line by line (docs/SONGS.md ▸ Zeile für Zeile). Each distinct
//  line is translated once (a chorus sung four times costs one line), eight at a time and
//  numbered; a batch whose numbering doesn't come back is asked again one line at a time. The
//  song is saved after every batch, so a stopped run picks up where it left off. One line can
//  also be explained on its own.
//

import Foundation
import SwiftData

@Observable
@MainActor
final class SongTranslationService {
    enum Phase: Equatable {
        case idle, loadingModel, translating, explaining, done, cancelled
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var progress: Double = 0
    private(set) var statusText = ""
    /// The line being explained right now.
    private(set) var explainingLine: String?
    /// The line being translated again right now.
    private(set) var retranslatingLine: String?
    private var cancelRequested = false

    var isRunning: Bool {
        switch phase {
        case .loadingModel, .translating, .explaining: true
        default: false
        }
    }

    private let mlxService: MLXGenerationService
    private let modelContext: ModelContext

    init(mlxService: MLXGenerationService, modelContext: ModelContext) {
        self.mlxService = mlxService
        self.modelContext = modelContext
    }

    func cancel() { cancelRequested = true }

    private func ensureLoaded(_ model: MLXModel) async -> Bool {
        if !mlxService.isModelLoaded || mlxService.currentModel != model {
            phase = .loadingModel
            statusText = "Loading \(model.rawValue)…"
            await mlxService.loadModel(model)
        }
        guard mlxService.isModelLoaded, mlxService.currentModel == model else {
            phase = .failed(mlxService.loadError ?? "Couldn't load \(model.rawValue).")
            return false
        }
        return true
    }

    /// English for every line that has none yet, or only for `only`.
    func translate(_ song: Song, model: MLXModel, only: [String]? = nil) async {
        cancelRequested = false
        let scope = only.map { lines in Set(lines.map(SongText.lineKey)) }
        func untranslated() -> [String] {
            song.untranslatedLines.filter { scope?.contains(SongText.lineKey($0)) ?? true }
        }
        let total = only?.count ?? song.distinctLines.count
        var pending = untranslated()
        guard total > 0 else {
            phase = .failed("This song has no lines to translate.")
            return
        }
        guard !pending.isEmpty else {
            phase = .done
            return
        }
        guard await ensureLoaded(model) else { return }

        phase = .translating
        while !pending.isEmpty, !cancelRequested {
            let batch = Array(pending.prefix(SongPrompts.batchSize))
            pending.removeFirst(batch.count)
            let done = total - untranslated().count
            progress = Double(done) / Double(total)
            statusText = "Line \(done + 1) of \(total)…"

            // Numbering lost: every line goes to the one-line prompt below.
            let english = await translateNumbered(batch, song: song, model: model)
                ?? Array(repeating: "", count: batch.count)
            var glosses = song.lineTranslations
            for (line, text) in zip(batch, english) where !cancelRequested {
                var answer = text
                // The German handed back (the first verse of „Nur zu weit“ on a tutor came back
                // as its own German, commas added): ask once more, on its own, with an example.
                if answer.isEmpty || SongPrompts.isEcho(german: line, english: answer) {
                    answer = await translateOne(line, song: song, model: model) ?? ""
                }
                if !answer.isEmpty, !SongPrompts.isEcho(german: line, english: answer) {
                    glosses = SongLineGloss.upsert(glosses, german: line, english: answer)
                }
            }
            song.setTranslations(glosses)
            song.translationModelRaw = model.rawValue
            try? modelContext.save()
        }
        let left = untranslated().count
        progress = Double(total - left) / Double(total)
        if cancelRequested {
            phase = .cancelled
            statusText = "Stopped. \(total - left) of \(total) lines done."
        } else if left == 0 {
            phase = .done
            statusText = "Fertig!"
        } else {
            phase = .failed("\(left) \(left == 1 ? "line" : "lines") didn't come back translated. Try again to fill them in.")
        }
    }

    private func translateOne(_ line: String, song: Song, model: MLXModel) async -> String? {
        guard let raw = try? await mlxService.generateText(
            system: SongPrompts.translateSystem,
            user: SongPrompts.translateOneUser(line, title: song.title, artist: song.artist),
            model: model,
            maxTokens: SongPrompts.translateTokens(for: [line])
        ) else { return nil }
        let answer = SongPrompts.single(ConversationPrompts.stripThinkBlocks(raw))
        return answer.isEmpty ? nil : answer
    }

    private func translateNumbered(_ lines: [String], song: Song, model: MLXModel) async -> [String]? {
        guard let raw = try? await mlxService.generateText(
            system: SongPrompts.translateSystem,
            user: SongPrompts.translateUser(lines, title: song.title, artist: song.artist),
            model: model,
            maxTokens: SongPrompts.translateTokens(for: lines)
        ) else { return nil }
        return SongPrompts.numbered(ConversationPrompts.stripThinkBlocks(raw), count: lines.count)
    }

    /// One line translated anew (the line sheet's „Translate again“), replacing its English.
    @discardableResult
    func retranslate(_ line: String, in song: Song, model: MLXModel) async -> String? {
        cancelRequested = false
        retranslatingLine = line
        defer { retranslatingLine = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .translating
        statusText = "Translating the line…"
        guard let answer = await translateOne(line, song: song, model: model),
              !SongPrompts.isEcho(german: line, english: answer) else {
            phase = .failed("The tutor gave the German back. Try again.")
            return nil
        }
        song.setTranslation(answer, for: line)
        song.translationModelRaw = model.rawValue
        try? modelContext.save()
        phase = .done
        statusText = ""
        return answer
    }

    /// The tutor's note on one line, kept with the song. Returns it, or nil on failure.
    @discardableResult
    func explain(_ line: String, in song: Song, model: MLXModel) async -> String? {
        cancelRequested = false
        explainingLine = line
        defer { explainingLine = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .explaining
        statusText = "Reading the line…"
        let lines = song.stanzas.joined().map { $0 }
        let index = lines.firstIndex { SongText.lineKey($0) == SongText.lineKey(line) }
        let before = index.flatMap { $0 > 0 ? lines[$0 - 1] : nil }
        let after = index.flatMap { $0 + 1 < lines.count ? lines[$0 + 1] : nil }
        let user = SongPrompts.explainUser(
            line: line, before: before, after: after, title: song.title, artist: song.artist,
            english: song.translationIndex[SongText.lineKey(line)]
        )
        guard let raw = try? await mlxService.generateText(
            system: SongPrompts.explainSystem, user: user, model: model, maxTokens: SongPrompts.explainTokens
        ) else {
            phase = .failed("The tutor didn't answer. Try again.")
            return nil
        }
        let note = SongPrompts.cleanedExplanation(ConversationPrompts.stripThinkBlocks(raw))
        guard !note.isEmpty else {
            phase = .failed("The tutor didn't answer. Try again.")
            return nil
        }
        song.setNote(note, for: line)
        try? modelContext.save()
        phase = .done
        statusText = ""
        return note
    }
}
