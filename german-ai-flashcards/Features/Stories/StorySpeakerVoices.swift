import Foundation

/// Who reads which line of a Dialogue or E-Mail story: each speaker keeps one voice — from the
/// story's roster by role, else the role voices handed out by first appearance. Narration (a line
/// with no `Name:` label) gets nil, which reads in the app's selected voice.
///
/// Shared with the Android app (DieKarteiCore). iOS's `StorySpeechSegmenter` builds one from
/// `MLXModelManager`'s role voices; Android's read-aloud from `LearnerSettings`' (iOS's keys).
struct StorySpeakerVoices {
    private var voiceByName: [String: String?] = [:]
    private let fallbacks: [String?]
    private var nextFallback = 0

    /// `roleVoice` is the voice for a role (its own, or the app's voice when none is set);
    /// `fallbacks` the voices handed to speakers the roster doesn't name, in turn.
    init(speakers: [StorySpeaker], roleVoice: (StorySpeaker.Role) -> String?, fallbacks: [String?]) {
        for speaker in speakers {
            voiceByName[speaker.name.lowercased()] = roleVoice(speaker.role)
        }
        self.fallbacks = fallbacks
    }

    /// The voice for speaker `name` (assigning the next fallback the first time an unknown one
    /// speaks).
    mutating func voice(for name: String) -> String? {
        let key = name.lowercased()
        if let known = voiceByName[key] { return known }
        guard !fallbacks.isEmpty else { return nil }
        let assigned = fallbacks[nextFallback % fallbacks.count]
        nextFallback += 1
        voiceByName[key] = assigned
        return assigned
    }

    /// The voice for one line of the story: its speaker's, or nil for narration.
    mutating func voice(forLine line: String) -> String? {
        Self.speakerName(in: line).map { voice(for: $0) } ?? nil
    }

    /// The speaker label of a `Name: …` line, or nil for narration. Lenient (a short, letters-only
    /// prefix before the first colon) since it only runs on dialogue/e-mail stories.
    static func speakerName(in line: String) -> String? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let prefix = line[line.startIndex..<colon].trimmingCharacters(in: .whitespaces)
        guard (1...30).contains(prefix.count), prefix.first?.isLetter == true else { return nil }
        let allowed = prefix.allSatisfy { $0.isLetter || $0.isWhitespace || $0 == "-" || $0 == "." || $0 == "'" }
        return allowed ? prefix : nil
    }
}
