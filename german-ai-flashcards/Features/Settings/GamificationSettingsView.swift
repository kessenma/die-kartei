//
//  GamificationSettingsView.swift
//  german-ai-flashcards
//
//  Settings ▸ App ▸ Gamification — the game layer's home. Master switch (on by default), the
//  daily goal behind the Tagesziel ring, and per-feature switches for celebrations, badges and
//  the pyramid. Turning the master off hides every gamified surface; nothing stops accruing,
//  because XP, badges and pyramid fills are all derived from the study log — switching back on
//  restores the full picture.
//
//  Both apps compile this file (the settings come through `GamificationHost`). The per-feature
//  switches and the placement section are in GamificationSettingsView+Platform.swift on each
//  side: Android shows only the switches for features it has.
//

import SwiftUI

struct GamificationSettingsView: View {
    /// iOS: `MLXModelManager`; Android: `LearnerSettings` (GamificationHost.swift).
    var modelManager: any GamificationHost

    @State var showPlacement = false
    /// The estimate lives in UserDefaults, which SwiftUI can't observe — bumping this re-reads it.
    @State var placementRevision = 0

    var body: some View {
        Form {
            SettingsHeader(icon: "gamecontroller", title: "Gamification")

            Section {
                Toggle("Gamification", isOn: Binding(
                    get: { modelManager.gamificationEnabled },
                    set: { modelManager.gamificationEnabled = $0 }
                ))
            } footer: {
                Text(Self.masterFooter)
            }
            .themedListRow()

            if modelManager.gamificationEnabled {
                Section {
                    Picker("Daily goal", selection: Binding(
                        get: { modelManager.dailyGoalMinutes },
                        set: { modelManager.dailyGoalMinutes = $0 }
                    )) {
                        ForEach(ExperienceService.dailyGoalOptions, id: \.self) { minutes in
                            Text("\(minutes) min").tag(minutes)
                        }
                    }
                } header: {
                    Text(verbatim: BilingualLabel.text("Tagesziel · Daily Goal"))
                } footer: {
                    Text("The ring on Home closes when you've studied this many minutes today — any activity counts.")
                }
                .themedListRow()

                featureSwitches

                placementSection
            }
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlacement) {
            PlacementQuizView(modelManager: modelManager) { _ in placementRevision += 1 }
        }
    }

    /// A switch's binding into the host.
    func binding(_ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: get, set: set)
    }
}
