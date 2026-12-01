//
//  KasusDrillModule.swift
//  german-ai-flashcards
//
//  What an exercise type gives the drill shell (`GrammarDrillShell`): its items, how a tap on
//  one is graded, and the views for the hero, the answer panel, an optional stage above the hero
//  and an optional toolbar item. The shell owns every piece of state (the round, the pick, the
//  card, the summary, haptics, recording, the DEBUG prefill); a module is a value that reads a
//  context and calls back.
//
//  The grading half (items, picks, grades) is `KasusDrillGrading` in KasusDrillGrading.swift,
//  Foundation only and shared with Android; this file adds the views.
//
//  A step is usually one tap. A multi-tap step (Rollen's Ja/Nein walk, Finde den Fehler's "found,
//  now fix it") keeps scratch state in `Partial` and answers `.partial` until the tap that grades.
//

import SwiftUI

// MARK: - The module

@MainActor
protocol KasusDrillModule: KasusDrillGrading {
    associatedtype Hero: View
    associatedtype Panel: View
    associatedtype Stage: View = EmptyView
    associatedtype Toolbar: View = EmptyView

    @ViewBuilder func hero(_ ctx: KasusDrillContext<Self>) -> Hero
    @ViewBuilder func panel(_ ctx: KasusDrillContext<Self>) -> Panel
    /// Above the hero, outside the per-step identity: the 3D word, a timer.
    @ViewBuilder func stage(_ ctx: KasusDrillContext<Self>) -> Stage
    /// A trailing toolbar item (Rollen's mode menu).
    @ViewBuilder func toolbar(_ ctx: KasusDrillContext<Self>) -> Toolbar
    /// The line under the inputs until a pick is made.
    func hint(_ ctx: KasusDrillContext<Self>) -> String
    /// A miss in the summary: the sentence with the answer in place.
    func missText(_ item: Item, _ answer: KasusDrillAnswer<Pick>) -> Text
    /// The summary's line under the score.
    func scoreLine(_ round: KasusDrillRound<Self>) -> String
    /// The summary's note at the bottom (recognition only …). Nil for none.
    func summaryNote(_ round: KasusDrillRound<Self>) -> String?
}

extension KasusDrillModule {
    func missText(_ item: Item, _ answer: KasusDrillAnswer<Pick>) -> Text {
        answer.graded.result.record.map(KasusConceptSentence.text) ?? Text("")
    }

    func scoreLine(_ round: KasusDrillRound<Self>) -> String { "right on the first try" }

    func summaryNote(_ round: KasusDrillRound<Self>) -> String? {
        meta.coachPolicy == .never
            ? "Recognition only: this round counts for your streak, never for the coach's case skills."
            : nil
    }
}

extension KasusDrillModule where Stage == EmptyView {
    func stage(_ ctx: KasusDrillContext<Self>) -> EmptyView { EmptyView() }
}

extension KasusDrillModule where Toolbar == EmptyView {
    func toolbar(_ ctx: KasusDrillContext<Self>) -> EmptyView { EmptyView() }
}

// MARK: - The context

/// What a module's views are handed: the step on screen and the shell's state around it. Views
/// read it and call `pick` or `restart`; they never hold state of their own about the round.
struct KasusDrillContext<Module: KasusDrillModule> {
    let session: GrammarDrillSession
    let round: KasusDrillRound<Module>
    /// The step on screen: the one just answered until Weiter, else the round's current.
    let item: Module.Item
    let stepIndex: Int
    /// This step's pick, until Weiter.
    let picked: Module.Pick?
    /// This step's grade, until Weiter.
    let answer: KasusGradedAnswer?
    /// The step's scratch state (a walk in progress).
    let partial: Module.Partial?
    /// A `.partial` outcome's line, shown on the card until Weiter.
    let partialLine: String?
    /// The play area's height, for a stage that takes a share of it.
    let playHeight: CGFloat
    /// The English toggle, kept across items.
    let showEnglish: Binding<Bool>
    /// The article table is pinned over the round.
    let referencePinned: Bool
    /// Hands a pick to the shell.
    let pick: (Module.Pick) -> Void
    /// Rebuilds the round over the same items with another variant (a mode switch). Only before
    /// the first answer; the shell ignores it afterwards.
    let restart: (DrillVariant) -> Void
    /// Ends the round now, over the steps answered so far (a timer running out).
    let finish: () -> Void

    /// Something was answered or a step is under way: a mode can't change any more.
    var isLocked: Bool { !round.answers.isEmpty || partial != nil || partialLine != nil || answer != nil }

    /// A pick is showing (graded or partial): the inputs are locked until Weiter.
    var isShowingFeedback: Bool { answer != nil || partialLine != nil }
}
