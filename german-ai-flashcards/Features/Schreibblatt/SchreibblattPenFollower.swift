//
//  SchreibblattPenFollower.swift
//  german-ai-flashcards
//
//  The Schreibblatt's row guardrail on screen: one `SchreibblattPenRow` per page, fed the pen's
//  strokes and Weiter/Zurück, and woken at its `nextDeadline` (the only timer; the rule itself
//  has none). The Spickzettel (its marked row, its scroll, its picture) and the live pictures
//  (`.schreibblattLivePictures`) read the same follower, so they change together.
//  See docs/SCHREIBBLATT.md ▸ Bilder ▸ Which row the pen is in.
//

import SwiftUI

@MainActor
@Observable
final class SchreibblattPenFollower {
    /// The row being written (confirmed by the guardrail); nil before the first stroke.
    private(set) var current: SchreibblattLayout.Cell?
    /// "Vor der Zeile": the pen has rested after its newest stroke (`SchreibblattPenRow.rested`).
    private(set) var rested = false

    /// The rule's whole state. Not observed: it changes with every stroke, and views only care
    /// when `current` or `rested` do.
    @ObservationIgnored private var state = SchreibblattPenRow()
    @ObservationIgnored private var wake: Task<Void, Never>?

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// A pen stroke landed (its bounds, sheet space).
    func land(_ stroke: CGRect, in layout: SchreibblattLayout) {
        state.land(stroke, in: layout, at: now)
        publish()
    }

    /// Weiter or Zurück moved the dock to another table.
    func leaveTable() {
        state.leaveTable()
        publish()
    }

    private func publish() {
        if current != state.current { current = state.current }
        if rested != state.rested { rested = state.rested }
        wake?.cancel()
        guard let deadline = state.nextDeadline else { return }
        let wait = max(0, deadline - now)
        wake = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.state.advance(to: self.now)
            self.publish()
        }
    }

    #if DEBUG
    /// The rule's state, for the DEBUG stroke replay's log.
    var debugState: SchreibblattPenRow { state }
    #endif
}

extension View {
    /// Feeds `follower` from `board`: the pen's strokes and the dock's table. Apply once per page,
    /// before `.schreibblattLivePictures` and the Spickzettel that read it.
    func schreibblattFollowPen(_ follower: SchreibblattPenFollower, layout: SchreibblattLayout,
                               board: PencilBoard) -> some View {
        onChange(of: board.lastStroke) { _, stroke in
            if let stroke { follower.land(stroke, in: layout) }
        }
        .onChange(of: board.pages?.current) { follower.leaveTable() }
        #if DEBUG && os(iOS)
        // `-schreibblatt.debugStrokes 1`: a scripted run of strokes (SchreibblattDebugStrokes).
        .task {
            guard SchreibblattDebugStrokes.isOn else { return }
            await SchreibblattDebugStrokes.run(layout: layout, board: board, follow: follower)
        }
        #endif
    }
}

/// How the pictures and the Spickzettel change: a crossfade, the old fading out while the new
/// fades in. Reduce Motion: a plain short fade.
enum SchreibblattMotion {
    static func crossfade(reduceMotion: Bool) -> Animation {
        reduceMotion ? .linear(duration: SchreibblattPenRow.reducedFade)
            : .easeInOut(duration: SchreibblattPenRow.crossfade)
    }
}
