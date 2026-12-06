//
//  MenuTab.swift
//  german-ai-flashcards
//
//  The four tabs and when a tab drops its pushed screens. Shared with the Android app
//  (DieKarteiCore), whose tab bar follows the same rule.
//

import Foundation

enum MenuTab: String {
    case home, grammar, library, settings

    /// Re-tapping the active tab pops any pushed sub-screen back to that tab's root. The Library
    /// keeps its place.
    var popsToRootOnReselect: Bool { self != .library }

    /// Arriving from another tab pops this one to its root too: pressing Home always lands on the
    /// hub, even with screens still pushed on Home's stack.
    var popsToRootOnArrival: Bool { self == .home }
}
