//
//  CelebrationCenter+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of what follows a dismissed celebration: hand it to `ReviewPromptService`, which
//  decides whether it earns the App Store ask. The Android core has its own file
//  (CelebrationFollowUp+Android.swift, nothing to do).
//

import Foundation

enum CelebrationFollowUp {
    static func dismissed(_ celebration: Celebration) {
        ReviewPromptService.shared.celebrationDismissed(celebration)
    }
}
