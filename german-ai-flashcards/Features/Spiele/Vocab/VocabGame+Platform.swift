//
//  VocabGame+Platform.swift
//  german-ai-flashcards
//
//  iOS's (and the Mac's) side of Popper and Runner: the microphone (`GameSpeechListener`) and the
//  card pictures as stickers (`VocabStickerImages`, cut out with Vision). Android's are in
//  DieKarteiAndroid/Sources/DieKartei/VocabGame+Android.swift under the same names.
//

import Foundation
import SwiftUI
#if os(iOS)
import Speech
import AVFoundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

/// A card's picture ready for the game: the cut-out subject with a white edge, or the plain
/// picture (no subject found, or no cutout on this platform).
struct VocabSticker {
    let image: UIImage
    let isCutout: Bool
}

@MainActor
enum VocabGameEars {
    /// The ear for a Speak round: Apple's speech recognition (iOS), a canned one for DEBUG
    /// screenshots (`-spiele.debugEar auto|denied|unavailable|<words>`), nil on the Mac (the round
    /// falls back to Tap with a message).
    static func make() -> (any VocabGameEar)? {
        #if DEBUG
        if let script = CannedVocabGameEar.Script(argument: UserDefaults.standard.string(forKey: "spiele.debugEar")) {
            return CannedVocabGameEar(script)
        }
        if debugFastForward { return CannedVocabGameEar(.auto(every: 1.6)) }
        #endif
        #if os(iOS)
        return GameSpeechListener()
        #else
        return nil
        #endif
    }

    /// `-spiele.debugAutoplay 1`: Tap rounds tap the right answer by themselves (screenshots).
    static var debugAutoplay: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "spiele.debugAutoplay")
        #else
        false
        #endif
    }

    /// `-spiele.debugOpen popperEnd|runnerEnd`: the round is played to its end at once.
    static var debugFastForward: Bool {
        #if DEBUG
        ["popperend", "runnerend"].contains(UserDefaults.standard.string(forKey: "spiele.debugOpen")?.lowercased() ?? "")
        #else
        false
        #endif
    }

    /// `-spiele.debugNoCountdown 1`: start without „3 · 2 · 1“.
    static var debugSkipsCountdown: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "spiele.debugNoCountdown")
        #else
        false
        #endif
    }
}

// MARK: - Stickers

@MainActor
enum VocabStickerImages {
    private static var cache: [String: VocabSticker] = [:]

    /// The sticker for a card with a picture, or nil when its file is gone.
    static func sticker(for word: GameWord) async -> VocabSticker? {
        guard let fileName = word.imageFileName, let deckID = word.imageDeckID else { return nil }
        let key = "\(deckID.uuidString)/\(fileName)"
        if let cached = cache[key] { return cached }
        guard let picture = CardImageStore.loadImage(fileName: fileName, deckID: deckID, maxPixelSize: 384) else {
            return nil
        }
        #if os(iOS)
        let cutoutURL = cutoutDirectory.appendingPathComponent(key.replacingOccurrences(of: "/", with: "_"))
        if let saved = UIImage(contentsOfFile: cutoutURL.path) {
            let sticker = VocabSticker(image: saved, isCutout: true)
            cache[key] = sticker
            return sticker
        }
        let made = await Task.detached(priority: .userInitiated) { StickerCutout.make(from: picture) }.value
        if let made, let data = made.pngData() {
            try? data.write(to: cutoutURL, options: .atomic)
        }
        #if DEBUG
        print("[spiele] cutout \(word.german): \(made == nil ? "no subject, framed picture" : "ok")")
        #endif
        let sticker = made.map { VocabSticker(image: $0, isCutout: true) } ?? VocabSticker(image: picture, isCutout: false)
        #else
        let sticker = VocabSticker(image: picture, isCutout: false)
        #endif
        cache[key] = sticker
        return sticker
    }

    #if os(iOS)
    /// Cutouts are cached in Caches (they can always be made again from the card's picture).
    private static var cutoutDirectory: URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StickerCutouts", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    #endif
}

#if os(iOS)
/// Cuts a picture's subject out with Vision (`VNGenerateForegroundInstanceMaskRequest`, built into
/// iOS 17+, nothing to download) and gives it a white sticker edge. Nil when Vision finds no
/// subject (a pattern, a landscape) or can't run (some simulators): the game then shows the plain
/// picture in a sticker frame.
nonisolated enum StickerCutout {
    static let edge: CGFloat = 10

    static func make(from image: UIImage) -> UIImage? {
        guard let cgImage = image.cgImage, let cut = make(from: cgImage) else { return nil }
        return UIImage(cgImage: cut)
    }

    static func make(from cgImage: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            #if DEBUG
            print("[spiele] Vision foreground mask failed: \(error)")
            #endif
            return nil
        }
        guard let observation = request.results?.first, !observation.allInstances.isEmpty,
              let maskBuffer = try? observation.generateScaledMaskForImage(forInstances: observation.allInstances,
                                                                          from: handler)
        else { return nil }

        let source = CIImage(cgImage: cgImage)
        let mask = CIImage(cvPixelBuffer: maskBuffer)
        // A subject smaller than a tenth of the picture isn't worth a sticker.
        let context = CIContext()
        let average = CIFilter.areaAverage()
        average.inputImage = mask
        average.extent = mask.extent
        if let output = average.outputImage {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                           format: .RGBA8, colorSpace: nil)
            if pixel[0] < 25 { return nil }
        }

        let padded = source.extent.insetBy(dx: -edge * 2, dy: -edge * 2)
        let dilate = CIFilter.morphologyMaximum()
        dilate.inputImage = mask.clampedToExtent()
        dilate.radius = Float(edge)
        guard let wide = dilate.outputImage?.cropped(to: padded) else { return nil }

        let clear = CIImage(color: .clear).cropped(to: padded)
        let white = CIImage(color: .white).cropped(to: padded)
        let rim = CIFilter.blendWithMask()
        rim.inputImage = white
        rim.backgroundImage = clear
        rim.maskImage = wide
        let subject = CIFilter.blendWithMask()
        subject.inputImage = source
        subject.backgroundImage = rim.outputImage
        subject.maskImage = mask
        guard let composed = subject.outputImage,
              let bounds = boundingBox(of: wide, in: padded, context: context),
              let cg = context.createCGImage(composed.cropped(to: bounds), from: bounds)
        else { return nil }
        return cg
    }

    /// The rim's bounding box (where the dilated mask is on), so the sticker is cropped to its edge.
    private static func boundingBox(of mask: CIImage, in extent: CGRect, context: CIContext) -> CGRect? {
        let width = Int(extent.width), height = Int(extent.height)
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height)
        context.render(mask, toBitmap: &pixels, rowBytes: width, bounds: extent, format: .L8, colorSpace: nil)
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * width + x] > 32 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        // Bitmap rows run top-down; Core Image's y runs bottom-up.
        return CGRect(x: extent.minX + CGFloat(minX), y: extent.maxY - CGFloat(maxY + 1),
                      width: CGFloat(maxX - minX + 1), height: CGFloat(maxY - minY + 1))
    }
}

// MARK: - The microphone

/// The current recognition request, shared with the audio thread's tap.
nonisolated final class RecognitionRequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func set(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock(); self.request = request; lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); let current = request; lock.unlock()
        current?.append(buffer)
    }
}

/// Popper's and Runner's ear on iOS: SFSpeechRecognizer for de-DE, on-device when the phone can,
/// partial results, and the round's words as `contextualStrings`. That bias makes the recognizer
/// more willing to hear exactly those words, so what the game checks is that the word was heard,
/// not how well it was pronounced. Recognition runs in segments: a new task after each final
/// result or error, and after a pause once a segment is 15 s old (Apple's tasks stop after about
/// a minute). The conversation's `SpeechRecognitionService` stays as it is.
@MainActor
final class GameSpeechListener: VocabGameEar {
    private(set) var transcript = ""
    private(set) var segment = 0
    private(set) var micState = VocabGameMicState.idle
    private(set) var message: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest? {
        didSet { requestBox.set(request) }
    }
    private let requestBox = RecognitionRequestBox()
    private var task: SFSpeechRecognitionTask?
    private var hints: [String] = []
    private var generation = 0
    private var segmentStarted = Date()
    private var lastChange = Date()
    private var failures = 0
    private var watchdog: Task<Void, Never>?

    func start(hints: [String]) async {
        self.hints = hints
        micState = .starting
        guard let recognizer else {
            block(.unavailable, VocabGameCopy.micUnavailable)
            return
        }
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speech == .authorized else {
            block(.denied, VocabGameCopy.micDenied)
            return
        }
        let mic = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard mic else {
            block(.denied, VocabGameCopy.micDenied)
            return
        }
        guard recognizer.isAvailable else {
            block(.unavailable, VocabGameCopy.micUnavailable)
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let input = audioEngine.inputNode
            input.removeTap(onBus: 0)
            let box = requestBox
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
                // On the audio thread: to whichever segment's request is current.
                box.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            teardown()
            block(.unavailable, VocabGameCopy.micUnavailable)
            return
        }
        micState = .listening
        startSegment()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                self?.checkRollover()
            }
        }
    }

    func stop() {
        watchdog?.cancel()
        watchdog = nil
        teardown()
        if !micState.isBlocked { micState = .idle }
    }

    private func block(_ state: VocabGameMicState, _ text: String) {
        micState = state
        message = text
    }

    private func startSegment() {
        guard micState == .listening, let recognizer else { return }
        task?.cancel()
        request?.endAudio()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = hints
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request
        generation += 1
        segment += 1
        transcript = ""
        segmentStarted = Date()
        lastChange = Date()
        let mine = generation
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                guard let self, mine == self.generation else { return }
                if let text, text != self.transcript {
                    self.transcript = text
                    self.lastChange = Date()
                    self.failures = 0
                }
                if failed { self.failures += 1 }
                if isFinal || failed { self.segmentEnded() }
            }
        }
    }

    private func segmentEnded() {
        guard micState == .listening else { return }
        if failures >= 3, transcript.isEmpty {
            stop()
            block(.unavailable, VocabGameCopy.micUnavailable)
            return
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000)
            self?.startSegment()
        }
    }

    /// After a pause, a segment older than 15 s starts over (Gallery's rollover); any segment is
    /// replaced before Apple's one-minute limit.
    private func checkRollover() {
        guard micState == .listening else { return }
        let age = Date().timeIntervalSince(segmentStarted)
        let quiet = Date().timeIntervalSince(lastChange)
        if (age >= 15 && quiet >= VocabGameListening.pauseSeconds) || age >= 50 {
            startSegment()
        }
    }

    private func teardown() {
        generation += 1
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
#endif
