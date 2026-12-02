//
//  HomeLayout.swift
//  german-ai-flashcards
//
//  PROTOTYPE (UI_POLISH.md Phase 8a, branch ui-polish-phase8-proto): the order of Home's "For
//  You" list, behind one key so Kyle can compare the options without a rebuild. Shared with the
//  Android app (DieKarteiAndroid/shared_views.txt). Today's order stays the default.
//
//  iOS: launch with `-home.layout nextFirst` (or `weekStrip`). Android: a `home.layout` string in
//  shared_prefs/defaults.xml.
//

import SwiftUI

/// How Home's "For You" list is laid out.
enum HomeLayout: String, CaseIterable, Identifiable {
    /// Today's order: level card, the full streak calendar, This Week, then Up Next.
    case classic
    /// Option A: Up Next first, then the level card, a one-week streak strip (tap → month),
    /// then This Week.
    case nextFirst
    /// Option B: today's order, with the calendar collapsed to a one-week strip.
    case weekStrip

    static let key = "home.layout"

    var id: String { rawValue }

    /// Up Next sits at the top of the list.
    var upNextFirst: Bool { self == .nextFirst }

    /// The streak calendar starts as a one-week strip.
    var compactStreak: Bool { self != .classic }
}
