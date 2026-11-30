# Entitlements and background work: iOS → Android

What the iOS app is allowed to do beyond a plain app (entitlements, Info.plist background modes,
usage strings), what Android needs for the same thing, and which task brings it in. Android has no
entitlement file: the equivalents are manifest permissions, foreground-service types, job types,
`<queries>` entries and runtime permission prompts.

Checked on 29 Nov 2026 against `german-ai-flashcards.entitlements`, `Info.plist`, the project's
`INFOPLIST_KEY_*` settings, and the Android app's manifest (template plus the merged debug
manifest). Android target: minSdk 28, targetSdk 37.

## What the Android manifest has today

- Declared by the app: `INTERNET`, `RECORD_AUDIO`, `<queries>` for `RecognitionService`.
- Merged in from WorkManager (`androidx.work:work-runtime`, already a dependency through Skip):
  `WAKE_LOCK`, `ACCESS_NETWORK_STATE`, `RECEIVE_BOOT_COMPLETED`, `FOREGROUND_SERVICE`, and its
  `SystemForegroundService`.
- No foreground-service *type* permissions, no `POST_NOTIFICATIONS`, no `RUN_USER_INITIATED_JOBS`.
  That's why a download dies at the screen lock: nothing keeps the work alive once the activity
  stops.

## Status

**0.4 is in** (`DieKarteiAndroid/Sources/GermanVoice/BackgroundWork.swift`): notification
channels (Downloads, Tutor at work, Reminders), `notificationPermission` for asking at the moment
of use, transfers as a user-initiated job on Android 14+ (a `dataSync` foreground service below),
tutor work as a `specialUse` foreground service with a partial wake lock. The manifest declares
`POST_NOTIFICATIONS`, `RUN_USER_INITIATED_JOBS`, `FOREGROUND_SERVICE(_DATA_SYNC|_SPECIAL_USE)`,
`WAKE_LOCK` and the three services. Nothing is asked at launch.

Checked on the Pixel 9a (Android 16, API 36, on USB power) with Settings ▸ About ▸ Background
check (debug builds): a small HTTPS request every 5 s for 3 min, screen locked right after Start.

| Held | Answered | Failed |
| --- | --- | --- |
| Nothing | 4 of 36 | 32 ("Could not resolve host", from the lock on: the 1.1 bug) |
| User-initiated job | 36 of 36 | 0 |
| `dataSync` service (the pre-14 path, forced) | 36 of 36 | 0 |
| `specialUse` tutor service | 36 of 36 | 0 |

Each showed its notification (the job's with a progress bar), and after the end the services
were gone and the notifications removed. Not yet checked: the phone on battery (Doze), and a
phone below Android 14 (the AVD is API 37).

## The mapping

| iOS | Used for | Android equivalent | Task |
| --- | --- | --- | --- |
| `URLSessionConfiguration.background` (model downloads, `ResumableModelDownloader`) | multi-GB tutor downloads that keep going in the background | **User-initiated data transfer job** (API 34+): `JobInfo.Builder.setUserInitiated(true)` with a required network, `RUN_USER_INITIATED_JOBS`, and `setNotification()` once running. Below API 34: WorkManager `setForeground()` with type `dataSync` (`FOREGROUND_SERVICE_DATA_SYNC`; on Android 15+ these get 6 h per 24 h, so resuming has to work anyway, and it already does via `.part`) | 1.1 + 7.1 |
| `com.apple.developer.background-tasks.continued-processing.gpu` + `BGTaskSchedulerPermittedIdentifiers` (`storygen.*`: story, deck illustration, batch) | finishing a story or a batch after the learner leaves the app | A **foreground service** started from a tap, with a progress notification. No service type fits LLM work exactly: `specialUse` (`FOREGROUND_SERVICE_SPECIAL_USE` plus a `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` reason, which Play reviews) is the honest one. `mediaProcessing` is for media conversion and `dataSync` is for transfers, so neither fits. Android has no GPU grant: a running service can use the GPU like the app can (see GPU below) | 8.1 step 5, batch work later |
| `com.apple.developer.kernel.increased-memory-limit` | room for the 2–4 GB MLX tutors | **No equivalent, none needed.** `android:largeHeap` only raises the Java heap. llama.cpp allocates natively and memory-maps the GGUF, which only the phone's RAM and the low-memory killer limit. What iOS gets from the entitlement, Android gets from the RAM check: `ActivityManager.MemoryInfo` / `isLowRamDevice` before loading, and a model sized for the phone | 7.1 |
| `UIBackgroundModes: audio` (`SpeechService` uses `.playback`) | speech that keeps playing with the screen off | Short replies already finish on their own. For long read-aloud with the screen locked (stories): a `mediaPlayback` foreground service (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`) with a MediaSession. TTS engines also need `<queries>` for `android.intent.action.TTS_SERVICE` before `getEngines()` lists them (Android 11+) | `<queries>` with 7.2; service with 8.1 step 3 |
| `aps-environment` + `UIBackgroundModes: remote-notification` | CloudKit's silent pushes, so sync runs when another device changes something | **No push for now.** It would need Firebase Cloud Messaging and a server. Android's sync transport is Google Drive (9.x): sync on launch, on returning to the app, and a periodic WorkManager job. Add FCM only if waiting for the app to open turns out too slow | 9.x Drive sync |
| `UNUserNotificationCenter` (local reminders, `LocalNotificationService`) | study reminders | `POST_NOTIFICATIONS`, a runtime prompt on Android 13+, asked when the learner turns reminders on. **Done in 6.3:** one JobScheduler job per checkpoint with a minimum delay, persisted across a restart (`RECEIVE_BOOT_COMPLETED`), posting on the Reminders channel (`BackgroundWork.scheduleReminder`, `ReminderJob`). No exact alarms: `SCHEDULE_EXACT_ALARM` is denied by default on 14+ and a reminder doesn't need the minute (a lone job can run up to ~30 min late) | 6.3 |
| `UIApplication.isIdleTimerDisabled` (batch queue, deck illustration) | screen stays on during a long foreground batch | `FLAG_KEEP_SCREEN_ON` / `View.keepScreenOn` on the window, only while that job runs, as iOS does. No permission. (Kyle keeps lock screens on, so never as a default.) | with the batch features |
| iCloud / CloudKit / `ubiquity-kvstore` | sync and small settings across devices | Auto Backup is in (DB + settings). Drive sync is the transport plan | done / 9.x |
| `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription` | speaking to the tutor | `RECORD_AUDIO` (declared, asked at first use) + `<queries>` for `RecognitionService` (declared) | done |
| `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription` | photo scan, importing photos of text | The system photo picker needs no permission. For the camera, `ACTION_IMAGE_CAPTURE` through the camera app needs none; `CAMERA` is only needed for an in-app camera view | 9.x text intake |
| `CFBundleDocumentTypes` / `UTExportedTypeDeclarations` (`.kartei`, PDF) | opening decks and PDFs from other apps | `.kartei`: `ACTION_VIEW` intent filter (done). PDF: add `application/pdf` when text intake lands | done / 9.x |
| Keyboard extension (`com.apple.keyboard-service`) | the German keyboard | An `InputMethodService` with `BIND_INPUT_METHOD`: its own project, not on the plan | – |

## GPU

Android has no permission or entitlement for the GPU; any app (or its running service) can use
Vulkan or OpenCL. Getting more from the GPU is a build and measuring question, not a manifest one:

- The Android llama.cpp build is CPU-only today (`scripts/build_llama_android.sh`:
  `GGML_CPU_ALL_VARIANTS`, `GGML_BACKEND_DL`).
- The Pixel 9a's Tensor G4 has an ARM Mali GPU. llama.cpp's OpenCL backend targets Qualcomm
  Adreno; on Mali the option is Vulkan (`-DGGML_VULKAN=ON`), which has been slower or less reliable
  than CPU on many Mali phones. Measure it before switching: build the Vulkan backend as one more
  `GGML_BACKEND_DL` library, so the app can pick CPU or GPU at load time, then compare
  tokens/s and first-token time against today's ~11 tok/s on CPU (E2B Q4_K_M).
- Background GPU: there's no `requiredResources = .gpu` equivalent. Work in a foreground
  service runs while the screen is off, and Android stops work that isn't in one.

### Measured (task 0.5)

llama.cpp `fa9f928` with the Vulkan backend (`-DGGML_VULKAN=ON`, one more `GGML_BACKEND_DL`
library next to the CPU variants), Pixel 9a (Tensor G4, Mali-G715, Vulkan 1.4), Gemma 4 E2B
Q4_K_M (the app's tutor), 4 threads, `llama-bench -p 512 -n 64 -r 2`, on USB power. Scripts:
`android-parity/tools/gpu/`.

| | Prefill (pp512) | Generation (tg64) |
| --- | --- | --- |
| CPU, screen on | 63.5 ± 4.4 tok/s | 13.6 ± 0.8 tok/s |
| GPU (all layers), screen on | 86.0 ± 0.03 tok/s | 11.8 ± 0.02 tok/s |
| CPU, screen off | 63.0 ± 6.4 tok/s | 13.0 ± 0.1 tok/s |
| GPU (all layers), screen off | 86.2 ± 0.1 tok/s | 11.8 ± 0.04 tok/s |

- The GPU reads prompts about 35 % faster and writes about 13 % slower. Its numbers barely move
  between runs; the CPU's swing by ±5–10 %.
- Same answer: a greedy 60-token reply to the same chat prompt matched token for token on CPU
  and GPU.
- The screen being off makes no difference to either, for a process that's running.
- Size: `libggml-vulkan.so` is 21.6 MB stripped (6.5 MB gzipped) on top of the APK.
- Trap: with the Vulkan library loaded but 0 layers on the GPU (`-ngl 0`), generation fell to
  0.24 tok/s. If it ships, either all layers go to the GPU or the library isn't loaded.

**Call: keep the CPU for now.** Replies are mostly generation, where the GPU is slower, and a chat
turn's prompt is mostly cached (`TutorEngine` reuses the KV cache), so the faster prefill helps
little. Revisit for long fresh prompts (a story, a pasted text, a summary over a whole chat),
where prefill dominates, and if the GPU turns out to use less battery or run cooler over a long
session (not measured here). Nothing in the manifest either way.

## How to add these

- Declare each permission with the feature that uses it. Play asks why each sensitive one is
  there (`specialUse`, notifications, exact alarms), and an unused one is a review question with no
  answer.
- Ask at the moment of use: notifications when reminders go on, the microphone at the first
  spoken turn (as now). Never at launch.
- Each service and job type has a manifest line and a runtime piece (a bridged Kotlin module:
  JobScheduler/WorkManager, a `Service` subclass, `NotificationChannel`s). These are the
  "notifications" and "downloads" bridged modules in the audit's foundations list.
- After each one, check the merged manifest
  (`.build/Android/app/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml`)
  so libraries haven't added anything unexpected.
