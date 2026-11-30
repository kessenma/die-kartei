import Foundation
@testable import DieKarteiCore

// The Android app's `WhatsNew`, under iOS's names (`Services/WhatsNewService.swift`) so the shared
// `WhatsNewView` reads it. The notes are Android's own (Resources/whats_new_android.json, the iOS
// file's format): the iOS notes describe iOS features, many of which aren't here.

@MainActor
enum WhatsNew {
    /// Newest first. Release builds drop the `unreleased` entry, as on iOS.
    static let releases: [WhatsNewRelease] = {
        guard let url = Bundle.module.url(forResource: "whats_new_android", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(WhatsNewFile.self, from: data)
        else { return [] }
        #if DEBUG
        return file.releases
        #else
        return file.releases.filter { !$0.isUnreleased }
        #endif
    }()

    /// The release to show open: the newest, as iOS's Debug build does (Android has no shipped
    /// versions yet).
    static var current: WhatsNewRelease? { releases.first }
}

extension WhatsNewHighlight {
    /// The symbol to draw. iOS checks the name against the system's symbols; Android's come from
    /// the generated symbolsets, which hold every name in docs/android-parity/icon-map.csv.
    var resolvedSymbol: String { symbol ?? "sparkles" }
}
