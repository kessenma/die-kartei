//
//  NavRestoreSupport.swift
//  german-ai-flashcards
//
//  Reopening where the learner left off, on screen (docs/NAVIGATION.md ▸ Follow-ups, open
//  question 9): screens safe to rebuild mark themselves (`.navRestoreStep`), the rooms shell
//  pushes the selected tab's trail again at launch (`RestoreDestination`), and screens whose next
//  step needs the tutor load it in the background while the learner looks (`.preloadsTutor`).
//  The rules are pure (`NavRestore.swift`).
//

import SwiftUI
import SwiftData

/// Each tab's trail of restorable screens, kept as it changes (the app can be killed any time).
@MainActor
enum NavTrailStore {
    private static var tracker = NavTrailTracker(
        trails: NavRestore.decode(UserDefaults.standard.data(forKey: NavRestore.defaultsKey)))

    static func trail(for tab: NavTab) -> [NavRestoreStep] { tracker.trail(for: tab) }

    /// A marked screen came on screen in `tab` (nil = the tab's root).
    static func appeared(_ step: NavRestoreStep?, on tab: NavTab) {
        guard tracker.appeared(step, on: tab) else { return }
        #if DEBUG
        print("[restore] \(tab.rawValue): \(step?.rawValue ?? "root") → \(trail(for: tab).map(\.rawValue))")
        #endif
        save()
    }

    static func set(_ trail: [NavRestoreStep], for tab: NavTab) {
        tracker.set(trail, for: tab)
        save()
    }

    /// `steps` were pushed at launch (the root still appears under them once).
    static func beginRestore(_ steps: [NavRestoreStep], on tab: NavTab) {
        tracker.beginRestore(steps, on: tab)
        save()
    }

    private static func save() {
        UserDefaults.standard.set(NavRestore.encode(tracker.trails), forKey: NavRestore.defaultsKey)
    }

    /// Whether a step can still be opened: the thing exists, the feature is in this build and
    /// opens as a push. Rooms and kinds always can.
    static func exists(_ step: NavRestoreStep, in context: ModelContext) -> Bool {
        switch step {
        case .room, .kind:
            return true
        case .feature(let id):
            return FeatureCatalog.feature(id) != nil && !FeatureDestination.presentsAsSheet(id)
        case .item(let ref):
            return restorableKinds.contains(ref.kind) && MeinsStore.feedItem(for: ref, in: context) != nil
        }
    }

    /// The readers. A Schreibblatt sheet, a chat and a deck's player are exercises: a relaunch
    /// opens the list they were started from.
    static let restorableKinds: Set<MeinsKind> = [.geschichten, .lieder, .texte]
}

extension View {
    /// This screen can be rebuilt at launch (open question 9): it joins its tab's trail when it
    /// comes on screen. Only for lists, rooms and readers, never for an exercise in progress.
    func navRestoreStep(_ step: NavRestoreStep) -> some View {
        modifier(NavRestoreMarker(step: step))
    }

    /// A tab's first screen: coming back to it empties the tab's trail.
    func navRestoreRoot() -> some View {
        modifier(NavRestoreMarker(step: nil))
    }
}

private struct NavRestoreMarker: ViewModifier {
    let step: NavRestoreStep?
    /// Set by the rooms shell on each tab's stack; nil in the classic layout (nothing recorded).
    @Environment(\.shellTabKey) private var tabKey

    func body(content: Content) -> some View {
        content.onAppear {
            guard let tabKey, let tab = NavTab(rawValue: tabKey) else { return }
            NavTrailStore.appeared(step, on: tab)
        }
    }
}

/// A restored step's screen: the same screens the rooms layout pushes. A reader opens at the
/// spot it was left at (`ResumePoint`).
struct RestoreDestination: View {
    let step: NavRestoreStep

    var body: some View {
        switch step {
        case .room(let room):
            RoomDestination(room: room)
        case .feature(let id):
            FeatureDestination(featureID: id)
        case .kind(let kind):
            KindDestination(kind: kind)
        case .item(let ref):
            MeinsItemDestination(ref: ref)
                .environment(\.resumeTarget, ResumePointStore.point(for: ref.key))
        }
    }
}

// MARK: - Tutor preload

extension View {
    /// The screen's next step needs `model` (a lookup, a translation, a chat): load it in the
    /// background once the learner has stayed a moment, if it is on disk, fits, and nothing else
    /// is using the tutor or drawing (`TutorPreloadRule`; `loadModel` keeps its own guards).
    func preloadsTutor(_ model: MLXModel, service: MLXGenerationService) -> some View {
        modifier(TutorPreload(model: model, service: service))
    }
}

private struct TutorPreload: ViewModifier {
    let model: MLXModel
    let service: MLXGenerationService
    @AppStorage(TutorPreloadRule.enabledKey) private var enabled = true

    func body(content: Content) -> some View {
        content.task(id: model) {
            try? await Task.sleep(for: .seconds(TutorPreloadRule.dwellSeconds))
            guard !Task.isCancelled else { return }
            let state = TutorPreloadRule.State(
                enabled: enabled,
                isOnDisk: model.isDownloaded,
                isLoaded: service.isModelLoaded && service.currentModel == model,
                isLoading: service.isLoading,
                isGenerating: service.isGenerating,
                picturesBusy: StoryImageService.shared.isBusy,
                fitsBudget: !MemoryBudget.isOverBudget(model) || MemorySaver.allowsOversizedModels,
                isSystemModel: model == .appleIntelligence,
                sessionAllows: LaunchSession.preloadsTutor
            )
            let go = TutorPreloadRule.shouldPreload(state)
            #if DEBUG
            print("[preload] \(model.rawValue): \(go ? "loading" : "skip") (on disk \(state.isOnDisk), loaded \(state.isLoaded), busy \(state.isLoading || state.isGenerating || state.picturesBusy), fits \(state.fitsBudget), session \(state.sessionAllows))")
            #endif
            guard go else { return }
            // Not tied to the screen: leaving mid-load must not cancel a load halfway.
            Task { @MainActor in await service.loadModel(model) }
        }
    }
}
