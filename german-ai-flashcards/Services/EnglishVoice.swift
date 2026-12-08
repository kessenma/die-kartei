import AVFoundation

/// The English voice for the English parts of a tutor's explanation (docs/SPRECHSPIELE.md ▸ B):
/// one already on the device, never a download (Kyle: no new voices). The best quality of the
/// learner's own English (en-GB on a British phone), else US, else any English; novelty and
/// Personal Voices are left out. Nil when the device has no English voice: replies are then read
/// all in German, as before.
enum EnglishVoice {
    static var identifier: String? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            guard voice.language.hasPrefix("en") else { return false }
            if #available(iOS 17.0, macOS 14.0, *) {
                if voice.voiceTraits.contains(.isNoveltyVoice) || voice.voiceTraits.contains(.isPersonalVoice) {
                    return false
                }
            }
            return true
        }
        guard !voices.isEmpty else { return nil }
        let preferred = Locale.preferredLanguages.first { $0.hasPrefix("en") }?
            .replacingOccurrences(of: "_", with: "-")
        func rank(_ v: AVSpeechSynthesisVoice) -> (Int, Int) {
            let place: Int
            if let preferred, v.language == preferred { place = 0 }
            else if v.language == "en-US" { place = 1 }
            else if v.language == "en-GB" { place = 2 }
            else { place = 3 }
            return (place, -v.quality.rawValue)
        }
        return voices.min { rank($0) < rank($1) }?.identifier
    }
}
