//
//  LaunchSession.swift
//  german-ai-flashcards
//
//  How the last session ended, read once per launch, before anything acts on it
//  (docs/research/CRASHES-2026-12.md ▸ C, docs/NAVIGATION.md ▸ Follow-ups). The memory log's
//  session marker (`MemoryDiagnostics.beginSession`) and the in-flight load flag
//  (`MLXGenerationService.takeInterruptedLoad`) are both read-once: the first reader turns them
//  into this launch's facts. ContentView's launch task and the rooms shell's restore both call
//  `start()`; whichever comes first runs it, so the restore never reads the diagnostics before
//  they're set (SwiftUI gives no order between the shell's `onAppear` and ContentView's `.task`).
//

import Foundation

@MainActor
enum LaunchSession {
    private static var started = false
    private(set) static var previous: PreviousSessionEnd = .clean
    /// The tutor whose load the app died in last time.
    private(set) static var interruptedLoad: MLXModel?

    /// Read the last session's end and open this one's marker. Idempotent.
    static func start() {
        guard !started else { return }
        started = true
        // Was the last session closed by iOS, a crash, or the app switcher? The marker it left
        // behind says, and lands in the memory log (Settings ▸ Speicher) with the last reading
        // and the screen that was open.
        MemoryDiagnostics.beginSession()
        // A load still marked in-flight means the app went away mid-load last time — on a
        // device that's tight for the model, that's iOS reclaiming it. Say so once.
        interruptedLoad = MLXGenerationService.takeInterruptedLoad()
        if let interruptedLoad {
            MemoryPressureMonitor.shared.noteInterruptedLoad(of: interruptedLoad)
        }
        var closedInUse = MemoryDiagnostics.previousSessionClosedInUse
        #if DEBUG
        // `-nav.debugClosedInUse 1`: act as if the last session was killed on screen.
        if UserDefaults.standard.bool(forKey: "nav.debugClosedInUse") { closedInUse = true }
        #endif
        previous = PreviousSessionEnd(closedWhileInUse: closedInUse, interruptedLoad: interruptedLoad != nil)
        #if DEBUG
        print("[launch] previous session: closed in use \(previous.closedWhileInUse), interrupted load \(interruptedLoad?.rawValue ?? "none")")
        #endif
    }

    /// May screens load their tutor ahead this session? Not after a session that was killed on
    /// screen or mid load (`NavRestore.launchPlan`).
    static var preloadsTutor: Bool {
        start()
        return NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: previous).preloadsTutor
    }
}
