#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.app.ActivityManager
import android.content.Context
import android.os.Build
#endif

/// The phone's maker, model, Android version (transpiled Kotlin, `android.os.Build`) and memory
/// (`ActivityManager.MemoryInfo`), for the device line in a bug report and the tutor advice. iOS
/// reads the same facts with `uname`, UIDevice and `ProcessInfo` (`DeviceInfo`, `DeviceCapability`).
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

    /// The phone's RAM in bytes as the kernel reports it (`MemoryInfo.totalMem`): the marketed
    /// size less the kernel's share (an 8 GB Pixel 9a reads about 7.4 GiB).
    public var totalMemoryBytes: Int64 {
        #if SKIP
        return memoryInfo().totalMem
        #else
        return Int64(ProcessInfo.processInfo.physicalMemory)
        #endif
    }

    /// Memory the system could hand out right now without swapping (`MemoryInfo.availMem`). A
    /// live reading that falls as apps allocate: for logs and debug lines, not for advice.
    public var availableMemoryBytes: Int64 {
        #if SKIP
        return memoryInfo().availMem
        #else
        return 0
        #endif
    }

    /// Whether the system itself considers memory low right now (`MemoryInfo.lowMemory`).
    public var isLowOnMemory: Bool {
        #if SKIP
        return memoryInfo().lowMemory
        #else
        return false
        #endif
    }

    #if SKIP
    private func memoryInfo() -> ActivityManager.MemoryInfo {
        let context = ProcessInfo.processInfo.androidContext
        let manager = context.getSystemService(Context.ACTIVITY_SERVICE) as! ActivityManager
        let info = ActivityManager.MemoryInfo()
        manager.getMemoryInfo(info)
        return info
    }
    #endif

    /// "Android 16".
    public var system: String {
        #if SKIP
        return "Android \(Build.VERSION.RELEASE)"
        #else
        return ProcessInfo.processInfo.operatingSystemVersionString
        #endif
    }

    /// The system font size as a factor (Settings ▸ Display ▸ Font size: 1.0 default, up to 2.0),
    /// `Configuration.fontScale`. Read when a view draws; the app declares `fontScale` in
    /// `configChanges`, so a change shows on the next redraw.
    public var fontScale: Double {
        #if SKIP
        let scale: Float = ProcessInfo.processInfo.androidContext.resources.configuration.fontScale
        return Double(scale)
        #else
        return 1.0
        #endif
    }
}
#endif
