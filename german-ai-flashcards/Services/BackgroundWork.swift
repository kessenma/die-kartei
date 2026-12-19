//
//  BackgroundWork.swift
//  german-ai-flashcards
//
//  Background time for work that holds a file lock (docs/research/CRASHES-2026-12.md ▸ Group A).
//  iOS kills a suspended app that still holds a file or SQLite lock (`0xdead10cc`, seen once on
//  Kyle's iPad). Work that writes the store or the model cache while the app leaves the
//  foreground asks for background time first, so it finishes and lets go of the lock before the
//  app is suspended: the save + sync push on going to the background, the practice reminders'
//  refresh, and the model downloader's file-locked commit.
//
//  A no-op on the Mac (no suspension) and wherever no scheduler is installed (unit tests).
//

import Foundation
#if os(iOS)
import UIKit
#endif

/// Begin/end of one background task; a fake proves the pairing in tests.
nonisolated protocol BackgroundTaskScheduling: AnyObject, Sendable {
    /// Starts a task; nil when no background time is available. `onExpire` runs when the
    /// system's time is up (the task must end then).
    func begin(name: String, onExpire: @escaping @Sendable () -> Void) -> Int?
    func end(_ id: Int)
}

nonisolated enum BackgroundWork {
    /// Set once at launch on iOS (`install()`); nil elsewhere, which makes every call a no-op.
    nonisolated(unsafe) private(set) static var scheduler: (any BackgroundTaskScheduling)?

    /// iOS: hand the UIKit scheduler over. Call once at launch, on the main actor.
    @MainActor
    static func install() {
        #if os(iOS)
        if scheduler == nil { scheduler = UIKitBackgroundTasks(app: UIApplication.shared) }
        #endif
    }

    /// Starts a background task; `end()` the token when the work is done (it also ends by
    /// itself when the system's time runs out). Safe from any thread or actor.
    static func begin(_ name: String, scheduler: (any BackgroundTaskScheduling)? = BackgroundWork.scheduler) -> Token {
        let token = Token(scheduler: scheduler)
        token.start(name: name)
        return token
    }

    /// Runs synchronous work inside a background task.
    static func run<T>(_ name: String, _ work: () throws -> T) rethrows -> T {
        let token = begin(name)
        defer { token.end() }
        return try work()
    }

    /// One background task: ends exactly once, by `end()` or by expiry, whichever comes first.
    final class Token: @unchecked Sendable {
        private let scheduler: (any BackgroundTaskScheduling)?
        private let lock = NSLock()
        private var id: Int?
        private var ended = false

        init(scheduler: (any BackgroundTaskScheduling)?) {
            self.scheduler = scheduler
        }

        fileprivate func start(name: String) {
            guard let scheduler else { return }
            let begun = scheduler.begin(name: name) { [weak self] in self?.end() }
            lock.lock()
            if ended {
                // Expired (or ended) before `begin` even returned: give it straight back.
                lock.unlock()
                if let begun { scheduler.end(begun) }
                return
            }
            id = begun
            lock.unlock()
        }

        func end() {
            lock.lock()
            guard !ended else { lock.unlock(); return }
            ended = true
            let current = id
            id = nil
            lock.unlock()
            if let current { scheduler?.end(current) }
        }

        var isEnded: Bool {
            lock.lock(); defer { lock.unlock() }
            return ended
        }
    }
}

#if os(iOS)
/// UIKit's background tasks. `beginBackgroundTask`/`endBackgroundTask` are thread-safe
/// (nonisolated); only `UIApplication.shared` needs the main actor, so it is captured at launch.
nonisolated private final class UIKitBackgroundTasks: BackgroundTaskScheduling, @unchecked Sendable {
    private let app: UIApplication

    init(app: UIApplication) {
        self.app = app
    }

    func begin(name: String, onExpire: @escaping @Sendable () -> Void) -> Int? {
        let id = app.beginBackgroundTask(withName: name) { onExpire() }
        return id == .invalid ? nil : id.rawValue
    }

    func end(_ id: Int) {
        app.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: id))
    }
}
#endif
