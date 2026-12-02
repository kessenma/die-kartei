import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

/// The app's springs, per platform. Call sites ask for `Motion.snappy`, not `.snappy`.
///
/// iOS gets exactly the SwiftUI springs it always had. SkipUI plays every SwiftUI spring
/// (`.spring`, `.snappy`, `.bouncy`, `.smooth`) as a tween with `EaseInOutBack`: the value first
/// moves ~10 % the wrong way, then overshoots (the Tagesziel ring dipped before it filled). So on
/// Android:
/// - `snappy` / `smooth` (short UI changes: chips, filters, rows) ease out over the same duration,
///   as Material does for things that change or enter;
/// - `spring` / `bouncy` become a real spring (`.interpolatingSpring`, Compose `SpringSpec`) with
///   the same physics as iOS's: stiffness (2π / response)², damping ratio = dampingFraction (or
///   1 − bounce). A critically damped one (bounce 0) never overshoots. A real spring can't be
///   delayed or repeated in SkipUI (`.delay` is dropped), so a spring with `delay:` eases out
///   instead.
enum Motion {
    // MARK: Snappy and smooth

    /// `.snappy` (0.5 s).
    static var snappy: Animation { snappy(duration: 0.5) }

    /// `.snappy(duration:)`. On Android an ease-out of the same length.
    static func snappy(duration: Double) -> Animation {
        #if os(Android)
        .easeOut(duration: duration)
        #else
        .snappy(duration: duration)
        #endif
    }

    /// `.smooth(duration:)`. On Android an ease-out of the same length.
    static func smooth(duration: Double = 0.5) -> Animation {
        #if os(Android)
        .easeOut(duration: duration)
        #else
        .smooth(duration: duration)
        #endif
    }

    // MARK: Springs

    /// `.spring(duration:bounce:)` (bounce 0 = critically damped, no overshoot).
    static func spring(duration: Double = 0.5, bounce: Double = 0) -> Animation {
        #if os(Android)
        physical(response: duration, dampingFraction: 1 - bounce)
        #else
        .spring(duration: duration, bounce: bounce)
        #endif
    }

    /// `.spring(response:dampingFraction:)`, optionally delayed.
    static func spring(response: Double, dampingFraction: Double = 0.825, delay: Double = 0) -> Animation {
        #if os(Android)
        if delay > 0 { return .easeOut(duration: response).delay(delay) }
        return physical(response: response, dampingFraction: dampingFraction)
        #else
        let spring = Animation.spring(response: response, dampingFraction: dampingFraction)
        return delay > 0 ? spring.delay(delay) : spring
        #endif
    }

    /// `.bouncy(duration:)` (SwiftUI: bounce 0.3).
    static func bouncy(duration: Double = 0.5) -> Animation {
        #if os(Android)
        physical(response: duration, dampingFraction: 0.7)
        #else
        .bouncy(duration: duration)
        #endif
    }

    #if os(Android)
    /// SwiftUI's spring as Compose's: mass 1, stiffness (2π / response)², damping 4π·ζ / response.
    static func physical(response: Double, dampingFraction: Double) -> Animation {
        let omega = 2 * Double.pi / max(0.05, response)
        let zeta = min(1, max(0.05, dampingFraction))
        return .interpolatingSpring(mass: 1, stiffness: omega * omega, damping: 2 * zeta * omega)
    }
    #endif
}
