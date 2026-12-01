// The wizard's Android parts (iOS has its own file of this name): the tutor's pitch, no picture
// model, and how the wizard's tutor calls reach `TutorStore`. The wizard itself
// (OnboardingWizardView.swift) is iOS's file.

import SwiftUI
@testable import DieKarteiCore

extension OnboardingWizardView {
    /// No picture model on Android yet, so the welcome page doesn't mention one.
    static var offersPictureModel: Bool { false }

    /// What the teacher download adds (iOS also names stories, which aren't on Android yet).
    static var tutorDetail: String {
        "Conversation practice with AI coaching that explains what you got wrong."
    }

    /// iOS shows `HeroModelPitchContent` (its descriptors are iOS's). Here: the tutor's name, what
    /// it does in this app, and the download.
    var pitchPage: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 14) {
                    hero.logoImage
                        .resizable()
                        .scaledToFit()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .accessibilityHidden(true)
                        .padding(.top, 8)
                    Text(hero.displayName)
                        .font(.title2)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                    Text("A German tutor trained for this app.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: 14) {
                    pitchPoint("Talks with you in German, at your level.")
                    pitchPoint("Corrects what you write or say, and says why.")
                    pitchPoint("Runs on this \(ThisDevice.name): private, free, and it works offline.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(ThemeSystemColor.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16))
                Text("A one-time download of about \(hero.approximateSizeLabel). It keeps going if you leave the app or lock the screen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom) { pitchActionBar }
    }

    func pitchPoint(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(hero.theme.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension MLXModel {
    /// The tutor pitched when none fits the phone's RAM (iOS: MLXModel+Descriptors.swift).
    static var hero: MLXModel { .gemma4_E4B_german }

    /// The model's file is on the phone (iOS: in the hub cache).
    var isDownloaded: Bool { TutorStore.shared.isOnDevice(self) }
}

/// The wizard's "Download" (iOS: `MLXGenerationService.loadModel`): choose the tutor and start its
/// download, which runs as a background job. It loads into memory the first time it's used.
extension TutorStore: TutorLoading {
    var isModelLoaded: Bool { available != nil }

    func loadModel(_ model: MLXModel) async {
        if selectedID != model.rawValue { selectedID = model.rawValue }
        if !isOnDevice(model) { download(model) }
    }
}
