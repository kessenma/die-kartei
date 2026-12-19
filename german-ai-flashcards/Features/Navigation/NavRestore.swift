//
//  NavRestore.swift
//  german-ai-flashcards
//
//  Reopening where the learner left off (docs/NAVIGATION.md ▸ Follow-ups, open question 9).
//  The app already reopens the last tab; this keeps, per tab, the trail of screens that are safe
//  to rebuild (a room, a feature's first screen, a Meins list, a story / song / text reader) and
//  pushes it again at launch. Mid-exercise screens (covers, sheets, a chat) never join the
//  trail, so a relaunch lands on the screen they were opened from. A thing that's gone cuts the
//  trail there; a launch after a restore that didn't survive skips restoring once, so a screen
//  that crashes can't trap the app in a crash loop, and so does a launch after a session that was
//  killed on screen or mid tutor load (`launchPlan`, which also holds the tutor preload back for
//  that session). Plus the rule for loading the tutor in the
//  background when a screen's next step needs it. Foundation-only, shared with Android.
//

import Foundation

/// One screen of a tab's trail: "room:hoeren", "feature:diktat", "kind:lieder",
/// "item:geschichten:<uuid>".
nonisolated enum NavRestoreStep: Hashable, Sendable {
    case room(NavRoom)
    case feature(String)
    case kind(MeinsKind)
    case item(MeinsItemRef)

    var rawValue: String {
        switch self {
        case .room(let room): "room:\(room.rawValue)"
        case .feature(let id): "feature:\(id)"
        case .kind(let kind): "kind:\(kind.rawValue)"
        case .item(let ref): "item:\(ref.key)"
        }
    }

    init?(rawValue: String) {
        guard let colon = rawValue.firstIndex(of: ":") else { return nil }
        let head = rawValue[..<colon]
        let rest = String(rawValue[rawValue.index(after: colon)...])
        switch head {
        case "room": guard let room = NavRoom(rawValue: rest) else { return nil }; self = .room(room)
        case "feature": guard !rest.isEmpty else { return nil }; self = .feature(rest)
        case "kind": guard let kind = MeinsKind(rawValue: rest) else { return nil }; self = .kind(kind)
        case "item": guard let ref = MeinsItemRef(key: rest) else { return nil }; self = .item(ref)
        default: return nil
        }
    }

    /// The step is the tab itself (a room or kind chosen in the iPad sidebar is its own tab):
    /// that screen is the root, not something pushed on it.
    func isRoot(of tab: NavTab) -> Bool {
        switch (self, tab) {
        case (.room(let a), .room(let b)): a == b
        case (.kind(let a), .kind(let b)): a == b
        default: false
        }
    }
}

nonisolated enum NavRestore {
    /// JSON `[tab rawValue: [step rawValue]]`.
    static let defaultsKey = "nav.restorePaths"
    /// Set while a restored screen hasn't proven itself (`settleSeconds` in the foreground).
    static let pendingKey = "nav.restorePending"
    /// Settings ▸ Appearance: reopen the last screen, not only the last tab (default on).
    static let enabledKey = "nav.restoreScreens"
    /// Deeper than this is a path no one retraces by hand: keep the top of it.
    static let maxDepth = 5
    static let settleSeconds: Double = 8

    static func decode(_ data: Data?) -> [String: [NavRestoreStep]] {
        guard let data, let raw = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        return raw.mapValues { $0.compactMap(NavRestoreStep.init(rawValue:)) }
    }

    static func encode(_ trails: [String: [NavRestoreStep]]) -> Data? {
        try? JSONEncoder().encode(trails.mapValues { $0.map(\.rawValue) })
    }

    /// The tab's trail after `step` came on screen: back to it when it is already in the trail
    /// (the learner popped to it), else pushed on top. The tab's root empties it.
    static func trail(_ trail: [NavRestoreStep], appearing step: NavRestoreStep, on tab: NavTab) -> [NavRestoreStep] {
        if step.isRoot(of: tab) { return [] }
        if let index = trail.lastIndex(of: step) { return Array(trail[...index]) }
        return Array((trail + [step]).suffix(maxDepth))
    }

    /// What to push at launch: the trail up to the first step that can't be opened any more (a
    /// deleted story, a feature this build doesn't have). Everything gone = the tab's root.
    static func restorable(_ trail: [NavRestoreStep], exists: (NavRestoreStep) -> Bool) -> [NavRestoreStep] {
        var out: [NavRestoreStep] = []
        for step in trail.prefix(maxDepth) {
            guard exists(step) else { break }
            out.append(step)
        }
        return out
    }

    /// Restore at this launch? Not when switched off, and not right after a restore that never
    /// settled: the app went down on (or soon after) the restored screen, so this once the tab
    /// opens at its root.
    static func shouldRestore(enabled: Bool, lastRestoreUnsettled: Bool) -> Bool {
        launchPlan(enabled: enabled, lastRestoreUnsettled: lastRestoreUnsettled, previous: .clean).screens == .lastTrail
    }

    /// What this launch reopens, and whether screens may load the tutor ahead this session
    /// (CRASHES-2026-12.md ▸ C). The 8-s guard above catches a restore that dies at once; a
    /// memory kill on a tutor screen can come minutes later. So when the last session was
    /// killed while on screen, or died mid tutor load, this launch opens the tab's root (never
    /// the deep trail) and loads nothing ahead: restoring that screen and loading its tutor at
    /// once would walk straight back into the same kill. The next launch restores as usual.
    static func launchPlan(enabled: Bool, lastRestoreUnsettled: Bool, previous: PreviousSessionEnd) -> NavLaunchPlan {
        let troubled = previous.closedWhileInUse || previous.interruptedLoad
        let deep = enabled && !lastRestoreUnsettled && !troubled
        return NavLaunchPlan(
            screens: deep ? .lastTrail : .tabRoot,
            dropsTrail: lastRestoreUnsettled || troubled,
            preloadsTutor: !troubled
        )
    }
}

/// How the previous session ended, as the launch's diagnostics read it
/// (`MemoryDiagnostics.beginSession`, `MLXGenerationService.takeInterruptedLoad`).
nonisolated struct PreviousSessionEnd: Equatable, Sendable {
    /// Killed while on screen ("Closed while in use": a memory kill or a crash). Not set for a
    /// kill in the background, a swipe from the app switcher, or an app / iOS update.
    var closedWhileInUse: Bool
    /// A tutor load was still running when the app went.
    var interruptedLoad: Bool

    static let clean = PreviousSessionEnd(closedWhileInUse: false, interruptedLoad: false)
}

/// The launch's decision (`NavRestore.launchPlan`).
nonisolated struct NavLaunchPlan: Equatable, Sendable {
    enum Screens: Equatable, Sendable {
        /// The selected tab's saved trail (rooms, lists, a reader at its spot).
        case lastTrail
        /// The selected tab's first screen.
        case tabRoot
    }
    var screens: Screens
    /// Forget the selected tab's saved trail (it ended badly).
    var dropsTrail: Bool
    /// Screens may load their tutor ahead (`TutorPreloadRule`) this session.
    var preloadsTutor: Bool
}

/// Every tab's trail as screens come and go. A restored path needs one exception: the tab's
/// root (and nothing between it and the top) still appears once under the pushed screens, which
/// would empty the trail; until the restored top shows, root appearances are ignored.
nonisolated struct NavTrailTracker: Sendable {
    private(set) var trails: [String: [NavRestoreStep]]
    private var restoring: [String: [NavRestoreStep]] = [:]

    init(trails: [String: [NavRestoreStep]] = [:]) {
        self.trails = trails
    }

    func trail(for tab: NavTab) -> [NavRestoreStep] { trails[tab.rawValue] ?? [] }

    mutating func set(_ trail: [NavRestoreStep], for tab: NavTab) {
        trails[tab.rawValue] = trail
    }

    /// `steps` were just pushed at launch.
    mutating func beginRestore(_ steps: [NavRestoreStep], on tab: NavTab) {
        trails[tab.rawValue] = steps
        restoring[tab.rawValue] = steps.isEmpty ? nil : steps
    }

    /// A marked screen came on screen (nil = the tab's root). True when the trail changed.
    @discardableResult
    mutating func appeared(_ step: NavRestoreStep?, on tab: NavTab) -> Bool {
        var base = trail(for: tab)
        if let restored = restoring[tab.rawValue] {
            guard let step else { return false }
            restoring[tab.rawValue] = nil
            base = restored
        }
        let new = step.map { NavRestore.trail(base, appearing: $0, on: tab) } ?? []
        guard new != trail(for: tab) else { return false }
        trails[tab.rawValue] = new
        return true
    }
}

/// When a screen whose next step needs the tutor may load it in the background (docs/MEMORY.md:
/// one heavy resident; `MLXGenerationService.loadModel` keeps its own guards on top).
nonisolated enum TutorPreloadRule {
    /// Settings key: load the tutor ahead on screens that will need it (default on).
    static let enabledKey = "tutor.preloadOnScreens"
    /// Long enough to tell a screen the learner stays on from one passed through.
    static let dwellSeconds: Double = 1.2

    nonisolated struct State: Sendable {
        var enabled: Bool
        /// On disk: a preload never starts a download.
        var isOnDisk: Bool
        /// That model is in memory already.
        var isLoaded: Bool
        var isLoading: Bool
        /// The tutor is answering: a switch would stack a second model.
        var isGenerating: Bool
        /// The drawing model is in memory or drawing.
        var picturesBusy: Bool
        /// Fits this device's live budget.
        var fitsBudget: Bool
        /// Apple Intelligence has nothing to load.
        var isSystemModel: Bool
        /// This session's launch allows loading ahead: not after a session that was killed on
        /// screen or mid load (`NavLaunchPlan.preloadsTutor`).
        var sessionAllows: Bool = true
    }

    static func shouldPreload(_ s: State) -> Bool {
        s.enabled && s.sessionAllows && s.isOnDisk && !s.isLoaded && !s.isLoading && !s.isGenerating
            && !s.picturesBusy && s.fitsBudget && !s.isSystemModel
    }
}
