//
//  NavFollowupsTests.swift
//  german-ai-flashcardsTests
//
//  The navigation follow-ups' pure parts (docs/NAVIGATION.md ▸ Follow-ups): the iPad sidebar's
//  sections (open question 1), the Meins pins' iCloud merge (open question 5) and the resume
//  points behind a room's Weiter (open question 8), and reopening the last screen with the
//  background tutor preload (open question 9).
//

import Foundation
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct NavSidebarSectionTests {
    @Test func everyTabSitsInASectionWithSettingsLast() {
        let sections = NavSidebarSection.sections(kinds: [.decks, .lieder])
        #expect(sections.map(\.section) == [.heute, .ueben, .ziele, .grammatik, .meins, .settings])
        #expect(sections.last?.places == [.settings])
        // Each of the five bar tabs exactly once, so none is left loose above the sections.
        let places = sections.flatMap(\.places)
        for tab in NavTab.barTabs {
            #expect(places.filter { $0 == tab }.count == 1)
        }
    }

    @Test func oneItemSectionsAndTheirChildren() {
        let sections = NavSidebarSection.sections(kinds: [.decks, .lieder])
        let byName = Dictionary(uniqueKeysWithValues: sections.map { ($0.section, $0.places) })
        #expect(byName[.heute] == [.heute])
        #expect(byName[.grammatik] == [.grammatik])
        #expect(byName[.ueben] == [.ueben] + NavRoom.skills.map { NavTab.room($0) })
        #expect(byName[.ziele] == [.room(.deutschkurs), .room(.beruf)])
        #expect(byName[.meins] == [.meins, .kind(.decks), .kind(.lieder)])
    }

    @Test func theMacLeavesSettingsOut() {
        let sections = NavSidebarSection.sections(kinds: [], includesSettings: false)
        #expect(!sections.contains { $0.section == .settings })
        #expect(sections.last?.section == .meins)
        #if os(macOS)
        #expect(MacRoomsSidebar.sections == [.heute, .ueben, .ziele, .grammatik, .meins])
        #expect(MacRoomsSidebar.places(.meins, kinds: [.decks]) == [.meins, .kind(.decks)])
        #endif
    }
}

@MainActor
@Suite struct MeinsPinsSyncTests {
    private let a = "lieder:A"
    private let b = "decks:B"
    private let c = "geschichten:C"

    private let spec = MeinsPinsSyncDocument().spec

    /// A device's payload, as `MeinsPinsSyncDocument.localRecords` writes it.
    private func payload(_ keys: [String], at pinnedAt: [String: Double] = [:], setAt: Double) -> SyncPayload {
        var pins: [String: SyncJSON] = [:]
        for key in keys { pins[key] = .object(["at": SyncJSON.number(pinnedAt[key] ?? 1)]) }
        var f = SyncFields()
        f.set("pins", json: .object(pins))
        f.set("order", keys)
        f.set("setAt", Date(timeIntervalSinceReferenceDate: setAt))
        return f.payload
    }

    /// What a device shows after applying the merged copy.
    private func resolved(_ merged: SyncPayload) -> [String] {
        let pinnedAt = (merged["pins"]?.objectValue ?? [:]).compactMapValues { $0["at"]?.doubleValue }
        return MeinsPins.resolve(order: merged.strings("order") ?? [], pinnedAt: pinnedAt)
    }

    @Test func pinsFromBothDevicesAreKept() {
        let ancestor = payload([a], at: [a: 5], setAt: 5)
        let local = payload([b, a], at: [a: 5, b: 10], setAt: 10)
        let remote = payload([c, a], at: [a: 5, c: 20], setAt: 20)
        let merged = SyncMerge.merge(ancestor: ancestor, local: local, remote: remote, spec: spec)
        // The union; the newest change's order (remote's), with the pin it doesn't know first.
        #expect(Set(resolved(merged)) == [a, b, c])
        #expect(resolved(merged) == [b, c, a])
        // Both sides land on the same list.
        let other = SyncMerge.merge(ancestor: ancestor, local: remote, remote: local, spec: spec)
        #expect(resolved(other) == resolved(merged))
    }

    @Test func anUnpinOnOneDeviceIsHonoured() {
        let ancestor = payload([a, b], at: [a: 5, b: 6], setAt: 6)
        let local = payload([a], at: [a: 5], setAt: 10)       // b unpinned here
        let remote = payload([a, b], at: [a: 5, b: 6], setAt: 6) // untouched there
        let merged = SyncMerge.merge(ancestor: ancestor, local: local, remote: remote, spec: spec)
        #expect(resolved(merged) == [a])
    }

    @Test func theNewestReorderWins() {
        let ancestor = payload([a, b, c], at: [a: 1, b: 2, c: 3], setAt: 3)
        let older = payload([b, a, c], at: [a: 1, b: 2, c: 3], setAt: 10)
        let newer = payload([c, b, a], at: [a: 1, b: 2, c: 3], setAt: 20)
        #expect(resolved(SyncMerge.merge(ancestor: ancestor, local: older, remote: newer, spec: spec)) == [c, b, a])
        #expect(resolved(SyncMerge.merge(ancestor: ancestor, local: newer, remote: older, spec: spec)) == [c, b, a])
    }

    @Test func firstSyncWithNoCommonCopyIsAUnion() {
        let local = payload([a], at: [a: 3], setAt: 3)
        let remote = payload([b], at: [b: 4], setAt: 4)
        let merged = SyncMerge.merge(ancestor: nil, local: local, remote: remote, spec: spec)
        #expect(resolved(merged) == [a, b])
    }

    @Test func resolveCapsAndDropsBadKeys() {
        let keys = (0..<14).map { "decks:\($0)" }
        let pinnedAt = Dictionary(uniqueKeysWithValues: keys.enumerated().map { ($1, Double($0)) })
        let list = MeinsPins.resolve(order: keys, pinnedAt: pinnedAt)
        #expect(list.count == MeinsPins.limit)
        #expect(list == Array(keys.prefix(MeinsPins.limit)))
        #expect(MeinsPins.resolve(order: ["nonsense"], pinnedAt: ["nonsense": 1, a: 2]) == [a])
        // An order entry that is no longer pinned is dropped; no duplicates.
        #expect(MeinsPins.resolve(order: [a, b, a], pinnedAt: [a: 1]) == [a])
    }

    @Test func metaKeepsPinDatesAndStampsTheChange() {
        let start = MeinsPins.meta(after: [a], previous: nil, now: Date(timeIntervalSinceReferenceDate: 100))
        #expect(start.pinnedAt == [a: 100])
        let later = MeinsPins.meta(after: [b, a], previous: start, now: Date(timeIntervalSinceReferenceDate: 200))
        #expect(later.pinnedAt == [a: 100, b: 200])
        #expect(later.setAt == 200)
        let unpinned = MeinsPins.meta(after: [b], previous: later, now: Date(timeIntervalSinceReferenceDate: 300))
        #expect(unpinned.pinnedAt == [b: 200])
        #expect(MeinsPins.Meta.decode(unpinned.encoded) == unpinned)
        // Pins from before sync: the oldest dates, so anything made since wins.
        #expect(MeinsPins.bootstrapMeta(for: [a, b]) == MeinsPins.Meta(setAt: 1, pinnedAt: [a: 1, b: 1]))
    }
}

@MainActor
@Suite struct ResumePointTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func fromAScrollViewsNumbers() {
        let point = ResumePoint.at(key: "lieder:A", offset: 500, contentHeight: 2_000, viewportHeight: 1_000, now: t0)
        #expect(point.offset == 500)
        #expect(point.fraction == 0.5)
        // Nothing to scroll: the top, never a division by zero.
        let short = ResumePoint.at(key: "lieder:A", offset: 0, contentHeight: 300, viewportHeight: 800, now: t0)
        #expect(short.fraction == 0)
        // Clamped into range.
        #expect(ResumePoint(key: "k", offset: -5, fraction: 1.4, updatedAt: t0).offset == 0)
        #expect(ResumePoint(key: "k", offset: -5, fraction: 1.4, updatedAt: t0).fraction == 1)
    }

    @Test func restoresTheSameOffsetOrTheSameShare() {
        let point = ResumePoint(key: "k", offset: 900, fraction: 0.5, updatedAt: t0)
        // Long enough: the very spot.
        #expect(point.fits(contentHeight: 2_651, viewportHeight: 675))
        #expect(point.restoreOffset(contentHeight: 2_651, viewportHeight: 675) == 900)
        // Shorter now (no pictures yet, another text size): the same share of what can scroll.
        #expect(!point.fits(contentHeight: 1_200, viewportHeight: 600))
        #expect(point.restoreOffset(contentHeight: 1_200, viewportHeight: 600) == 300)
        // Nothing to scroll.
        #expect(point.restoreOffset(contentHeight: 500, viewportHeight: 600) == 0)
    }

    @Test func captions() {
        #expect(ResumePoint(key: "k", offset: 10, fraction: 0, updatedAt: t0).caption().de == "am Anfang")
        #expect(ResumePoint(key: "k", offset: 900, fraction: 0.4, updatedAt: t0).caption().de == "bei 40 %")
        #expect(ResumePoint(key: "k", offset: 900, fraction: 0.4, updatedAt: t0).caption().en == "at 40%")
        #expect(ResumePoint(key: "k", offset: 900, fraction: 0.995, updatedAt: t0).caption().en == "at the end")
        #expect(ResumePoint(key: "k", offset: 900, fraction: 0.001, updatedAt: t0).caption().en == "at 1%")
        let card = ResumePoint(key: "k", offset: 0, fraction: 0, index: 11, updatedAt: t0)
        #expect(card.caption(unit: ("Karte", "card")).de == "Karte 12")
    }

    @Test func recordingReplacesAndCaps() {
        var points: [ResumePoint] = []
        for i in 0..<(ResumePoints.limit + 5) {
            points = ResumePoints.recording(ResumePoint(key: "lieder:\(i)", offset: 1, fraction: 0,
                                                        updatedAt: t0.addingTimeInterval(Double(i))), in: points)
        }
        #expect(points.count == ResumePoints.limit)
        #expect(points.first?.key == "lieder:\(ResumePoints.limit + 4)")
        points = ResumePoints.recording(ResumePoint(key: "lieder:44", offset: 77, fraction: 0.1, updatedAt: t0), in: points)
        #expect(points.filter { $0.key == "lieder:44" }.count == 1)
        #expect(ResumePoints.point(for: "lieder:44", in: points)?.offset == 77)
        #expect(ResumePoints.decode(ResumePoints.encode(points)) == points)
        #expect(ResumePoints.decode(nil).isEmpty)
    }

    @Test func weiterTakesTheNewestSpotOfTheRoomThatStillExists() {
        let points = [
            ResumePoint(key: "lieder:old", offset: 10, fraction: 0, updatedAt: t0),
            ResumePoint(key: "geschichten:gone", offset: 10, fraction: 0, updatedAt: t0.addingTimeInterval(30)),
            ResumePoint(key: "geschichten:story", offset: 10, fraction: 0, updatedAt: t0.addingTimeInterval(20)),
            ResumePoint(key: "texte:paper", offset: 10, fraction: 0, updatedAt: t0.addingTimeInterval(10)),
        ]
        let exists: (MeinsItemRef) -> Bool = { $0.id != "gone" }
        // Lesen: stories and texts; the newest is gone, so the next one.
        #expect(ResumePoints.weiter(kinds: [.geschichten, .texte], in: points, exists: exists)?.key == "geschichten:story")
        #expect(ResumePoints.weiter(kinds: [.lieder], in: points, exists: exists)?.key == "lieder:old")
        // A room nothing was left in: no Weiter spot (the room shows its newest thing instead).
        #expect(ResumePoints.weiter(kinds: [.schreibblaetter], in: points, exists: exists) == nil)
    }
}

@MainActor
@Suite struct NavRestoreTests {
    private let story = NavRestoreStep.item(MeinsItemRef(kind: .geschichten, id: "S"))
    private let song = NavRestoreStep.item(MeinsItemRef(kind: .lieder, id: "L"))

    @Test func stepsRoundTripTheirRawValues() {
        let steps: [NavRestoreStep] = [.room(.hoeren), .feature("diktat"), .kind(.lieder), story]
        for step in steps {
            #expect(NavRestoreStep(rawValue: step.rawValue) == step)
        }
        #expect(story.rawValue == "item:geschichten:S")
        #expect(NavRestoreStep(rawValue: "room:nowhere") == nil)
        #expect(NavRestoreStep(rawValue: "feature:") == nil)
        #expect(NavRestoreStep(rawValue: "item:nokind:1") == nil)
        #expect(NavRestoreStep(rawValue: "garbage") == nil)
        let stored: [String: [NavRestoreStep]] = ["ueben": steps]
        #expect(NavRestore.decode(NavRestore.encode(stored)) == stored)
        #expect(NavRestore.decode(nil).isEmpty)
    }

    @Test func theTrailFollowsPushesAndPops() {
        var trail: [NavRestoreStep] = []
        trail = NavRestore.trail(trail, appearing: .room(.lesen), on: .ueben)
        trail = NavRestore.trail(trail, appearing: .feature("geschichten"), on: .ueben)
        trail = NavRestore.trail(trail, appearing: story, on: .ueben)
        #expect(trail == [.room(.lesen), .feature("geschichten"), story])
        // Back to the list, then another thing.
        trail = NavRestore.trail(trail, appearing: .feature("geschichten"), on: .ueben)
        #expect(trail == [.room(.lesen), .feature("geschichten")])
        trail = NavRestore.trail(trail, appearing: song, on: .ueben)
        #expect(trail == [.room(.lesen), .feature("geschichten"), song])
        // A room chosen in the iPad sidebar is its own tab's root, not a push.
        #expect(NavRestore.trail([story], appearing: .room(.hoeren), on: .room(.hoeren)).isEmpty)
        #expect(NavRestore.trail([], appearing: .kind(.lieder), on: .kind(.lieder)).isEmpty)
        // Deep trails keep their top.
        var deep: [NavRestoreStep] = []
        for i in 0..<9 { deep = NavRestore.trail(deep, appearing: .feature("f\(i)"), on: .ueben) }
        #expect(deep.count == NavRestore.maxDepth)
        #expect(deep.last == .feature("f8"))
    }

    @Test func aGoneThingCutsTheTrailThere() {
        let trail: [NavRestoreStep] = [.room(.lesen), .feature("geschichten"), story]
        #expect(NavRestore.restorable(trail) { _ in true } == trail)
        // The story was deleted (maybe on another device): the list it came from.
        #expect(NavRestore.restorable(trail) { $0 != story } == [.room(.lesen), .feature("geschichten")])
        // A feature this build doesn't have: the room.
        #expect(NavRestore.restorable(trail) { $0 != .feature("geschichten") } == [.room(.lesen)])
        // Nothing left: the tab's root.
        #expect(NavRestore.restorable([story]) { _ in false }.isEmpty)
    }

    @Test func noRestoreRightAfterOneThatDidNotSettle() {
        #expect(NavRestore.shouldRestore(enabled: true, lastRestoreUnsettled: false))
        #expect(!NavRestore.shouldRestore(enabled: true, lastRestoreUnsettled: true))
        #expect(!NavRestore.shouldRestore(enabled: false, lastRestoreUnsettled: false))
    }

    @Test func theRootUnderARestoredPathDoesNotEmptyIt() {
        var tracker = NavTrailTracker()
        let restored: [NavRestoreStep] = [.room(.lesen), story]
        tracker.beginRestore(restored, on: .ueben)
        // The root appears once under the pushed screens: ignored.
        let changed = tracker.appeared(nil, on: .ueben)
        #expect(!changed)
        #expect(tracker.trail(for: .ueben) == restored)
        // The restored top shows: the trail is the restored one.
        tracker.appeared(story, on: .ueben)
        #expect(tracker.trail(for: .ueben) == restored)
        // From then on as usual: back to the room, back to the root.
        tracker.appeared(.room(.lesen), on: .ueben)
        #expect(tracker.trail(for: .ueben) == [.room(.lesen)])
        tracker.appeared(nil, on: .ueben)
        #expect(tracker.trail(for: .ueben).isEmpty)
        // Other tabs are their own.
        tracker.appeared(song, on: .heute)
        #expect(tracker.trail(for: .heute) == [song])
        #expect(tracker.trail(for: .ueben).isEmpty)
    }

    @Test func tutorPreloadOnlyWhenItIsSafe() {
        let ready = TutorPreloadRule.State(enabled: true, isOnDisk: true, isLoaded: false, isLoading: false,
                                           isGenerating: false, picturesBusy: false, fitsBudget: true,
                                           isSystemModel: false)
        #expect(TutorPreloadRule.shouldPreload(ready))
        var s = ready; s.enabled = false
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.isOnDisk = false          // never a background download
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.isLoaded = true
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.isLoading = true
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.isGenerating = true       // one heavy resident (docs/MEMORY.md)
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.picturesBusy = true
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.fitsBudget = false
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.isSystemModel = true
        #expect(!TutorPreloadRule.shouldPreload(s))
        s = ready; s.sessionAllows = false     // after a kill on screen / mid load
        #expect(!TutorPreloadRule.shouldPreload(s))
    }

    // MARK: Launch plan after a bad end (CRASHES-2026-12.md ▸ C)

    @Test func aCleanEndRestoresTheTrailAndPreloads() {
        let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: .clean)
        #expect(plan == NavLaunchPlan(screens: .lastTrail, dropsTrail: false, preloadsTutor: true))
    }

    @Test func aKillWhileInUseOpensTheTabRootWithoutPreload() {
        // A memory kill on a tutor screen, minutes after the 8-s guard settled.
        let previous = PreviousSessionEnd(closedWhileInUse: true, interruptedLoad: false)
        let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: previous)
        #expect(plan == NavLaunchPlan(screens: .tabRoot, dropsTrail: true, preloadsTutor: false))
    }

    @Test func anInterruptedLoadOpensTheTabRootWithoutPreload() {
        let previous = PreviousSessionEnd(closedWhileInUse: false, interruptedLoad: true)
        let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: previous)
        #expect(plan.screens == .tabRoot)
        #expect(plan.dropsTrail)
        #expect(!plan.preloadsTutor)
        let both = PreviousSessionEnd(closedWhileInUse: true, interruptedLoad: true)
        #expect(NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: both).screens == .tabRoot)
    }

    @Test func theEightSecondGuardStillWorksAfterACleanEnd() {
        let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: true, previous: .clean)
        #expect(plan == NavLaunchPlan(screens: .tabRoot, dropsTrail: true, preloadsTutor: true))
    }

    @Test func switchedOffKeepsTheTrailAndStillSkipsPreloadAfterAKill() {
        // Off: never a deep restore, the trail kept for when it's switched back on.
        #expect(NavRestore.launchPlan(enabled: false, lastRestoreUnsettled: false, previous: .clean)
                == NavLaunchPlan(screens: .tabRoot, dropsTrail: false, preloadsTutor: true))
        // The preload decision doesn't depend on the restore switch.
        let killed = PreviousSessionEnd(closedWhileInUse: true, interruptedLoad: false)
        #expect(!NavRestore.launchPlan(enabled: false, lastRestoreUnsettled: false, previous: killed).preloadsTutor)
    }

    @Test func oneBadEndCostsOneLaunch() {
        // The launch after the kill opened the root and ended cleanly: the next one restores.
        let killed = PreviousSessionEnd(closedWhileInUse: true, interruptedLoad: false)
        #expect(NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: killed).screens == .tabRoot)
        #expect(NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: .clean).screens == .lastTrail)
    }
}

// MARK: - Background work (CRASHES-2026-12.md ▸ A)

/// Records begin/end; `expire()` plays the system's time running out.
nonisolated private final class FakeBackgroundTasks: BackgroundTaskScheduling, @unchecked Sendable {
    private let lock = NSLock()
    private var nextID = 1
    private(set) var begun: [Int] = []
    private(set) var ended: [Int] = []
    private var expirations: [Int: @Sendable () -> Void] = [:]
    var available = true

    func begin(name: String, onExpire: @escaping @Sendable () -> Void) -> Int? {
        lock.lock(); defer { lock.unlock() }
        guard available else { return nil }
        let id = nextID
        nextID += 1
        begun.append(id)
        expirations[id] = onExpire
        return id
    }

    func end(_ id: Int) {
        lock.lock(); defer { lock.unlock() }
        ended.append(id)
    }

    func expire(_ id: Int) {
        lock.lock()
        let handler = expirations[id]
        lock.unlock()
        handler?()
    }
}

@MainActor
struct BackgroundWorkTests {
    @Test func beginAndEndArePaired() {
        let fake = FakeBackgroundTasks()
        let token = BackgroundWork.begin("save", scheduler: fake)
        #expect(fake.begun == [1])
        #expect(fake.ended.isEmpty)
        token.end()
        #expect(fake.ended == [1])
        // A second end is a no-op.
        token.end()
        #expect(fake.ended == [1])
    }

    @Test func expiryEndsTheTaskOnceEvenIfTheWorkEndsLater() {
        let fake = FakeBackgroundTasks()
        let token = BackgroundWork.begin("download.commit", scheduler: fake)
        fake.expire(1)
        #expect(fake.ended == [1])
        #expect(token.isEnded)
        token.end()                       // the work finishing afterwards
        #expect(fake.ended == [1])
    }

    @Test func noSchedulerOrNoTimeIsANoOp() {
        // The Mac (and unit tests): no scheduler installed.
        let none = BackgroundWork.begin("save", scheduler: nil)
        none.end()
        #expect(none.isEnded)
        // iOS with no background time left: nothing to end.
        let fake = FakeBackgroundTasks()
        fake.available = false
        let token = BackgroundWork.begin("save", scheduler: fake)
        token.end()
        #expect(fake.begun.isEmpty)
        #expect(fake.ended.isEmpty)
    }

    @Test func overlappingTasksEndTheirOwnIDs() {
        let fake = FakeBackgroundTasks()
        let outer = BackgroundWork.begin("app.background", scheduler: fake)
        let inner = BackgroundWork.begin("sync.resignActive", scheduler: fake)
        inner.end()
        outer.end()
        #expect(fake.begun == [1, 2])
        #expect(fake.ended == [2, 1])
    }
}
