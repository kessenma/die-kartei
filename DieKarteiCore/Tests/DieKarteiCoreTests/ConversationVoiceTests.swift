import Foundation
import Testing
@testable import DieKarteiCore

/// The conversation's voice upgrades (docs/SPRECHSPIELE.md ▸ B): the filler picker, the hands-free
/// loop (pure, and driven through a real session with a scripted mic and voice), and the
/// German/English segmenter on replies shaped like the tutors' own.
@MainActor
struct ConversationVoiceTests {

    // MARK: - Fillers

    /// A deterministic RNG for the picker.
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    @Test func fillerNeverRepeatsTheLastOne() {
        var picker = ThinkingFillers()
        var rng = Seeded(state: 42)
        var previous: String?
        var seen = Set<String>()
        for i in 0..<2000 {
            let pick = picker.next(afterQuestion: i % 3 == 0, using: &rng)
            #expect(pick != previous)
            previous = pick
            seen.insert(pick)
        }
        // A varied set: every general filler comes up.
        #expect(ThinkingFillers.general.allSatisfy { seen.contains($0) })
    }

    @Test func guteFrageOnlyAfterAQuestion() {
        var picker = ThinkingFillers()
        var rng = Seeded(state: 7)
        for _ in 0..<500 {
            let pick = picker.next(afterQuestion: false, using: &rng)
            #expect(!pick.contains("Frage"))
        }
        #expect(ThinkingFillers.isQuestion("Und was machst du am Wochenende?"))
        #expect(!ThinkingFillers.isQuestion("Ich gehe ins Kino."))
        #expect(ThinkingFillers.pool(afterQuestion: true).contains("Gute Frage …"))
    }

    @Test func fillerOnlyWithTheVoiceOnAndAfterASecond() {
        #expect(ThinkingFillers.shouldSpeak(enabled: true, voiceOn: true, waited: 1.2, replyLanded: false, alreadySpokeThisTurn: false))
        #expect(!ThinkingFillers.shouldSpeak(enabled: false, voiceOn: true, waited: 3, replyLanded: false, alreadySpokeThisTurn: false))
        #expect(!ThinkingFillers.shouldSpeak(enabled: true, voiceOn: false, waited: 3, replyLanded: false, alreadySpokeThisTurn: false))
        #expect(!ThinkingFillers.shouldSpeak(enabled: true, voiceOn: true, waited: 0.6, replyLanded: false, alreadySpokeThisTurn: false))
        #expect(!ThinkingFillers.shouldSpeak(enabled: true, voiceOn: true, waited: 3, replyLanded: true, alreadySpokeThisTurn: false))
        #expect(!ThinkingFillers.shouldSpeak(enabled: true, voiceOn: true, waited: 3, replyLanded: false, alreadySpokeThisTurn: true))
    }

    @Test func voiceOptionsAreOffByDefault() {
        let d = UserDefaults(suiteName: "ConversationVoiceTests-\(UUID())")!
        #expect(ConversationVoiceOptions.load(from: d) == ConversationVoiceOptions(fillers: false, handsFree: false, mixedVoice: false))
        d.set(true, forKey: ConversationVoicePrefs.handsFreeKey)
        #expect(ConversationVoiceOptions.load(from: d).handsFree)
    }

    // MARK: - Hands-free loop (pure)

    @Test func loopOpensTheMicOnlyAfterTheTutorsVoice() {
        var loop = HandsFreeLoop(enabled: true)
        #expect(loop.stage == .waiting)
        #expect(loop.playbackStarted() == .none)
        #expect(loop.stage == .tutorSpeaking)
        #expect(!loop.mayOpenMic)
        // A filler before the reply ends: not the learner's turn yet.
        #expect(loop.playbackEnded(tutorSpokeLast: false, replyPending: true) == .none)
        #expect(loop.stage == .waiting)
        _ = loop.playbackStarted()
        #expect(loop.playbackEnded(tutorSpokeLast: true, replyPending: false) == .openMic(after: HandsFreeLoop.settleSeconds))
        #expect(loop.mayOpenMic)
        loop.micOpened()
        #expect(loop.isListening)
        loop.turnEnded()
        #expect(loop.stage == .waiting)
    }

    @Test func tutorVoiceClosesAnOpenMic() {
        var loop = HandsFreeLoop(enabled: true)
        loop.micOpened()
        // The learner replays a reply while the mic is open: the mic closes first.
        #expect(loop.playbackStarted() == .cancelMic)
        #expect(loop.stage == .tutorSpeaking)
        #expect(!loop.mayOpenMic)
    }

    @Test func loopOffDoesNothing() {
        var loop = HandsFreeLoop(enabled: false)
        #expect(loop.playbackStarted() == .none)
        #expect(loop.playbackEnded(tutorSpokeLast: true, replyPending: false) == .none)
        #expect(loop.silentReplyLanded() == .none)
        loop.micOpened()
        #expect(loop.stage == .off)
        #expect(HandsFreeLoop.caption(.off, thinking: false) == nil)
    }

    @Test func pauseAndResume() {
        var loop = HandsFreeLoop(enabled: true)
        loop.micOpened()
        #expect(loop.pause() == .cancelMic)
        #expect(loop.isPaused)
        // The tutor's voice doesn't wake a paused loop.
        #expect(loop.playbackStarted() == .none)
        #expect(loop.isPaused)
        #expect(loop.resume(tutorSpokeLast: true, playing: false) == .openMic(after: 0))
        #expect(loop.mayOpenMic)
        // A tap on the mic ends a pause too.
        _ = loop.pause()
        loop.micOpened()
        #expect(loop.isListening)
    }

    @Test func silenceRestsTheLoop() {
        var loop = HandsFreeLoop(enabled: true)
        loop.micOpened()
        #expect(HandsFreeLoop.shouldGiveUp(transcript: "", openFor: 31))
        #expect(!HandsFreeLoop.shouldGiveUp(transcript: "Ich", openFor: 31))
        #expect(loop.gaveUp() == .cancelMic)
        #expect(loop.isPaused)
    }

    @Test func aPauseAfterSpeechEndsTheTurn() {
        #expect(!HandsFreeLoop.turnIsOver(transcript: "", quietFor: 5))
        #expect(!HandsFreeLoop.turnIsOver(transcript: "Ich gehe", quietFor: 0.8))
        #expect(HandsFreeLoop.turnIsOver(transcript: "Ich gehe ins Kino", quietFor: 1.7))
    }

    @Test func turningItOffClosesTheMic() {
        var loop = HandsFreeLoop(enabled: true)
        loop.micOpened()
        #expect(loop.setEnabled(false) == .cancelMic)
        #expect(!loop.isOn)
        #expect(loop.setEnabled(true) == .none)
        #expect(loop.stage == .waiting)
    }

    /// Stammtisch's reply timer: with hands-free the mic is open while the table waits, so an open
    /// mic that has heard nothing still counts as waiting; a word stops the clock.
    @Test func replyTimerRunsWhileTheHandsFreeMicHearsNothing() {
        func waiting(recording: Bool, handsFree: Bool, heard: Bool, playing: Bool = false,
                     busy: Bool = false, typing: Bool = false, tutorLast: Bool = true) -> Bool {
            HandsFreeLoop.waitingOnLearner(tutorSpokeLast: tutorLast, busy: busy, playing: playing, typing: typing,
                                           recording: recording, handsFreeListening: handsFree, heardSomething: heard)
        }
        #expect(waiting(recording: false, handsFree: false, heard: false))           // today
        #expect(!waiting(recording: true, handsFree: false, heard: false))           // a tapped mic stops it (today)
        #expect(waiting(recording: true, handsFree: true, heard: false))             // hands-free, silence
        #expect(!waiting(recording: true, handsFree: true, heard: true))             // the learner started
        #expect(!waiting(recording: false, handsFree: false, heard: false, playing: true))
        #expect(!waiting(recording: false, handsFree: false, heard: false, busy: true))
        #expect(!waiting(recording: false, handsFree: false, heard: false, typing: true))
        #expect(!waiting(recording: false, handsFree: false, heard: false, tutorLast: false))
    }

    // MARK: - Hands-free through a session

    /// A tutor that takes a while to answer.
    final class SlowTutor: TutorGenerating {
        var readyModel: MLXModel? = .gemma4_E2B_german
        var loadFailure: String?
        var delay: Double
        var replies = ["Hallo! Was machst du heute?", "Ach, schön. Und morgen?", "Klingt gut!", "Na dann!"]
        private(set) var silentTurns = 0
        init(delay: Double = 0.05) { self.delay = delay }
        func wasEvicted(_ model: MLXModel) -> Bool { false }
        func loadTutor(_ model: MLXModel) async { readyModel = model }
        func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String { "OK" }
        func streamReply(history: [(role: ChatRole, content: String)], system: String, model: MLXModel,
                         maxTokens: Int, temperature: Float, onPartial: @escaping (String) -> Void) async throws -> String {
            if history.last?.content == ConversationPrompts.silentLearnerLine { silentTurns += 1 }
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            let text = replies.isEmpty ? "Gut." : replies.removeFirst()
            onPartial(text)
            return text
        }
    }

    /// A voice that takes a moment per line and logs what it said, and whether the mic was open.
    final class LoggingVoice: SpeechOutput, MixedLanguageSpeaking {
        var seconds: Double
        weak var mic: ScriptedSpeechInput?
        private(set) var spoken: [String] = []
        private(set) var mixed: [[SpokenSegment]] = []
        private(set) var heardTheTutor = 0
        private(set) var overlaps = 0
        private(set) var speaking = false
        var canSpeakEnglish = true
        private var current: (() -> Void)?
        private var generation = 0
        init(seconds: Double = 0.06) { self.seconds = seconds }

        func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
            begin(onFinish)
            spoken.append(text)
        }
        func speak(segments: [SpokenSegment], slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
            begin(onFinish)
            mixed.append(segments)
            spoken.append(segments.map(\.text).joined(separator: " | "))
        }
        private func begin(_ onFinish: @escaping () -> Void) {
            if mic?.isRecording == true { heardTheTutor += 1 }
            if speaking { overlaps += 1 }   // a new line cut into one still playing
            speaking = true
            current = onFinish
            generation += 1
            let mine = generation
            let wait = seconds
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                guard let self, mine == self.generation else { return }
                self.finish()
            }
        }
        private func finish() {
            speaking = false
            let done = current
            current = nil
            done?()
        }
        func stop() {
            generation += 1
            if speaking { finish() }
        }
        func startBackgroundNoise() {}
        func stopBackgroundNoise() {}
    }

    struct Rig {
        let session: ConversationSession<MemoryConversationHost>
        let tutor: SlowTutor
        let mic: ScriptedSpeechInput
        let voice: LoggingVoice
    }

    func makeRig(lines: [String], options: ConversationVoiceOptions, autoPlay: Bool = true,
                 stammtisch: StammtischOptions? = nil, tutorDelay: Double = 0.05, voiceSeconds: Double = 0.06) -> Rig {
        var config = ConversationConfig(model: .gemma4_E2B_german)
        config.inputMode = .speak
        config.correctionsEnabled = false
        config.stammtisch = stammtisch
        let tutor = SlowTutor(delay: tutorDelay)
        let mic = ScriptedSpeechInput(lines: lines, wordInterval: 0.02)
        let voice = LoggingVoice(seconds: voiceSeconds)
        voice.mic = mic
        let session = ConversationSession(host: MemoryConversationHost(autoPlayReplies: autoPlay), config: config,
                                          tutor: tutor, speechInput: mic, speechOutput: voice, voiceOptions: options)
        session.voiceTiming = ConversationVoiceTiming(settle: 0.05, pause: 0.15, giveUp: 0.6, filler: 0.04, poll: 0.02)
        // The mic must never open while the voice speaks.
        mic.onStart = { [weak voice] in
            if voice?.speaking == true { Issue.record("the mic opened while the tutor was speaking") }
        }
        return Rig(session: session, tutor: tutor, mic: mic, voice: voice)
    }

    func waitUntil(_ seconds: Double = 5, _ condition: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        Issue.record("timed out")
    }

    @Test func handsFreeTurnsGoRoundWithoutATap() async {
        let rig = makeRig(lines: ["Ich gehe heute ins Kino", "Morgen arbeite ich"],
                          options: ConversationVoiceOptions(handsFree: true))
        rig.session.onAppear()
        // Opener → read aloud → mic opens → line heard → pause → reply → read → mic again → …
        await waitUntil { rig.session.conversation.messages.count >= 5 && rig.mic.startCount >= 3 }
        let texts = rig.session.conversation.sortedMessages.map(\.text)
        #expect(texts[1] == "Ich gehe heute ins Kino")
        #expect(texts[3] == "Morgen arbeite ich")
        #expect(rig.voice.heardTheTutor == 0)
        #expect(rig.voice.overlaps == 0)
        rig.session.tearDown()
    }

    @Test func handsFreeWithTheVoiceOffOpensTheMicWhenTheReplyLands() async {
        let rig = makeRig(lines: ["Ich gehe heute ins Kino"], options: ConversationVoiceOptions(handsFree: true),
                          autoPlay: false)
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count >= 3 }
        #expect(rig.voice.spoken.isEmpty)
        #expect(rig.mic.startCount >= 1)
        rig.session.tearDown()
    }

    @Test func handsFreeOffNeverOpensTheMic() async {
        let rig = makeRig(lines: ["Hallo"], options: ConversationVoiceOptions())
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count == 1 && !rig.voice.speaking }
        try? await Task.sleep(nanoseconds: 200_000_000)
        #expect(rig.mic.startCount == 0)
        #expect(rig.session.handsFree.stage == .off)
    }

    /// A chat reopened (or switched from typing to speaking) on the tutor's line: the mic opens.
    @Test func reopenedChatOpensTheMic() async {
        let rig = makeRig(lines: ["Ja, gern"], options: ConversationVoiceOptions(handsFree: true))
        _ = rig.session.conversation  // the opener first, as a chat that already ran
        rig.session.setInputMode(.type)
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count == 1 && !rig.voice.speaking }
        try? await Task.sleep(nanoseconds: 150_000_000)
        #expect(rig.mic.startCount == 0)   // typing: no mic
        rig.session.setInputMode(.speak)
        await waitUntil { rig.mic.startCount == 1 }
        rig.session.tearDown()
    }

    @Test func silenceRestsTheLoopInASession() async {
        let rig = makeRig(lines: [""], options: ConversationVoiceOptions(handsFree: true))
        rig.session.onAppear()
        await waitUntil { rig.session.handsFree.isPaused }
        #expect(!rig.mic.isRecording)
        #expect(rig.session.handsFreeCaption == "Hands-free paused. Tap the mic to go on.")
        rig.session.tearDown()
    }

    @Test func pauseClosesTheMic() async {
        let rig = makeRig(lines: [""], options: ConversationVoiceOptions(handsFree: true))
        rig.session.onAppear()
        await waitUntil { rig.mic.isRecording }
        rig.session.pauseHandsFree()
        #expect(!rig.mic.isRecording)
        #expect(rig.session.phase == .idle)
        rig.session.tearDown()
    }

    /// Stammtisch: the timer runs while the hands-free mic hears nothing; at zero the mic closes
    /// and the tutor moves on, then the loop carries on.
    @Test func stammtischTimerMovesOnFromAnOpenMic() async {
        let rig = makeRig(lines: ["", "Ja, gern"], options: ConversationVoiceOptions(handsFree: true),
                          stammtisch: StammtischOptions(topicEvery: 3, replySeconds: 10, backgroundNoise: false))
        rig.session.onAppear()
        await waitUntil { rig.mic.isRecording }
        #expect(rig.session.waitingOnLearner(isTyping: false))
        rig.session.tutorMovesOn()
        #expect(!rig.mic.isRecording)
        await waitUntil { rig.tutor.silentTurns == 1 && rig.mic.startCount >= 2 }
        // Two tutor lines in a row (the silent turn), and the mic is back for the learner.
        #expect(rig.session.conversation.sortedMessages.filter { !$0.isUser }.count == 2)
        // Once the learner speaks, the clock stops.
        await waitUntil { !rig.mic.transcript.isEmpty }
        #expect(!rig.session.waitingOnLearner(isTyping: false))
        #expect(rig.voice.heardTheTutor == 0)
        rig.session.tearDown()
    }

    // MARK: - Fillers through a session

    @Test func fillerPlaysWhileTheTutorThinksAndTheReplyWaitsForIt() async {
        let rig = makeRig(lines: ["Was machst du gern am Wochenende?"],
                          options: ConversationVoiceOptions(fillers: true, handsFree: true),
                          tutorDelay: 0.12, voiceSeconds: 0.1)
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count >= 3 && rig.voice.spoken.count >= 3 }
        // The opener (no filler: the learner hadn't spoken), then a filler, then the reply.
        let spoken = rig.voice.spoken
        #expect(spoken[0] == "Hallo! Was machst du heute?")
        #expect(ThinkingFillers.pool(afterQuestion: true).contains(spoken[1]))
        #expect(spoken[2] == "Ach, schön. Und morgen?")
        #expect(rig.voice.overlaps == 0)
        #expect(rig.voice.heardTheTutor == 0)
        rig.session.tearDown()
    }

    @Test func noFillerWhenTheVoiceIsOff() async {
        let rig = makeRig(lines: ["Ich gehe ins Kino"], options: ConversationVoiceOptions(fillers: true, handsFree: true),
                          autoPlay: false, tutorDelay: 0.12)
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count >= 3 }
        #expect(rig.voice.spoken.isEmpty)
        rig.session.tearDown()
    }

    @Test func noFillerWhenTheReplyIsQuick() async {
        let rig = makeRig(lines: ["Ich gehe ins Kino"], options: ConversationVoiceOptions(fillers: true, handsFree: true),
                          tutorDelay: 0.0)
        rig.session.voiceTiming.filler = 0.5
        rig.session.onAppear()
        await waitUntil { rig.session.conversation.messages.count >= 3 && rig.voice.spoken.count >= 2 }
        #expect(rig.voice.spoken == ["Hallo! Was machst du heute?", "Ach, schön. Und morgen?"])
        rig.session.tearDown()
    }

    // MARK: - Mixed-language replies through a session

    @Test func englishReplyIsReadInTwoVoices() async {
        let rig = makeRig(lines: [], options: ConversationVoiceOptions(mixedVoice: true))
        rig.tutor.replies = ["„Bahnhof“ means “train station”. You could say: Wo ist der Bahnhof?"]
        rig.session.onAppear()
        await waitUntil { !rig.voice.mixed.isEmpty }
        let segments = rig.voice.mixed[0]
        #expect(segments.map(\.language) == [.german, .english, .german])
        rig.session.tearDown()
    }

    @Test func germanReplyStaysOneVoice() async {
        let rig = makeRig(lines: [], options: ConversationVoiceOptions(mixedVoice: true))
        rig.session.onAppear()
        await waitUntil { !rig.voice.spoken.isEmpty }
        #expect(rig.voice.mixed.isEmpty)
        #expect(rig.voice.spoken == ["Hallo! Was machst du heute?"])
        rig.session.tearDown()
    }

    @Test func noEnglishVoiceKeepsTodaysReading() async {
        let rig = makeRig(lines: [], options: ConversationVoiceOptions(mixedVoice: true))
        rig.voice.canSpeakEnglish = false
        rig.tutor.replies = ["„Bahnhof“ means “train station”."]
        rig.session.onAppear()
        await waitUntil { !rig.voice.spoken.isEmpty }
        #expect(rig.voice.mixed.isEmpty)
        rig.session.tearDown()
    }

    // MARK: - The segmenter

    func langs(_ text: String) -> [(String, SpokenLanguage)] {
        MixedLanguageSegmenter.segments(of: text).map { ($0.text, $0.language) }
    }

    func check(_ text: String, _ expected: [(String, SpokenLanguage)], sourceLocation: SourceLocation = #_sourceLocation) {
        let got = langs(text)
        #expect(got.map(\.0) == expected.map(\.0), sourceLocation: sourceLocation)
        #expect(got.map(\.1) == expected.map(\.1), sourceLocation: sourceLocation)
        // Every segment's range points at its own text in the reply.
        for s in MixedLanguageSegmenter.segments(of: text) {
            #expect((text as NSString).substring(with: s.range) == s.text, sourceLocation: sourceLocation)
        }
    }

    @Test func germanRepliesStayWhole() {
        let reply = "Ach, schön! Ich war letztes Jahr auch in Hamburg. Was hast du dort gemacht?"
        check(reply, [(reply, .german)])
        // A German reply with an English loan word in quotes is still German.
        let loan = "Mein „Laptop“ ist leider kaputt. Hast du einen?"
        check(loan, [(loan, .german)])
    }

    @Test func quotedGermanInsideEnglish() {
        check("„Bahnhof“ means “train station”. You could say: Wo ist der Bahnhof?", [
            ("Bahnhof", .german), ("means “train station”. You could say:", .english), ("Wo ist der Bahnhof?", .german),
        ])
    }

    @Test func boldGermanInsideEnglish() {
        check("Good question! In German you say **Ich habe Hunger** when you are hungry, not *Ich bin hungrig*.", [
            ("Good question! In German you say", .english), ("Ich habe Hunger", .german),
            ("when you are hungry, not", .english), ("Ich bin hungrig", .german), (".", .english),
        ].filter { $0.0 != "." })
    }

    @Test func umlautWordsInsideEnglish() {
        check("The word for bread roll is Brötchen, and in the south they say Semmel.", [
            ("The word for bread roll is", .english), ("Brötchen", .german),
            (", and in the south they say Semmel.", .english),
        ])
    }

    @Test func aGermanClauseAfterAColon() {
        check("You can use \"weil\" here: Ich bleibe zu Hause, weil es regnet.", [
            ("You can use", .english), ("weil", .german), ("here:", .english),
            ("Ich bleibe zu Hause, weil es regnet.", .german),
        ])
    }

    @Test func glossInQuotesStaysEnglish() {
        check("„warten auf“ means \"to wait for\", so: Ich warte auf den Bus.", [
            ("warten auf", .german), ("means \"to wait for\", so:", .english), ("Ich warte auf den Bus.", .german),
        ])
    }

    @Test func allEnglishIsOneEnglishSegment() {
        let reply = "Sure, that is a good question about the past tense."
        check(reply, [(reply, .english)])
    }
}
