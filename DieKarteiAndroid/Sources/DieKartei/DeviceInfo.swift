import Foundation
import SwiftUI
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

/// Android's stand-in for iOS's accessibility text sizes (`dynamicTypeSize.isAccessibilitySize`,
/// which the shim can't report): the system font size at 150 % or more. Shared views that make
/// room for very big text read it under `#if os(Android)` (the Library's `DeckRowTrailing`).
enum BigText {
    static var isOn: Bool { DeviceFacts.shared.fontScale >= 1.5 }

    /// How far tab labels grow: 1.3× Material's 12 sp, then no further (iOS caps tab-bar text too).
    static let tabLabelCap = 1.3

    /// The tab labels' font above the cap (12 sp × 1.3 whatever the system font size), nil below.
    static var tabLabelFont: Font? {
        let scale = DeviceFacts.shared.fontScale
        guard scale > tabLabelCap else { return nil }
        return .system(size: 12 * tabLabelCap / scale, weight: .medium)
    }

    /// The rooms layout's five tab labels (docs/NAVIGATION.md): "Einstellungen" broke as
    /// "Einstellunge n" at Material's 12 sp, so 11 sp, growing with the font size up to the same cap.
    static var roomsTabLabelFont: Font {
        let scale = DeviceFacts.shared.fontScale
        return .system(size: 11 * min(scale, tabLabelCap) / max(scale, 0.1), weight: .medium)
    }
}

/// iOS's `DeviceCapability`: the phone's RAM as marketed, and the tutor advice built on it.
enum DeviceCapability {
    /// Physical memory in GB as marketed, from `ActivityManager.MemoryInfo.totalMem` rounded up
    /// (the kernel's share only ever subtracts; `TutorAdvice.marketedGB`). Debug builds can
    /// pretend to be a smaller phone (Settings ▸ About ▸ Background check), to see the warnings.
    static var ramGB: Int {
        #if DEBUG
        if let pretend = debugRAMGB { return pretend }
        #endif
        return TutorAdvice.marketedGB(physicalBytes: UInt64(max(0, DeviceFacts.shared.totalMemoryBytes)))
    }

    /// The tutor advice for this phone (shared with iOS): which tutor to suggest, which may
    /// struggle, when to show the memory check. E4B is suggested from
    /// `TutorAdvice.androidE4BFromRAMGB` (questions.md #7).
    @MainActor static var tutorAdvice: TutorAdvice {
        TutorAdvice(ramGB: ramGB, e4bFromRAMGB: TutorAdvice.androidE4BFromRAMGB)
    }

    /// Debug builds: the RAM size to pretend, or nil for the real one.
    static let debugRAMKey = "debug.pretendRAMGB"
    static var debugRAMGB: Int? {
        #if DEBUG
        let value = UserDefaults.standard.integer(forKey: debugRAMKey)
        return value > 0 ? value : nil
        #else
        return nil
        #endif
    }
}
