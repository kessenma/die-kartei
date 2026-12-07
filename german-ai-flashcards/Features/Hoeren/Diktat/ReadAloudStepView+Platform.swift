//
//  ReadAloudStepView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `ReadAloudStepView` (Verstanden?) and `ReadAloudProbeView`: the
//  recognizer is the app's `SpeechRecognitionService` (it writes the microphone's audio to a .caf
//  while it listens, and waits for the final result on stop), and `ReadAloudPlayback` plays that
//  file and the Diktat's voice. Android's file of the same name records a WAV, then recognises it.
//

import AVFoundation
import SwiftUI

/// The recognizer Verstanden? and the Vorlese-Probe use.
typealias ReadAloudRecognizer = SpeechRecognitionService

extension SpeechRecognitionService {
    /// The learner's recording, in the temp folder.
    static let readAloudURL = FileManager.default.temporaryDirectory.appendingPathComponent("verstanden-du.caf")
}

/// Plays the learner's recording („Du“), the sentence in the Diktat's voice („Stimme“), or both
/// back to back („Beide“: you first, then the voice).
@MainActor
@Observable
final class ReadAloudPlayback: NSObject, AVAudioPlayerDelegate {
    enum Part { case du, stimme, beide }

    private(set) var playing: Part?

    @ObservationIgnored private var audio: AVAudioPlayer?
    @ObservationIgnored private let voicePlayer = HoerenPlayer()
    @ObservationIgnored private var afterDu: (() -> Void)?
    @ObservationIgnored private var generation = 0

    func play(_ part: Part, recording: URL, sentence: String, voice: String?, music: HoerenMusic?) {
        stop()
        generation += 1
        let mine = generation
        playing = part
        let speakVoice = { [weak self] in
            guard let self, self.generation == mine else { return }
            self.voicePlayer.voice = voice
            self.voicePlayer.music = music
            self.voicePlayer.play(sentence) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.playing = nil
            }
        }
        switch part {
        case .stimme:
            speakVoice()
        case .du:
            playRecording(recording) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.playing = nil
            }
        case .beide:
            playRecording(recording) {
                // A short breath between the two.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { speakVoice() }
            }
        }
    }

    private func playRecording(_ url: URL, then: @escaping () -> Void) {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        guard let player = try? AVAudioPlayer(contentsOf: url) else {
            playing = nil
            return
        }
        player.delegate = self
        audio = player
        afterDu = then
        player.play()
    }

    func stop() {
        generation += 1
        audio?.stop()
        audio = nil
        afterDu = nil
        voicePlayer.stop()
        playing = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            let next = self.afterDu
            self.afterDu = nil
            self.audio = nil
            next?()
        }
    }
}
