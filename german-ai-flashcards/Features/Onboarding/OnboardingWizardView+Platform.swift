//
//  OnboardingWizardView+Platform.swift
//  german-ai-flashcards
//
//  The wizard's iOS-only parts: the tutor's pitch (`HeroModelPitchContent` over the brand wash)
//  and the picture-model row. The Android app has its own file of this name; the wizard itself
//  (`OnboardingWizardView.swift`) is shared.
//

import SwiftUI

extension OnboardingWizardView {
    /// The picture model is an iOS download (Android has none yet).
    static var offersPictureModel: Bool { true }

    /// What the teacher download adds (the welcome page's second row).
    static var tutorDetail: String {
        "AI-generated stories, and conversation practice with AI coaching that explains what you got wrong."
    }

    var pitchPage: some View {
        ScrollView {
            HeroModelPitchContent(model: hero)
                .padding()
                .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom) { pitchActionBar }
        .background { ModelSheetBackground(model: hero) }
    }
}
