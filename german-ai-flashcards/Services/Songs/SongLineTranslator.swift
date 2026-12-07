//
//  SongLineTranslator.swift
//  german-ai-flashcards
//
//  The tutor's English for a song, line by line (docs/SONGS.md ▸ Zeile für Zeile), shared by both
//  apps: iOS's `SongTranslationService` drives it with MLX, Android's song reader with llama.cpp,
//  both through `TutorGenerating`. Each distinct line is translated once (a chorus sung four
//  times costs one line), eight at a time and numbered; a batch whose numbering doesn't come back,
//  or a line that comes back as its own German (`SongPrompts.isEcho`), is asked again one line at
//  a time. The song is saved after every batch, so a stopped run picks up where it left off. One
//  line can also be translated again or explained on its own, a few lines explained together,
//  and the learner can ask about the song (SongFacts.swift ▸ SongNoteKey: where those are kept).
//
//  Where the song lives is the caller's (`SongLineHost`): a SwiftData `Song` on iOS, a
//  `SongRecord` in the record store on Android.
//

import Foundation
import Observation
#if os(Android)
import SkipFuse   // Android: @Observable through Skip's registrar, so Compose sees the changes
#endif

/// The song a `SongLineTranslator` works on, read fresh before every step and written after it.
@MainActor
protocol SongLineHost {
    /// The song as it is now.
    var song: any SongFacts { get }
    /// Every line's English, replacing what was there, and the tutor that wrote it.
    func saveTranslations(_ glosses: [SongLineGloss], model: MLXModel)
    /// The tutor's note on one line.
    func saveNote(_ note: String, for line: String)
}

@Observable
@MainActor
final class SongLineTranslator {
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
    /// The lines being explained together right now.
    private(set) var explainingPassage: [String]?
    /// The question being answered right now.
    private(set) var askingQuestion: String?
    private var cancelRequested = false

    var isRunning: Bool {
        switch phase {
        case .loadingModel, .translating, .explaining: true
        default: false
        }
    }

    /// Translating the whole song (or loading the tutor for it), not one line, passage or question.
    var isTranslatingSong: Bool {
        isRunning && explainingLine == nil && retranslatingLine == nil && explainingPassage == nil && askingQuestion == nil
    }

    /// The tutor (iOS's MLX service, Android's `TutorStore`).
    private let tutor: any TutorGenerating

    init(tutor: any TutorGenerating) {
        self.tutor = tutor
    }

    func cancel() { cancelRequested = true }

    private func ensureLoaded(_ model: MLXModel) async -> Bool {
        if tutor.readyModel != model {
            phase = .loadingModel
            statusText = "Loading \(model.rawValue)…"
            await tutor.loadTutor(model)
        }
        guard tutor.readyModel == model else {
            phase = .failed(tutor.loadFailure ?? "Couldn't load \(model.rawValue).")
            return false
        }
        return true
    }

    /// English for every line that has none yet, or only for `only`.
    func translate(_ host: some SongLineHost, model: MLXModel, only: [String]? = nil) async {
        cancelRequested = false
        let scope = only.map { lines in Set(lines.map(SongText.lineKey)) }
        func untranslated() -> [String] {
            host.song.untranslatedLines.filter { scope?.contains(SongText.lineKey($0)) ?? true }
        }
        let total = only?.count ?? host.song.distinctLines.count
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

            let song = host.song
            // Numbering lost: every line goes to the one-line prompt below.
            let english = await translateNumbered(batch, title: song.title, artist: song.artist, model: model)
                ?? Array(repeating: "", count: batch.count)
            var glosses = host.song.lineTranslations
            for (line, text) in zip(batch, english) where !cancelRequested {
                var answer = text
                // The German handed back (the first verse of „Nur zu weit“ on a tutor came back
                // as its own German, commas added): ask once more, on its own, with an example.
                if answer.isEmpty || SongPrompts.isEcho(german: line, english: answer) {
                    answer = await translateOne(line, title: song.title, artist: song.artist, model: model) ?? ""
                }
                if !answer.isEmpty, !SongPrompts.isEcho(german: line, english: answer) {
                    glosses = SongLineGloss.upsert(glosses, german: line, english: answer)
                }
            }
            host.saveTranslations(glosses, model: model)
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

    private func translateOne(_ line: String, title: String, artist: String, model: MLXModel) async -> String? {
        guard let raw = try? await tutor.complete(
            system: SongPrompts.translateSystem,
            user: SongPrompts.translateOneUser(line, title: title, artist: artist),
            model: model,
            maxTokens: SongPrompts.translateTokens(for: [line])
        ) else { return nil }
        let answer = SongPrompts.single(ConversationPrompts.stripThinkBlocks(raw))
        return answer.isEmpty ? nil : answer
    }

    private func translateNumbered(_ lines: [String], title: String, artist: String, model: MLXModel) async -> [String]? {
        guard let raw = try? await tutor.complete(
            system: SongPrompts.translateSystem,
            user: SongPrompts.translateUser(lines, title: title, artist: artist),
            model: model,
            maxTokens: SongPrompts.translateTokens(for: lines)
        ) else { return nil }
        return SongPrompts.numbered(ConversationPrompts.stripThinkBlocks(raw), count: lines.count)
    }

    /// One line translated anew (the line sheet's „Translate again“), replacing its English.
    @discardableResult
    func retranslate(_ line: String, in host: some SongLineHost, model: MLXModel) async -> String? {
        cancelRequested = false
        retranslatingLine = line
        defer { retranslatingLine = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .translating
        statusText = "Translating the line…"
        let song = host.song
        guard let answer = await translateOne(line, title: song.title, artist: song.artist, model: model),
              !SongPrompts.isEcho(german: line, english: answer) else {
            phase = .failed("The tutor gave the German back. Try again.")
            return nil
        }
        host.saveTranslations(SongLineGloss.upsert(host.song.lineTranslations, german: line, english: answer), model: model)
        phase = .done
        statusText = ""
        return answer
    }

    /// The tutor's note on one line, kept with the song. Returns it, or nil on failure.
    @discardableResult
    func explain(_ line: String, in host: some SongLineHost, model: MLXModel) async -> String? {
        cancelRequested = false
        explainingLine = line
        defer { explainingLine = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .explaining
        statusText = "Reading the line…"
        let song = host.song
        let lines = song.stanzas.joined().map { $0 }
        let index = lines.firstIndex { SongText.lineKey($0) == SongText.lineKey(line) }
        let before = index.flatMap { $0 > 0 ? lines[$0 - 1] : nil }
        let after = index.flatMap { $0 + 1 < lines.count ? lines[$0 + 1] : nil }
        let user = SongPrompts.explainUser(
            line: line, before: before, after: after, title: song.title, artist: song.artist,
            english: song.translationIndex[SongText.lineKey(line)]
        )
        guard let raw = try? await tutor.complete(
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
        host.saveNote(note, for: line)
        phase = .done
        statusText = ""
        return note
    }

    /// A few lines explained together, kept with the song. Returns the explanation, or nil.
    @discardableResult
    func explain(lines: [String], in host: some SongLineHost, model: MLXModel) async -> String? {
        let lines = Array(lines.prefix(SongPrompts.passageLimit))
        guard !lines.isEmpty else { return nil }
        if lines.count == 1 { return await explain(lines[0], in: host, model: model) }
        cancelRequested = false
        explainingPassage = lines
        defer { explainingPassage = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .explaining
        statusText = "Reading the lines…"
        let song = host.song
        let all = song.stanzas.joined().map { $0 }
        let first = all.firstIndex { SongText.lineKey($0) == SongText.lineKey(lines[0]) }
        let last = all.lastIndex { SongText.lineKey($0) == SongText.lineKey(lines[lines.count - 1]) }
        let before = first.flatMap { $0 > 0 ? all[$0 - 1] : nil }
        let after = last.flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil }
        let user = SongPrompts.explainPassageUser(
            lines: lines, english: lines.map { song.english(for: $0) }, before: before, after: after,
            title: song.title, artist: song.artist
        )
        guard let note = await answer(system: SongPrompts.explainSystem, user: user, model: model,
                                      maxTokens: SongPrompts.explainPassageTokens) else { return nil }
        host.saveNote(note, for: SongNoteKey.passage(lines))
        phase = .done
        statusText = ""
        return note
    }

    /// The learner's question about the song, answered from its lyrics and kept with it.
    @discardableResult
    func ask(_ question: String, in host: some SongLineHost, model: MLXModel) async -> String? {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return nil }
        cancelRequested = false
        askingQuestion = question
        defer { askingQuestion = nil }
        guard await ensureLoaded(model) else { return nil }
        phase = .explaining
        statusText = "Reading the song…"
        let song = host.song
        let earlier = song.questions.reversed()
            .filter { $0.question.caseInsensitiveCompare(question) != .orderedSame }
            .map { (question: $0.question, answer: $0.answer) }
        let user = SongPrompts.askUser(question: question, lines: song.distinctLines, title: song.title,
                                       artist: song.artist, earlier: Array(earlier))
        guard let reply = await answer(system: SongPrompts.askSystem, user: user, model: model,
                                       maxTokens: SongPrompts.askTokens) else { return nil }
        host.saveNote(reply, for: SongNoteKey.question(question))
        phase = .done
        statusText = ""
        return reply
    }

    /// One tutor answer, tidied; on failure the phase says so.
    private func answer(system: String, user: String, model: MLXModel, maxTokens: Int) async -> String? {
        guard let raw = try? await tutor.complete(system: system, user: user, model: model, maxTokens: maxTokens) else {
            phase = .failed("The tutor didn't answer. Try again.")
            return nil
        }
        let text = SongPrompts.cleanedExplanation(ConversationPrompts.stripThinkBlocks(raw))
        guard !text.isEmpty else {
            phase = .failed("The tutor didn't answer. Try again.")
            return nil
        }
        return text
    }
}
