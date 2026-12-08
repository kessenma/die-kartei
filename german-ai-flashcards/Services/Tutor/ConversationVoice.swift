//
//  ConversationVoice.swift
//  german-ai-flashcards
//
//  The conversation's voice upgrades (docs/SPRECHSPIELE.md ▸ B), as pure rules both apps share
//  through DieKarteiCore: the settings, the short spoken fillers while the tutor thinks, and the
//  hands-free turn loop (the mic reopens after the tutor's voice ends; a pause ends the turn).
//  `ConversationSession` drives them; the platforms only speak and listen.
//

import Foundation

// MARK: - Settings

/// Settings ▸ Conversation ▸ Voice and the conversation setup screen: three switches, all off by
/// default (a new behaviour of something that already works goes in as a setting). Keys are the
/// iOS UserDefaults names; Android reads the same ones.
nonisolated enum ConversationVoicePrefs {
    static let fillersKey = "chatThinkingFillers"
    static let handsFreeKey = "chatHandsFree"
    static let mixedVoiceKey = "chatMixedLanguageVoice"

    static let fillersDefault = false
    static let handsFreeDefault = false
    static let mixedVoiceDefault = false
}

/// What a running conversation reads from those settings.
nonisolated struct ConversationVoiceOptions: Equatable {
    /// „Hmm, mal sehen …“ while the tutor writes its reply (only when its voice is on).
    var fillers = ConversationVoicePrefs.fillersDefault
    /// The mic reopens after the tutor speaks; a pause ends the learner's turn.
    var handsFree = ConversationVoicePrefs.handsFreeDefault
    /// German inside an English reply in the German voice, the English in an English voice.
    var mixedVoice = ConversationVoicePrefs.mixedVoiceDefault

    init(fillers: Bool = ConversationVoicePrefs.fillersDefault,
         handsFree: Bool = ConversationVoicePrefs.handsFreeDefault,
         mixedVoice: Bool = ConversationVoicePrefs.mixedVoiceDefault) {
        self.fillers = fillers
        self.handsFree = handsFree
        self.mixedVoice = mixedVoice
    }

    static func load(from d: UserDefaults = SharedDefaults.store) -> ConversationVoiceOptions {
        func bool(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }
        return ConversationVoiceOptions(
            fillers: bool(ConversationVoicePrefs.fillersKey, ConversationVoicePrefs.fillersDefault),
            handsFree: bool(ConversationVoicePrefs.handsFreeKey, ConversationVoicePrefs.handsFreeDefault),
            mixedVoice: bool(ConversationVoicePrefs.mixedVoiceKey, ConversationVoicePrefs.mixedVoiceDefault))
    }
}

// MARK: - Thinking fillers

/// A short spoken filler while the tutor writes its reply, as a person would say „Hmm, mal
/// sehen …“ before answering (Google AI Edge Gallery's ThinkingFillers). Only when the tutor's
/// voice is on, only after the wait passes `delay`, at most once a turn, never over the reply
/// (the reply waits for it to end), and never the same one twice in a row.
nonisolated struct ThinkingFillers: Equatable {
    /// Seconds of waiting before a filler is worth saying.
    static let delay: Double = 1.0

    /// Fit any turn.
    static let general = ["Hmm, mal sehen …", "Moment …", "Also …", "Lass mich überlegen …",
                          "Na ja …", "Einen Moment …", "Hm, warte …"]
    /// Only after the learner asked something.
    static let afterQuestion = ["Gute Frage …", "Hm, gute Frage …"]

    /// The filler said last, which the next pick avoids.
    private(set) var last: String?

    init(last: String? = nil) { self.last = last }

    /// The fillers that fit this turn: the question ones only after a question.
    static func pool(afterQuestion: Bool) -> [String] {
        afterQuestion ? general + Self.afterQuestion : general
    }

    /// Picks the next filler (never `last`) and remembers it.
    mutating func next<R: RandomNumberGenerator>(afterQuestion: Bool, using rng: inout R) -> String {
        let candidates = Self.pool(afterQuestion: afterQuestion).filter { $0 != last }
        let pick = candidates.randomElement(using: &rng) ?? Self.general[0]
        last = pick
        return pick
    }

    mutating func next(afterQuestion: Bool) -> String {
        var rng = SystemRandomNumberGenerator()
        return next(afterQuestion: afterQuestion, using: &rng)
    }

    /// Whether the learner's turn reads as a question (for „Gute Frage …“).
    static func isQuestion(_ learnerText: String) -> Bool {
        learnerText.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?")
    }

    /// Say a filler now? The setting is on, the tutor's voice is on (auto-play, not typing), the
    /// wait has passed `delay`, the reply isn't in yet, and this turn hasn't had one.
    static func shouldSpeak(enabled: Bool, voiceOn: Bool, waited: Double, replyLanded: Bool,
                            alreadySpokeThisTurn: Bool, delay: Double = ThinkingFillers.delay) -> Bool {
        enabled && voiceOn && waited >= delay && !replyLanded && !alreadySpokeThisTurn
    }
}

// MARK: - Hands-free turns

/// The hands-free loop of a conversation: after the tutor's voice ends, the mic opens by itself
/// and a pause ends the learner's turn. The rule it keeps above all: the mic is never open while
/// the tutor (or a filler) is speaking, so it can't hear the tutor's own voice. Pure; the session
/// feeds it events and carries out the actions it returns.
nonisolated struct HandsFreeLoop: Equatable {
    enum Stage: Equatable {
        /// The setting is off.
        case off
        /// The learner stepped out (Pause, or the mic heard nothing for `giveUpSeconds`). The loop
        /// starts again when they tap the mic.
        case paused
        /// The learner's turn is in, the tutor is writing (or nothing has happened yet).
        case waiting
        /// The tutor's voice (or a filler) is playing: the mic stays shut.
        case tutorSpeaking
        /// The voice ended; the mic opens after `settleSeconds` (the speaker's tail dies out).
        case settling
        /// The mic is open for the learner's turn.
        case listening
    }

    enum Action: Equatable {
        case none
        /// Open the mic after this many seconds (if the loop is still `settling` then).
        case openMic(after: Double)
        /// Close the mic without sending what it heard.
        case cancelMic
    }

    /// After the tutor's voice ends, before the mic opens.
    static let settleSeconds: Double = 0.5
    /// A pause this long (nothing new heard) ends the learner's turn.
    static let pauseSeconds: Double = 1.6
    /// The mic open this long with nothing heard: the loop pauses instead of listening forever.
    static let giveUpSeconds: Double = 30

    private(set) var stage: Stage

    init(enabled: Bool) { stage = enabled ? .waiting : .off }

    var isOn: Bool { stage != .off }
    var isPaused: Bool { stage == .paused }
    var isListening: Bool { stage == .listening }
    /// The mic may open only from `settling`: never while the tutor speaks.
    var mayOpenMic: Bool { stage == .settling }

    /// The setting changed mid-chat. Turning it off closes a hands-free mic.
    mutating func setEnabled(_ on: Bool) -> Action {
        if on {
            if stage == .off { stage = .waiting }
            return .none
        }
        let wasListening = stage == .listening
        stage = .off
        return wasListening ? .cancelMic : .none
    }

    /// The learner pressed Pause (or switched to typing): the mic closes, the loop rests.
    mutating func pause() -> Action {
        guard isOn else { return .none }
        let wasListening = stage == .listening
        stage = .paused
        return wasListening ? .cancelMic : .none
    }

    /// Back from a pause. With the tutor's line the last one and nothing playing, the mic opens
    /// again; otherwise the loop waits for the next reply.
    mutating func resume(tutorSpokeLast: Bool, playing: Bool) -> Action {
        guard stage == .paused else { return .none }
        if playing {
            stage = .tutorSpeaking
            return .none
        }
        if tutorSpokeLast {
            stage = .settling
            return .openMic(after: 0)
        }
        stage = .waiting
        return .none
    }

    /// The tutor's voice or a filler started. A hands-free mic that's open closes first.
    mutating func playbackStarted() -> Action {
        guard isOn, stage != .paused else { return .none }
        let wasListening = stage == .listening
        stage = .tutorSpeaking
        return wasListening ? .cancelMic : .none
    }

    /// The voice stopped. When the tutor's line is the last one (the reply, not a filler before
    /// it), the mic opens after the settle time.
    mutating func playbackEnded(tutorSpokeLast: Bool, replyPending: Bool) -> Action {
        guard stage == .tutorSpeaking else { return .none }
        guard tutorSpokeLast, !replyPending else {
            stage = .waiting
            return .none
        }
        stage = .settling
        return .openMic(after: Self.settleSeconds)
    }

    /// A reply landed that won't be read aloud (the tutor's voice is off): the mic opens now.
    mutating func silentReplyLanded() -> Action {
        guard stage == .waiting || stage == .settling else { return .none }
        stage = .settling
        return .openMic(after: 0)
    }

    /// The mic opened (by the loop, or by the learner's tap: that also ends a pause).
    mutating func micOpened() {
        guard isOn else { return }
        stage = .listening
    }

    /// The learner's turn is in (by a pause, a tap, or typing); the tutor's turn comes next.
    mutating func turnEnded() {
        guard isOn, stage != .paused else { return }
        stage = .waiting
    }

    /// The mic closed without a turn (a reply timer that ran out, an empty turn, an error), or a
    /// planned opening couldn't happen (typing now, something else running).
    mutating func micClosedWithoutTurn() {
        guard stage == .listening || stage == .settling else { return }
        stage = .waiting
    }

    /// The mic stayed open `giveUpSeconds` with nothing heard: rest until the learner taps.
    mutating func gaveUp() -> Action {
        guard stage == .listening else { return .none }
        stage = .paused
        return .cancelMic
    }

    /// What the chat shows about the loop, the same on both apps. Nil when there's nothing to say.
    static func caption(_ stage: Stage, thinking: Bool) -> String? {
        switch stage {
        case .off: return nil
        case .listening: return "Hands-free: listening. A pause sends it."
        case .tutorSpeaking, .settling: return "Hands-free: the mic opens when the tutor is done."
        case .waiting: return thinking ? "Hands-free: the tutor is thinking." : "Hands-free"
        case .paused: return "Hands-free paused. Tap the mic to go on."
        }
    }

    // MARK: Pure checks the session polls while the mic is open

    /// The learner said something and then nothing new came for `pause` seconds: the turn is over.
    static func turnIsOver(transcript: String, quietFor seconds: Double, pause: Double = pauseSeconds) -> Bool {
        !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seconds >= pause
    }

    /// Nothing heard at all for `limit` seconds since the mic opened.
    static func shouldGiveUp(transcript: String, openFor seconds: Double, limit: Double = giveUpSeconds) -> Bool {
        transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seconds >= limit
    }

    /// Stammtisch's reply timer: it runs while the table waits on the learner. With hands-free the
    /// mic is already open then, so an open mic that has heard nothing yet still counts as waiting;
    /// the clock stops once the learner starts to speak (or types, or anything plays or runs).
    static func waitingOnLearner(tutorSpokeLast: Bool, busy: Bool, playing: Bool, typing: Bool,
                                 recording: Bool, handsFreeListening: Bool, heardSomething: Bool) -> Bool {
        guard tutorSpokeLast, !busy, !playing, !typing else { return false }
        if !recording { return true }
        return handsFreeListening && !heardSomething
    }
}

/// The loop's and the fillers' timings, adjustable for tests (seconds).
nonisolated struct ConversationVoiceTiming: Equatable {
    var settle = HandsFreeLoop.settleSeconds
    var pause = HandsFreeLoop.pauseSeconds
    var giveUp = HandsFreeLoop.giveUpSeconds
    var filler = ThinkingFillers.delay
    /// How often the open mic's transcript is looked at.
    var poll = 0.2
}

// MARK: - Speech activity

/// A microphone that knows when a voice is coming in before any words are out (Android's
/// Parakeet listener: its voice detector hears speech, the text follows at the pause). The
/// hands-free loop doesn't end a turn while this is true.
@MainActor
protocol SpeechActivityReporting: AnyObject {
    var hearsSpeech: Bool { get }
}

// MARK: - A scripted microphone

/// A microphone that „hears“ canned lines word by word: for tests and for the simulator, which has
/// no microphone (`-conversation.debugVoice`, docs/SPRECHSPIELE.md ▸ B). Each `start` takes the
/// next line; after its last word it stays quiet, as a learner does at the end of a turn.
@MainActor
final class ScriptedSpeechInput: SpeechInput, SpeechActivityReporting {
    var lines: [String]
    /// Seconds between words.
    var wordInterval: Double
    private(set) var isRecording = false
    private(set) var transcript = ""
    var level: Double { isRecording ? 0.35 : 0 }
    var isAvailable: Bool { true }
    var unavailableMessage: String? { nil }
    /// How many times the mic was opened.
    private(set) var startCount = 0
    /// True while words are still coming.
    private(set) var hearsSpeech = false
    /// Called on every start (tests check what else was going on at that moment).
    var onStart: (() -> Void)?
    private var onFinal: ((String) -> Void)?
    private var feed: Task<Void, Never>?

    init(lines: [String], wordInterval: Double = 0.25) {
        self.lines = lines
        self.wordInterval = wordInterval
    }

    func requestAuthorization() async -> Bool { true }

    func start(onFinal: @escaping (String) -> Void) {
        guard !isRecording else { return }
        isRecording = true
        transcript = ""
        startCount += 1
        self.onFinal = onFinal
        onStart?()
        let words = lines.isEmpty ? [] : lines.removeFirst().split(separator: " ").map(String.init)
        let interval = wordInterval
        hearsSpeech = !words.isEmpty
        feed = Task { [weak self] in
            for word in words {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                guard let self, !Task.isCancelled, self.isRecording else { return }
                self.transcript = self.transcript.isEmpty ? word : self.transcript + " " + word
            }
            self?.hearsSpeech = false
        }
    }

    func stop() {
        guard isRecording else { return }
        feed?.cancel()
        hearsSpeech = false
        isRecording = false
        let callback = onFinal
        onFinal = nil
        callback?(transcript.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func restart() { transcript = "" }

    func cancel() {
        feed?.cancel()
        hearsSpeech = false
        onFinal = nil
        isRecording = false
        transcript = ""
    }

    func appendPunctuation(_ mark: String) { transcript += mark }
}
