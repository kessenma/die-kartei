import Foundation

// A real file in the core, not a link to the app: the Android half of iOS's
// Services/CelebrationCenter+Platform.swift (a different name, since one module can't hold two
// files of the same name). iOS offers the App Store rating after a streak celebration; Android
// asks nothing.

enum CelebrationFollowUp {
    static func dismissed(_ celebration: Celebration) {}
}
