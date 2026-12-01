//
//  WortschatzService+Colors.swift
//  german-ai-flashcards
//
//  The colours of the box: a browse row's status badge and the Karteikasten's seven bars. Apart
//  from `WortschatzService` (DieKarteiCore, Foundation only) because they are SwiftUI; both apps
//  compile this file.
//

import SwiftUI

extension WortschatzService {
    static func badgeColor(_ card: some WortschatzCard, style: FlashcardStyle, leitnerSession: Int, now: Date = .now) -> Color {
        switch status(card, style: style, leitnerSession: leitnerSession, now: now) {
        case .new: return .gray
        case .due: return .orange
        case .known: return .green
        case .scheduled: return bucketColor(bucketIndex(card, style: style))
        }
    }

    static func bucketColor(_ index: Int) -> Color {
        switch index {
        case 0: .gray
        case 1: .red
        case 2: .orange
        case 3: .yellow
        case 4: .mint
        case 5: .blue
        default: .green
        }
    }
}

extension WortschatzService.Bucket {
    var color: Color { WortschatzService.bucketColor(id) }
}
