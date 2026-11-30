import Foundation
import GermanVoice

/// The device and build facts a bug report wants, under iOS's names (`Services/DeviceInfo.swift`),
/// so the shared `FeedbackSection` fills its diagnostics the same way on both apps.
enum DeviceInfo {
    /// "0.0.1" — the marketing version.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// "1" — the build number.
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    }

    /// "0.0.1 (1)".
    static var appVersion: String { "\(version) (\(build))" }

    /// "Google Pixel 9a".
    static var deviceModel: String { DeviceFacts.shared.model }

    /// "Android 16".
    static var osVersion: String { DeviceFacts.shared.system }
}

/// iOS's `DeviceCapability.ramGB`: physical memory in GB as marketed (rounded up, since the
/// kernel's share only ever subtracts). `ModelReadiness+Platform.swift` reads it the same way.
enum DeviceCapability {
    static var ramGB: Int {
        Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824).rounded(.up))
    }
}
