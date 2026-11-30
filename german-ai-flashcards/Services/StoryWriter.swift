//
//  StoryWriter.swift
//  german-ai-flashcards
//
//  The text half of writing a story, moved out of StoryStudyService unchanged: load the tutor,
//  stream the story, then the speakers, questions, key points and glossary, each with its phase,
//  status line and progress. iOS's `StoryStudyService` runs it on MLX (and adds the pictures
//  after); Android runs it on llama.cpp. The tutor and the story come in through two small
//  protocols, so both apps write a story with the same steps. Foundation only (DieKarteiCore).
//

import Foundation
import Observation
#if os(Android)
import SkipFuse
#endif

extension StoryStudyService {
    enum Phase: Equatable {
        case idle
        case loadingModel
        case writing
        case questions
        case glossary
        case illustrating
        case done
        case failed(String)
    }

    /// Sub-steps of the illustration phase, so the overlay can say what the wait is for.
    enum ImageStage: Equatable {
        case planning          // LLM is writing the scene descriptions
        case loadingPipeline   // diffusion pipeline is loading
        case rendering         // an image is actually being drawn
    }
}

/// What writing a story needs from the tutor runtime on top of ``TutorGenerating``: loading the
/// story's model, and the long streamed call the story itself is written with. iOS:
/// `MLXGenerationService`; Android: `TutorStore`.
@MainActor
protocol StoryTutor: TutorGenerating {
    /// Loads `model` unless it's the one in memory. True once it is.
    func readyForStory(_ model: MLXModel) async -> Bool
    /// Long-form output at a sampling temperature, streamed (live `streamingTokenCount`), ending
    /// early with the partial text after `stopWriting()`.
    func writeStreamed(system: String, user: String, model: MLXModel, maxTokens: Int,
                       temperature: Float) async throws -> String
    /// Tokens of the streamed call so far.
    var streamingTokenCount: Int { get }
    /// Asks the call in flight to stop.
    func stopWriting()
}

/// The story being written: iOS's `StudyStory`, Android's record in a box.
@MainActor
protocol StoryDraft: AnyObject, StudyStoryFacts {
    var title: String { get set }
    var storyText: String { get set }
    var englishText: String? { get set }
    var keyPoints: [String] { get set }
    var modelRaw: String? { get set }
    var generationComplete: Bool { get set }
    func setQuestions(_ questions: [StoryQuestion])
    func setGlossary(_ entries: [GlossaryEntry])
    func setSpeakers(_ speakers: [StorySpeaker])
}

@Observable
@MainActor
final class StoryWriter {
    var phase: StoryStudyService.Phase = .idle
    var progress: Double = 0
    var statusText: String = ""
    /// True once the learner asked this run to stop.
    var stopRequested = false
    /// True while the on-demand English translation is generating.
    var isTranslating = false

    /// The tutor this writer writes with, fixed for its lifetime.
    let model: MLXModel
    @ObservationIgnored let tutor: any StoryTutor
    /// Saves the story where it's kept (iOS: the model context; Android: the record store).
    @ObservationIgnored let save: () -> Void

    init(tutor: any StoryTutor, model: MLXModel, save: @escaping () -> Void) {
        self.tutor = tutor
        self.model = model
        self.save = save
    }

    var isRunning: Bool {
        switch phase {
        case .idle, .done, .failed: return false
        default: return true
        }
    }

    /// Live token count while the story streams in.
    var streamingTokenCount: Int { tutor.streamingTokenCount }

    /// Ask the current run to stop. Takes effect immediately during the streamed story call;
    /// between the shorter question/glossary calls it stops at the next step boundary.
    func stop() {
        stopRequested = true
        tutor.stopWriting()
    }

    func ensureModelReady() async -> Bool {
        await tutor.readyForStory(model)
    }

    /// The story's text, speakers, questions, key points and glossary. True when the story is
    /// complete (`generationComplete`, saved); false when it failed (`phase` is `.failed`) or was
    /// stopped (`.idle`). `weaveWords` (optional) are learner-profile words the story should
    /// naturally work in; empty keeps the prompt as before.
    func writeText(
        for story: some StoryDraft,
        questionCount: Int,
        kinds: [StoryQuestion.Kind],
        weaveWords: [String] = []
    ) async -> Bool {
        stopRequested = false
        phase = .loadingModel
        progress = 0
        statusText = "Loading \(model.rawValue)…"
        story.modelRaw = model.rawValue

        guard await ensureModelReady() else {
            phase = .failed(tutor.loadFailure ?? "Couldn’t load \(model.rawValue).")
            return false
        }

        // 1. The story itself (streamed).
        phase = .writing
        statusText = "Geschichte wird geschrieben…"
        progress = 0.05
        guard await writeStory(for: story, weaveWords: weaveWords) else { return false } // sets its own phase on failure/stop
        progress = 0.55

        // 1b. Speaker roster (dialogue/e-mail only) so listening can voice each speaker distinctly.
        if story.genre.hasNamedSpeakers, !stopRequested {
            await extractSpeakers(for: story)
        }

        // 2. Questions — one call per selected kind so each prompt carries a single JSON shape.
        phase = .questions
        var questions: [StoryQuestion] = []
        let perKind = StoryStudyService.splitCount(questionCount, across: kinds.count)
        for (index, kind) in kinds.enumerated() {
            guard !stopRequested else { phase = .idle; return false }
            statusText = "Fragen werden erstellt — \(kind.label)…"
            questions += await makeQuestions(for: story, kind: kind, count: perKind[index])
            progress = 0.55 + 0.3 * (Double(index + 1) / Double(kinds.count))
        }
        story.setQuestions(questions)
        save()

        // 2b. Key points for Hören ▸ Worum geht's? (non-fatal; the compare step can make them later).
        guard !stopRequested else { phase = .idle; return false }
        statusText = "Kernpunkte werden erstellt…"
        _ = await makeKeyPoints(for: story)

        // 3. Glossary (non-fatal if it fails).
        guard !stopRequested else { phase = .idle; return false }
        phase = .glossary
        statusText = "Glossar wird erstellt…"
        progress = 0.9
        await makeGlossary(for: story)

        // The story is complete from here on — illustrations are a bonus that can never
        // fail or roll back a finished story.
        story.generationComplete = true
        save()
        return true
    }

    /// The end of a run that wrote the story (pictures or not, stopped during the pictures or not).
    func finish() {
        progress = 1
        phase = .done
        statusText = "Fertig!"
    }

    // MARK: - Step 1: story

    private func writeStory(for story: some StoryDraft, weaveWords: [String] = []) async -> Bool {
        let level = story.level
        // Leicht lesen: the language of `level`, the length of the level above.
        let lengthLevel = story.easyReading ? level.oneAbove : level
        let prompt = StoryStudyService.storyPrompt(topic: story.topic, level: level, genre: story.genre,
                                                   weaveWords: weaveWords,
                                                   easyLength: story.easyReading ? lengthLevel : nil)
        do {
            var raw = try await tutor.writeStreamed(
                system: prompt.system, user: prompt.user, model: model,
                maxTokens: lengthLevel.storyMaxTokens, temperature: 0.75
            )
            if stopRequested { phase = .idle; return false }

            var parsed = StoryStudyService.parseStory(raw)
            // One retry if the model came back far short of the level's target.
            if StoryStudyService.wordCount(of: parsed.text) < lengthLevel.storyWordRange.lowerBound / 2 {
                statusText = "Die Geschichte war zu kurz — zweiter Versuch…"
                raw = try await tutor.writeStreamed(
                    system: prompt.system, user: prompt.user, model: model,
                    maxTokens: lengthLevel.storyMaxTokens, temperature: 0.75
                )
                if stopRequested { phase = .idle; return false }
                let second = StoryStudyService.parseStory(raw)
                if StoryStudyService.wordCount(of: second.text) > StoryStudyService.wordCount(of: parsed.text) {
                    parsed = second
                }
            }

            guard StoryStudyService.wordCount(of: parsed.text) >= 30 else {
                phase = .failed("The story came back too short. Try again — or try a simpler topic.")
                return false
            }

            story.title = parsed.title ?? story.topic
            story.storyText = parsed.text
            save()
            return true
        } catch is CancellationError {
            phase = .idle
            return false
        } catch {
            phase = .failed("Story generation failed: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Step 1b: speaker roster (dialogue/e-mail)

    /// Extract the named speakers of a dialogue/e-mail story and a voice role (male/female/boy/girl)
    /// for each, so listening mode can assign a distinct voice per speaker. Non-fatal: on any
    /// failure, listening falls back to appearance-order voice assignment.
    private func extractSpeakers(for story: some StoryDraft) async {
        statusText = "Sprecher werden erkannt…"
        do {
            let raw = try await tutor.complete(
                system: StoryStudyService.speakersSystem,
                user: StoryStudyService.speakersUser(storyText: story.storyText),
                model: model, maxTokens: StoryStudyService.speakersMaxTokens
            )
            let speakers = StoryStudyService.parseSpeakers(raw)
            if !speakers.isEmpty {
                story.setSpeakers(speakers)
                save()
            }
        } catch {
            // Non-fatal.
        }
    }

    // MARK: - Step 2: questions

    private func makeQuestions(for story: some StoryDraft, kind: StoryQuestion.Kind, count: Int) async -> [StoryQuestion] {
        guard count > 0 else { return [] }
        do {
            let raw = try await tutor.complete(
                system: StoryStudyService.questionsSystem(level: story.level),
                user: StoryStudyService.questionsUser(kind: kind, count: count, storyText: story.storyText),
                model: model,
                maxTokens: StoryStudyService.questionsMaxTokens(count: count)
            )
            return StoryStudyService.normalizeQuestions(raw, kind: kind, count: count, story: story.storyText)
        } catch {
            return []
        }
    }

    // MARK: - Step 3: glossary

    private func makeGlossary(for story: some StoryDraft) async {
        do {
            let raw = try await tutor.complete(
                system: StoryStudyService.glossarySystem,
                user: StoryStudyService.glossaryUser(storyText: story.storyText),
                model: model, maxTokens: StoryStudyService.glossaryMaxTokens
            )
            let entries = StoryStudyService.parseGlossary(raw)
            if !entries.isEmpty {
                story.setGlossary(entries)
                save()
            }
        } catch {
            // Non-fatal — the story reads fine without a glossary.
        }
    }

    // MARK: - Key points (Hören ▸ Worum geht's?)

    /// Three or four English key points a listener's summary is compared with. Written once; a
    /// story that has them is left alone. Returns whether the story has points afterwards. Safe to
    /// call on demand for stories made before key points existed (it loads the model if needed).
    @discardableResult
    func makeKeyPoints(for story: some StoryDraft) async -> Bool {
        if story.hasKeyPoints { return true }
        guard await ensureModelReady() else { return false }
        do {
            let raw = try await tutor.complete(
                system: GistPrompts.keyPointsSystem,
                user: GistPrompts.keyPointsUser(title: story.title, text: story.storyText),
                model: model, maxTokens: 200
            )
            let points = GistPrompts.parseKeyPoints(raw)
            guard !points.isEmpty else { return false }
            story.keyPoints = points
            save()
            return true
        } catch {
            return false
        }
    }

    // MARK: - On-demand translation

    /// Generate (once) and cache the story's English translation. Returns false on failure.
    ///
    /// Safe to call from two places at once: if the post-generation background pass already owns
    /// this story, the second caller returns immediately and just waits for `story.englishText`
    /// to appear (the reader redraws when it's saved).
    func translateIfNeeded(for story: some StoryDraft) async -> Bool {
        if let existing = story.englishText, !existing.isEmpty { return true }
        guard StoryTranslationTracker.shared.begin(story.id) else { return true }
        isTranslating = true
        defer {
            isTranslating = false
            StoryTranslationTracker.shared.end(story.id)
        }
        guard await ensureModelReady() else { return false }

        do {
            let raw = try await tutor.complete(
                system: StoryStudyService.translationSystem,
                user: StoryStudyService.translationUser(storyText: story.storyText), model: model,
                maxTokens: story.level.storyMaxTokens
            )
            guard let cleaned = StoryStudyService.parseTranslation(raw) else { return false }
            story.englishText = cleaned
            save()
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Translation tracker

/// Which stories are having their English translation written right now, shared across every
/// writer. The setup screen's background pass and the story screen each build their own, so
/// without this they'd happily translate the same story twice; it also lets the story screen show
/// "Translating…" for a run it didn't start.
@Observable
@MainActor
final class StoryTranslationTracker {
    static let shared = StoryTranslationTracker()

    private(set) var inFlight: Set<UUID> = []

    private init() {}

    func isTranslating(_ storyID: UUID) -> Bool { inFlight.contains(storyID) }

    /// Claim the translation of `storyID`. False means someone else already owns it.
    func begin(_ storyID: UUID) -> Bool { inFlight.insert(storyID).inserted }

    func end(_ storyID: UUID) { inFlight.remove(storyID) }
}
