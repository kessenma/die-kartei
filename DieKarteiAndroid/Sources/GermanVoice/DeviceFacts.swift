#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.os.Build
#endif

/// The phone's maker, model and Android version (transpiled Kotlin, `android.os.Build`), for the
/// device line in a bug report. iOS reads the same facts with `uname` and UIDevice (`DeviceInfo`).
public final class DeviceFacts {
    public static let shared = DeviceFacts()

    public init() {
    }

    /// "Google Pixel 9a".
    public var model: String {
        #if SKIP
        let maker: String = Build.MANUFACTURER
        let model: String = Build.MODEL
        if model.lowercased().hasPrefix(maker.lowercased()) { return model }
        return maker.prefix(1).uppercased() + String(maker.dropFirst()) + " " + model
        #else
        return "unknown"
        #endif
    }

    /// "Android 16".
    public var system: String {
        #if SKIP
        return "Android \(Build.VERSION.RELEASE)"
        #else
        return ProcessInfo.processInfo.operatingSystemVersionString
        #endif
    }
}
#endif
