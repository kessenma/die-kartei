import Foundation
import SwiftData

// The conversation's voice states on a simulator, which has no microphone and no MLX tutor
// (docs/SPRECHSPIELE.md ▸ B, launch arguments). DEBUG only.
//
// `-conversation.debugVoice listening|filler|paused|live` opens a seeded chat on Apple
// Intelligence with a scripted microphone (`ScriptedSpeechInput`) that „hears“ canned German:
// - listening: hands-free on, the mic open with a canned line coming in (held, never sent)
// - filler: the tutor thinking, with a filler being spoken
// - paused: hands-free paused, waiting for a tap
// - live: nothing held; the canned lines go round the real hands-free loop (Apple Intelligence
//   writes the replies, the system voice reads them)
// Add `-chatHandsFree 1`, `-chatThinkingFillers 1`, `-chatMixedLanguageVoice 1` to switch the
// settings on for that launch.
enum ConversationVoiceDebug {
    static var state: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "conversation.debugVoice")
        #else
        nil
        #endif
    }

    static let cannedLines = [
        "Ich gehe heute Abend mit meiner Schwester ins Kino",
        "Wir sehen einen Film über einen Koch in Paris",
        "Danach essen wir vielleicht noch eine Pizza",
    ]

    /// The scripted microphone for a debug chat, or nil (the real one).
    static func speechInput() -> (any SpeechInput)? {
        guard state != nil else { return nil }
        return ScriptedSpeechInput(lines: cannedLines, wordInterval: 0.35)
    }

    /// A chat with a few turns already in, on Apple Intelligence (it generates on the simulator).
    static func seedChat(in context: ModelContext) -> ActiveChat? {
        guard let state else { return nil }
        var config = ConversationConfig(model: .appleIntelligence)
        config.mode = .freestyle
        config.inputMode = .speak
        config.correctionsEnabled = false
        let convo = ChatConversation(config: config)
        convo.title = "Hände frei"
        let lines: [(ChatRole, String)] = state == "live"
            ? [(.assistant, "Hallo! Was machst du heute Abend?")]
            : [(.assistant, "Hallo! Was machst du heute Abend?"),
               (.user, "Ich weiß noch nicht. Vielleicht gehe ich ins Kino."),
               (.assistant, "Ins Kino, schön! Welchen Film möchtest du sehen?")]
        for (i, line) in lines.enumerated() {
            let message = ChatMessage(role: line.0, text: line.1, sortOrder: i)
            message.conversation = convo
            convo.messages.append(message)
            context.insert(message)
        }
        context.insert(convo)
        try? context.save()
        return ActiveChat(conversation: convo, config: config)
    }

    /// Holds the chat in the asked state once it's on screen.
    @MainActor
    static func hold(_ engine: ConversationEngine) {
        #if DEBUG
        guard let state, state != "live" else { return }
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            engine.debugHold(state)
        }
        #endif
    }
}
