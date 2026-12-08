//
//  GamificationSettingsView+Platform.swift
//  german-ai-flashcards
//
//  iOS's parts of Settings ▸ Gamification: the switches for celebrations, badges, the pyramid
//  and „Weißt du es noch?“, and the placement section. The Android app has its own file of the
//  same name with the parts it has.
//

import SwiftUI

extension GamificationSettingsView {
    static let masterFooter = "The level card, daily goal (Tagesziel), badges (Abzeichen) and the learning pyramid (Lernpyramide) on Home. Off hides them all — your progress keeps accruing either way."

    var featureSwitches: some View {
        Section {
            Toggle("Celebrations", isOn: binding({ modelManager.gamificationCelebrationsEnabled },
                                                  { modelManager.gamificationCelebrationsEnabled = $0 }))
            Toggle("Badges (Abzeichen)", isOn: binding({ modelManager.gamificationBadgesEnabled },
                                                       { modelManager.gamificationBadgesEnabled = $0 }))
            Toggle("Learning pyramid", isOn: binding({ modelManager.gamificationPyramidEnabled },
                                                     { modelManager.gamificationPyramidEnabled = $0 }))
            Toggle("„Weißt du es noch?“", isOn: binding({ modelManager.gamificationRememberProbeEnabled },
                                                       { modelManager.gamificationRememberProbeEnabled = $0 }))
        } footer: {
            Text("Celebrations off keeps the numbers and badges, loses the confetti. „Weißt du es noch?“ is the one-question check on Dein Weg that re-tests something you mastered a while ago.")
        }
        .themedListRow()
    }

    var placementSection: some View {
        Section {
            Button(PlacementService.current == nil ? "Take the placement check" : "Retake the placement check") {
                showPlacement = true
            }
            // No "Remove the estimate" here either — switching, stopping and reviewing all
            // live on the history screen now, where they read as managing a list rather
            // than clearing a slot.
            if !PlacementAttemptStore.isEmpty {
                NavigationLink {
                    PlacementReviewView(modelManager: modelManager)
                } label: {
                    Label("Your checks", systemImage: "list.bullet.rectangle")
                }
            }
        } header: {
            BiText("Einstufung · Placement")
        } footer: {
            Text(placementFooter)
        }
        .themedListRow()
    }

    var placementFooter: String {
        guard let placement = PlacementService.current else {
            return "A three-minute check that drafts a blueprint of what you already know on the pyramid, and sets the level for stories and conversations."
        }
        if placement.declaredBeginner {
            return "You said you're starting from zero, so there's no blueprint. Take the check whenever that changes."
        }
        let when = placement.takenAt.formatted(date: .abbreviated, time: .omitted)
        return "Placed at \(placement.estimatedLevel.rawValue) on \(when). A blueprint is never counted as built. Every check is kept — compare them, switch which blueprint is applied, or put it away under Your checks."
    }
}
