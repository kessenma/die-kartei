import Foundation

/// Parakeet TDT 0.6B v3 for Android's listening (docs/SPRECHSPIELE.md ▸ C): the files the app
/// downloads, pinned to one revision of each Hugging Face repo and checked by size and SHA-256
/// (`GGUFDownloader` does any file, not only GGUFs). Android only; iOS keeps Apple's recognizer.
///
/// Model: nvidia/parakeet-tdt-0.6b-v3 (CC-BY-4.0), converted to ONNX int8 by the sherpa-onnx
/// project (csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8). Voice detector: Silero VAD
/// (MIT), from csukuangfj/vad. Runtime: sherpa-onnx (Apache-2.0).
nonisolated enum ParakeetCatalog {
    static let folderName = "parakeet-tdt-0.6b-v3-int8"

    static let modelRepo = "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8"
    static let modelRevision = "ed5d745623472f97cfc2e6c2916ee248798fc5a8"
    static let vadRepo = "csukuangfj/vad"
    static let vadRevision = "fba88cd2e921609e7675c3aaf51e0b9b295da4bc"

    /// One downloadable file and where it comes from.
    struct File: Hashable, Sendable {
        let release: GGUFRelease
        let revision: String

        var url: URL {
            URL(string: "https://huggingface.co/\(release.repoID)/resolve/\(revision)/\(release.fileName)")!
        }
    }

    static let files: [File] = [
        File(release: GGUFRelease(repoID: modelRepo, fileName: "encoder.int8.onnx", quant: "int8", bytes: 652_282_294,
                                  sha256: "1afbe69c1ffdabee94755f42e4daf1d93549131a3da11356bda84fcef0f2c479"),
             revision: modelRevision),
        File(release: GGUFRelease(repoID: modelRepo, fileName: "decoder.int8.onnx", quant: "int8", bytes: 11_845_274,
                                  sha256: "0222a86147299d4dee90edf95b6d13827edb42ad8b7c9cf0b2582f030937c0b5"),
             revision: modelRevision),
        File(release: GGUFRelease(repoID: modelRepo, fileName: "joiner.int8.onnx", quant: "int8", bytes: 6_355_277,
                                  sha256: "cbd02f3696e9944970111fb439d9c3fd365a80374565f13f2b9c7007d253fc98"),
             revision: modelRevision),
        File(release: GGUFRelease(repoID: modelRepo, fileName: "tokens.txt", quant: "", bytes: 93_939,
                                  sha256: "d58544679ea4bc6ac563d1f545eb7d474bd6cfa467f0a6e2c1dc1c7d37e3c35d"),
             revision: modelRevision),
        File(release: GGUFRelease(repoID: vadRepo, fileName: "silero_vad.onnx", quant: "", bytes: 1_807_522,
                                  sha256: "a35ebf52fd3ce5f1469b2a36158dba761bc47b973ea3382b3186ca15b1f5af28"),
             revision: vadRevision),
    ]

    /// Everything together, for the model screen (≈ 672 MB).
    static var totalBytes: Int64 { files.reduce(0) { $0 + $1.release.bytes } }

    /// The credit line the Sources & Credits page carries (CC-BY-4.0 asks for attribution).
    static let attribution = """
        Speech recognition on Android: Parakeet TDT 0.6B v3 by NVIDIA \
        (huggingface.co/nvidia/parakeet-tdt-0.6b-v3), licensed CC BY 4.0, converted to ONNX \
        (int8) by the sherpa-onnx project (k2-fsa, Apache 2.0). Voice detection: Silero VAD (MIT).
        """

    /// The setting: listen with Parakeet when it's on the phone (Android's own recognizer
    /// otherwise). On by default once downloaded; the models screen can switch it off.
    static let enabledKey = "parakeet.enabled"
}
