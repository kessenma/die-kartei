# Die Kartei: crash research, Dec 2026

Read-only research, 2026-12-19. Window: about 6 weeks (Nov 7 to Dec 19). No app builds were made.
Raw logs: `(kept out of the repo; scratch on the Mac mini)` (tester email redacted).
Code references are to `~/ws/die-kartei` **main @ 20829f1e** unless a branch is named.

## TL;DR

- **Only one real crash log from Kyle's devices could be reached.** It's a TestFlight crash
  submission from the iPad (1.7 (2), Nov 16): `0xdead10cc`, meaning iOS killed the app while it was
  suspended because it was still holding a file or SQLite lock. It is not a code crash and not a
  memory kill.
- **Memory kills (jetsam) couldn't be checked from here.** JetsamEvent reports stay on the device.
  No iPhone or iPad is paired with this Mac, and nothing is synced to
  `~/Library/Logs/CrashReporter/MobileDevice`. The app keeps its own crash and memory log
  (Settings ▸ Speicher). Kyle's iPad is the 8 GB class, where E4B alone takes up nearly the whole
  budget (docs/MEMORY.md), so jetsam is the most likely explanation for "it crashed on me a bit".
  This is a likely cause, not something these logs prove.
- **Android:** no crash, ANR or native-crash records for `com.kessenma.diekartei` on the Pixel. It
  has 4 background SIGKILLs (system process kills, not crashes).
- **Mac:** one crash in DiagnosticReports. It came from another agent's **simulator** run of branch
  `ai-verstanden` / `on-device-ai`. It's a dev-only problem, not Kyle's.
- **For "reopen where you left off" (nav-followups):** the biggest risk is a crash loop. Restoring a
  screen that auto-loads the tutor right after a memory kill sends the app back into the same
  kill. The app already has the signals needed to prevent this (see Group C).

## Status (fixes)

| Group | Status | Where |
|---|---|---|
| A · `0xdead10cc` | **Fixed on `nav-followups`** (needs a device check) | `BackgroundWork` around the background save + sync push, the reminders refresh and the downloader's commits |
| B · jetsam | Open: needs Kyle's Speicher export or a paired device | — |
| C · restore + preload loop | **Fixed on `nav-followups`** (checked on the sim with `simctl terminate`) | `NavRestore.launchPlan` + `LaunchSession` |
| D · mic-less sim abort | **Fixed on `nav-followups`** (main's `start(onFinal:)`; the ai-verstanden `start(recordingTo:)` path is on that branch) | `SpeechRecognitionService` |
| E · Android background kills | No fix needed | — |

Details: docs/NAVIGATION.md ▸ Crash fixes (nav-followups).

## Crashes found, per source

| Source | Reached? | Die Kartei crashes (6 wk) | Notes |
|---|---|---|---|
| App Store Connect: TestFlight crash submissions (`asc testflight crashes list/log`) | yes | **1** | iPad16,6, iPadOS 26.7.2, 1.7 (2), 2026-11-16 13:16 ET. Tester comment: "Test" |
| App Store Connect: TestFlight screenshot feedback | yes | 0 | |
| App Store Connect: diagnostic signatures (`asc performance diagnostics list`), 24 recent builds | yes | 0 | The endpoint only exists for App Store builds (1.6 (17) iOS, 1.6 (19) Mac). Both have 0 signatures; TestFlight builds return "resource does not exist" |
| App Store Connect: perf/power metrics (`asc performance metrics list`) | yes | n/a | Empty (too few App Store users sharing analytics) |
| App Store Connect: analytics "App Crashes" reports | no request exists | n/a | Creating one is a write (`asc analytics request --access-type ONGOING`), so it wasn't done |
| Mac `~/Library/Logs/DiagnosticReports` | yes | **1** (simulator, dev) | The folder only goes back to Dec 13 (pruned). No Mac TestFlight app crashes in it |
| `~/Library/Logs/CrashReporter/MobileDevice` (Finder-synced iPhone/iPad) | **missing** | n/a | The folder doesn't exist: no device has been synced to this Mac |
| `xcrun devicectl list devices` (pull crash/Jetsam logs from a paired device) | **no physical device** | n/a | Only simulators are listed |
| Android Pixel 9a (`64141JEBF06808`): `logcat -b crash`, dropbox `data_app_crash` / `data_app_native_crash` / `data_app_anr` / tombstones | yes (locked, adb works) | **0** | The dropbox has 0 entries in total. The 2 tombstones are `llama-completion` (a CLI probe) and `com.fajremr`, neither of them Die Kartei |
| Android `dumpsys activity exit-info com.kessenma.diekartei` | yes | 0 crashes / 4 kills | Dec 9, 12, 15, 18, each around 09:00: `SIGNALED status=9`, importance 230 (perceptible, i.e. background), state empty. The other 12 exits are installs/permission changes |
| Repo history (`git log --grep=crash`) | yes | n/a | Android List duplicate-key crashes, fixed Dec 6 (a96baaf3, aff8028b, 7869ecee); empty-ForEach Picker crash, fixed in the songs work; CKSyncEngine launch crash, fixed Sep 24 (7ce43bde) |

Symbolication: the TestFlight log came back from Apple already symbolicated. Its only app frame is
`main` (german_ai_flashcardsApp.swift), and every thread was idle at the moment of the kill, so a
dSYM adds nothing. The simulator .ips came from a Debug build and has full symbols.

---

## Group A: `0xdead10cc`, killed while suspended holding a file lock (iPad, TestFlight)

**Evidence.** `raw/tf_crash_2026-11-16_ipad_1.7-2.crash`
- 1.7 (2) on iPad16,6 (iPad Pro, 256 GB, which is the 8 GB RAM model), iPadOS 26.7.2 (23H128).
- Launched 12:46, killed 13:16. It was the first day of build 1.7 (2), uploaded 11:51 ET.
- `EXC_CRASH (SIGKILL)`, `Termination Reason: RUNNINGBOARD 0xdead10cc`, triggered by thread 0,
  which was idle in `UIApplicationMain`.
- No app frames on any thread. Two ANE service threads were running (a Core ML model had been
  loaded) and caulk audio workers (an audio engine or TTS had been used). There is a CFNetwork
  thread. No thread was inside SQLite, file I/O or MLX at the moment of the kill.

**What it means.** iOS suspended the app and found it still holding a file lock (flock/fcntl,
typically SQLite), so RunningBoard killed it. To Kyle this looks like "the app restarted when I came
back to it". The lock owner isn't named in the log. Its threads had already parked, which means the
lock was left held, not mid-write.

**Likely cause: lock-holding work starts at backgrounding, and the app never asks for background
time.** `beginBackgroundTask` appears nowhere in the iOS target (grep). Three code paths take locks
at or after `.background`:

1. `german-ai-flashcards/App/german_ai_flashcardsApp.swift:202-224`, the `scenePhase == .background`
   handler, runs three things in a row:
   - `SyncManager.shared.appWillResignActive()` (`Services/Sync/SyncManager.swift:164`): a
     synchronous `mainContext.save()` (a SwiftData SQLite write plus WAL) followed by
     `coordinator?.pushLocalChanges()` (the CKSyncEngine state write).
   - `PracticeReminderService.refresh(context:)`, launched in an unstructured `Task` that does its
     SwiftData fetch/save after the scene has already gone to the background.
   - `mlxService.releaseMemory(.background)`.

   Any of these can still hold the store's lock when the suspension check runs.
2. `Services/ResumableModelDownloader.swift:139`, `:170`: `HubCache.storeFile`. swift-huggingface
   wraps the blob copy in `FileLock` (`flock(2)` on `<cache>/.locks/…lock`). Line 731,
   `append(temporaryFile:)`, streams a finished background-URLSession segment into the partial file.
   Both run when the background URLSession wakes the app or when the app leaves mid-download, also
   without a background task. On the first day of a new build, a model download or update is
   plausible.
3. The keyboard extension doesn't share a container (there's no app group entitlement), so it isn't
   involved.

**Proposed fix (specific).**
- Add one helper, for example `BackgroundWork.run(_ name: String, _ work: @escaping () async -> Void)`.
  It calls `UIApplication.shared.beginBackgroundTask(withName:expirationHandler:)`, runs `work`, then
  ends the task (the expiration handler also ends it). Make it a no-op on macOS and Android.
- In the `.background` branch of `german_ai_flashcardsApp.swift`, put `appWillResignActive()`, the
  `PracticeReminderService.refresh` Task and `releaseMemory` inside one `BackgroundWork.run`, and
  `await` the reminder refresh inside it instead of fire-and-forget.
- In `ResumableModelDownloader`, wrap `fetchFile`'s commit (`append` + `cache.storeFile` +
  `removeItem`) and `BackgroundModelDownloadSession`'s delegate-side `append` in `BackgroundWork.run`,
  so the flock is always released before the app suspends.
- Optional extra safety: in `SyncManager.appWillResignActive`, skip `save()` when
  `!mainContext.hasChanges`, which shortens the lock window.

**How to verify.**
- On the iPad, start a model download (or edit a deck so a save is pending), press Home right away
  and lock the screen for a minute, then reopen. It should resume, not cold-launch. Settings ▸ Speicher
  should show no "Closed in the background" row for that session.
- On TestFlight, look for no new `0xdead10cc` submissions:
  `asc testflight crashes list --app 6770390331`.
- Unit test: a fake `BackgroundTaskScheduling` protocol proves begin and end are paired, including
  on expiration.

**Touches restore-last-screen or model loading?** Model loading indirectly: the downloader commit
path. Not the restore code. `nav-redesign` did **not** change any of these files.

**Fixed on `nav-followups`.** `Services/BackgroundWork.swift` (`begin(name) → Token`, `run`; the
token ends once, by `end()` or the expiration handler; no-op on the Mac and in tests) around: the
`.background` scene phase (memory release, `SyncManager.appWillResignActive`, and the reminders'
refresh, now awaited inside the task), `appWillResignActive` itself (save skipped when
`!hasChanges`), `PracticeReminderService.refresh`, the downloader's two `cache.storeFile` commits
and `BackgroundModelDownloadSession.append(temporaryFile:)`. Tests: `BackgroundWorkTests` with a
fake scheduler (pairing, expiry, no-op, overlap). The device check above is still owed.

---

## Group B: memory kills (jetsam) with the on-device tutor loaded (likely; not in the reachable logs)

**Evidence that exists.**
- No JetsamEvent report could be reached (no paired device, no Finder sync).
- TestFlight crash submissions never include jetsam kills.
- `docs/MEMORY.md` puts the 8 GB iPad's budget at about 4.5 to 5.5 GB, against E4B's 4.33 GB
  ordinary peak (4.99 GB with a long context). It says: *"Every crash seen there was the app briefly
  holding two heavy things … or a leak."*
- Kyle's iPad (iPad16,6, 256 GB) is that 8 GB class.
- Android also shows the tutor's weight: RSS of 2.7 GB on Dec 6 with the model loaded.

**Where the kills will be recorded.** The app already writes them on the device:
- `MemoryDiagnostics.beginSession()` (`Services/MemoryDiagnostics.swift:230`) logs "Closed while
  in use" with the last screen context and memory breakdown.
- `MLXGenerationService.takeInterruptedLoad()` (`Services/MLXGenerationService.swift:542`) flags a
  load that the app died during.
- `MetricKitSubscriber` files `systemExitCounts` (foreground memory-limit exits) and crash
  diagnostics.

All of this goes to `Application Support/Diagnostics/memory-events.json`, shown in Settings ▸
Speicher.

**Likely causes, in order (from MEMORY.md and the code).**
1. E4B on the 8 GB iPad plus anything else heavy: the drawing model, decoded story pictures, a
   second tutor during a switch.
2. "Use it anyway" (`MemorySaver.allowsOversizedModels`) lets a model that's over budget load.
3. A model still resident when the app goes to the background on a device with headroom:
   `releaseMemory(.background)` only sheds the model when `isOverBudget || hasSlimHeadroom`, and
   never while `activeGenerations > 0` (`MLXGenerationService.swift:638-648`). The suspended app is
   then the first jetsam candidate.

**Proposed fixes.**
- First get the data: Kyle taps **Settings ▸ Speicher ▸ Share** on the iPad and the iPhone (a JSON
  of crash rows plus memory, no card content). Or he pairs the devices with this Mac
  (`xcrun devicectl list devices` showing them), so
  `xcrun devicectl device copy from --device <id> --domain-type systemCrashLogs …` can pull
  `JetsamEvent-*.ips` and `Die Kartei-*.ips`. On-device fallback: Settings ▸ Privacy & Security ▸
  Analytics & Improvements ▸ Analytics Data ▸ `JetsamEvent-…` / `Die Kartei-…`, shared by AirDrop.
- Gate E4B by measured budget, which is still deferred in MEMORY.md: offer E4B on 8 GB iPads only
  when `MemoryBudget.totalMB - E4B.measuredPeakMB >= ~600`, otherwise default to the smaller tutor.
- If Speicher shows foreground kills in a given screen context, apply the
  one-heavy-resident rule to that screen.

**How to verify.** In Speicher, no "Closed while in use" rows over a week of normal use on the
iPad, and MetricKit's foreground memory-limit exit count at 0.

**Touches restore-last-screen or model loading?** Yes, both. See Group C.

---

## Group C: crash-loop risk for "reopen where you left off" + background model load (predicted)

Not a crash in the logs, but the open question this research was asked for. Kyle (NAVIGATION.md
open question 9): *"if you're on a page that needs a model it loads the model in the background …
I've had the app crash on me a bit, so it would be nice to have it open where I left off."*

**Risk.** If the last session ended in a memory kill on a tutor screen, then restoring that screen
and auto-loading the tutor at launch reproduces the same peak, often faster: cold launch plus load
plus the screen's pictures. The result is a launch-crash loop the learner can't get out of.
`nav-followups` currently has only the tab remembered (`@AppStorage("nav.selectedTab")`, from
nav-redesign). It has no deep-screen restore or launch-time model load yet (uncommitted diff:
ContentView label refresh, sidebar sections).

**Proposed fix (for the nav-followups agent).**
- In `MemoryDiagnostics.beginSession()`, before overwriting the marker, keep what the previous
  session left: `static private(set) var previousSessionEnd: (crashedInUse: Bool, context: String?)`,
  set from `previous.appState == "active" && !previous.endedCleanly && !versionChanged`.
- Restore rule (pure, testable, in `NavigationModel.swift`):
  `restoreTarget(saved:, crashedInUse:, interruptedLoad:)`. Restore the saved deep screen only when
  `!crashedInUse && interruptedLoad == nil`. Otherwise open the saved **tab's root** (the room) and
  show the existing interrupted-load note
  (`MemoryPressureMonitor.noteInterruptedLoad`). This also follows Kyle's "where I left off" wish.
- Background model load on a restored screen: start it only when the restore was clean, through
  `loadModel`, which already refuses an over-budget model. Never on the launch in which
  `takeInterruptedLoad()` returned a model.
- Order: `beginSession()` and `takeInterruptedLoad()` already run in ContentView's launch `.task`
  (`App/ContentView.swift:949-955`). The restore must read their results **after** that point, so
  don't restore in `init` / `@State` defaults.
- Tests: the restore-rule table (clean → deep screen; crashedInUse → room root; interruptedLoad →
  room root plus note; version changed → deep screen).

**How to verify.** On a device, open a tutor screen with E4B, force a kill (Xcode ▸ Debug ▸ Simulate
Memory Warning won't kill; use `kill -9` via `xcrun devicectl device process signal` on the
paired device, with the marker's appState "active"). The relaunch should land on the room root
and show the note, and the second relaunch should restore normally.

**Files.** `Services/MemoryDiagnostics.swift`, `Features/Navigation/NavigationModel.swift`,
`App/ContentView.swift`, `App/RoomsShell.swift` (added by nav-redesign),
`Services/MLXGenerationService.swift` (unchanged).

**Fixed on `nav-followups`.** The rule is `NavRestore.launchPlan(enabled:lastRestoreUnsettled:previous:)`
in the core's `NavRestore.swift` (beside the 8-s guard it extends), with `PreviousSessionEnd`
(`closedWhileInUse`, `interruptedLoad`) and `NavLaunchPlan` (trail or tab root, drop the trail,
preload this session). After a bad end: the tab's root once, no preload for the session
(`TutorPreloadRule.State.sessionAllows`), the interrupted-load note as before.
`MemoryDiagnostics.previousSessionClosedInUse` is set in `beginSession()` (appState "active", not
ended cleanly, version unchanged). `LaunchSession.start()` runs `beginSession()` +
`takeInterruptedLoad()` once per process, called by ContentView's launch task, the shell's restore
and the preload, so the restore never reads them before they're set. Tests: the rule table in
`NavFollowupsTests` and the core's `NavLaunchPlanTests`. Sim check: a story restored after a
normal end; after `simctl terminate` in front, Üben's root with `preload false`; the launch after
restores again.

---

## Group D: simulator-only, AVAudioEngine input RPC timeout (dev artifact)

**Evidence.** `raw/mac_sim_DieKartei-2026-12-19-154254.ips`, 2026-12-19 15:42, simulator
`EE135918…` on this Mac (macOS 27.2.1), Debug build. `EXC_CRASH SIGABRT`:
`AURemoteIO::Initialize` → `_ReportRPCTimeout` → `abort`, from
`-[AVAudioEngine inputNode]` ← `SpeechRecognitionService.start(recordingTo:onFinal:)`
(SpeechRecognitionService.swift:131 on branch **ai-verstanden** / **on-device-ai**, not main) ←
`ReadAloudStepView.startRecording()` :385 ← `toggle()` :370.

**Cause.** The headless Mac has no audio input. CoreAudio's remote IO timed out and aborted inside
the system framework. That path doesn't exist on main (main's `start(onFinal:)` touches
`inputNode` at :134, with the same exposure only on a mic-less simulator).

**Fix (optional, cheap).** In the debug paths that drive recording on the simulator, skip
`audioEngine.inputNode` when `AVAudioSession.sharedInstance().isInputAvailable == false`. Set
`availability = .unavailable("No microphone")` and return before touching the engine. This also
helps a real device with no input route. **Verify:** run the Verstanden read-aloud debug arg on a
simulator; it should show the unavailable state, not abort.

**Touches restore or model loading?** No. nav-redesign didn't change it.

**Fixed on `nav-followups`** (main's `start(onFinal:)`): `isInputAvailable` checked after the
session is activated and before `inputNode`; `teardownAudio` touches `inputNode` only after a tap
was installed (`cancel()` runs on every screen exit). The `start(recordingTo:onFinal:)` path on
ai-verstanden / on-device-ai needs the same guard when that branch lands.

---

## Group E: Android background kills (not crashes)

**Evidence.** `raw/android_exit_info.txt`: 4 exits, each `reason=2 SIGNALED status=9`, importance
230, state empty, at about 09:00 on Dec 9, 12, 15 and 18. No `CRASH`, `CRASH_NATIVE`, `ANR` or
`LOW_MEMORY` exits in the 16 entries kept. The dropbox and the crash buffer are empty.

**Reading.** The system killed a background process (probably after a WorkManager job: the manifest
declares foreground-service types `dataSync` / `specialUse`, plus `SystemJobService`). The learner
doesn't see it as a crash. **No fix needed.** To confirm the trigger, run
`adb logcat -b events | grep am_kill` around 09:00 on the next 3-day tick.

The real Android crashes were Compose duplicate List keys (songs, job ads, Nacherzählen) and the
empty-ForEach Picker. They were found by device testing and fixed on Dec 6, and none recur in the
exit history since then.

---

## Branch check: did nav-redesign change the crash code?

`git diff main nav-redesign` (29 commits ahead):
- No changes in `german_ai_flashcardsApp.swift`, `SyncManager.swift`, `ResumableModelDownloader.swift`,
  `MemoryDiagnostics.swift`, `MLXGenerationService.swift` or `SpeechRecognitionService.swift`.
- `ContentView.swift` changed by +41/-1: the rooms shell, `nav.selectedTab` and debug args. The
  launch `.task` order (beginSession, then takeInterruptedLoad) is unchanged.
- `MemorySettingsView.swift`: headers only (BiText). `ModelUpgradeNudge.swift`: a compact Heute
  variant.

## Asks for Kyle (to close the jetsam gap)

1. Settings ▸ Speicher ▸ Share, on the iPad and the iPhone.
2. Or plug in or pair the iPad/iPhone with the Mac mini once, so `devicectl` can pull JetsamEvent
   reports.
3. When it happens next: note the screen and whether a tutor was loaded, or use TestFlight's
   "Share feedback" on the crash prompt. That's the only crash type App Store Connect receives.

## Not found / limits

- No TestFlight crash submissions from the iPhone or the Mac in this window. The iPad one is the
  only one ever.
- Mac DiagnosticReports only go back to Dec 13. This Mac mini is the build server, so Kyle's Mac
  app crashes (if any) would be on his own Mac.
- Other risks seen in code but not in any log (left out of the groups): MLX GPU work continuing
  after backgrounding on non-chat generation paths (chat pauses its engine on `scenePhase`;
  `releaseMemory` refuses while `activeGenerations > 0`).
