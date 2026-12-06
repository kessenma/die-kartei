# Die Kartei Android: animation inventory vs SkipUI support

Written 2026-12-01 from `android-port` @ `6e8758c` by reading the code against the SkipUI / SkipFuseUI source in
`DieKarteiAndroid/.build/checkouts/`. Line numbers drift: grep for the symbol if a pointer is off. The fix plan is
`docs/UI_POLISH.md`, phases M1–M5.

Scope: everything the Android module compiles, meaning `DieKarteiAndroid/Sources/DieKartei/*.swift` (Android-only) plus the
iOS files linked in `SharedViews/` (list: `DieKarteiAndroid/shared_views.txt`) and the Android-only `SharedViews/*+Platform.swift`,
`*+Android.swift` and `IOSViewShims*.swift`. Branch `android-port`, read-only review (nothing was built or run).

Paths: `SkipUI/` = `DieKarteiAndroid/.build/checkouts/skip-ui/Sources/SkipUI/SkipUI/`,
`Fuse/` = `DieKarteiAndroid/.build/checkouts/skip-fuse-ui/Sources/SkipSwiftUI/`,
`SV/` = `DieKarteiAndroid/Sources/DieKartei/SharedViews/` (linked iOS file = same code on iOS),
`A/` = `DieKarteiAndroid/Sources/DieKartei/`, `iOS/` = `german-ai-flashcards/`.

Recordings behind the flip findings: `~/ws/kartei-ui-review/animation/`.

---

## 0. Four mechanisms that explain most of the gaps

1. **Insertion and removal transitions run only when every child of the stack has an explicit `.id`.**
   `VStack`, `HStack` and `ZStack` switch to Compose `AnimatedContent` (which is what applies `.transition`) only when
   `ids.size == renderables.size`, where an id means a `TagModifier` with role `.id`, as `.id(x)` sets
   (`SkipUI/Containers/VStack.swift:90-100,153-157,185-191`, `ZStack.swift:42-79,98-110`, `HStack.swift:78`; role match
   `View/AdditionalViewModifiers.swift:1783`). `ForEach` tags its children with role `.tag`, not `.id`
   (`Containers/ForEach.swift:263-264`), and Fuse's `if`/`else` becomes `AnyView`/`Optional` with no id
   (`Fuse/View/ViewBuilder.swift:8-18`). Skip's README says this outright (`skip-ui/README.md:2633`). `.overlay {}`
   (`Compose/ComposeLayouts.swift:71-72`) and `ScrollView` content (`Containers/ScrollView.swift:129-142`, a plain
   `Column`) never use AnimatedContent at all. The result: nearly every `.transition(...)` in the app, and SwiftUI's
   default opacity fade for views inserted inside `withAnimation`, does nothing on Android. The view pops in or out.
2. **All springs are tweens with `EaseInOutBack`.** `.spring(response:dampingFraction:)`, `.spring(duration:bounce:)`,
   `.snappy`, `.bouncy`, `.smooth` and `.interactiveSpring` all map to `TweenSpec(duration, EaseInOutBack)`
   (`SkipUI/Animation/Spring.swift:23-26,40-43,80-83,97-118`; `Animation.swift:365-446`). Damping and bounce are ignored.
   EaseInOutBack **overshoots at both ends**: the value first moves about 10% the wrong way (a "wind-up"), then overshoots
   the target by about 10%. Only `.interpolatingSpring(mass:stiffness:damping:)` / `Spring(mass:stiffness:damping:)` give
   a real Compose `SpringSpec` (`Animation.swift:529-535`, `Spring.swift:57-61`), and a real spring can't take a delay
   or repeat (README:2648-2652).
3. **There is no custom interpolation.** Fuse's `Animatable` has no `animatableData` (`Fuse/Animation/Animation.swift:371-374`, commented out),
   there's no `GeometryEffect` in Fuse, `keyframeAnimator`/`phaseAnimator` are stubs in SkipUI
   (`SkipUI/Animation/Animation.swift:1039,1064,1094,1120`, `stubView()`) and absent in Fuse, and
   `withAnimation(completion:)` is unavailable (`SkipUI Animation.swift:43-46`, `Fuse Animation.swift:498-501`). Only
   these values animate: opacity, offset, scaleEffect, rotationEffect, rotation3DEffect, blur, brightness, saturation,
   frame, padding, colours (fill/foreground/background/border/stroke), font size and `Shape.trim`
   (`SkipUI/View/AdditionalViewModifiers.swift:261,283,624,1101,867,1248-1280,1344,1702`; `Graphics/Shape.swift:170-177`;
   `Color/Color.swift:25,40`).
4. **The app's own shims for APIs Fuse lacks are mostly no-ops** (`SV/IOSViewShims.swift`, `SV/IOSViewShims+Layout.swift`):
   `symbolEffect` and `contentTransition` do nothing (`IOSViewShims.swift:171-218`), nor does `Binding.animation`
   (`:108-112`); `keyframeAnimator` draws its content at the initial value (`IOSViewShims+Layout.swift:396-410`);
   `TimelineView` is a `.task` sleep loop (`IOSViewShims.swift:114-160`); and `Canvas` draws static `Path` shapes
   (`IOSViewShims+Layout.swift:194-260`).

---

## 1. SkipUI / SkipFuseUI support table

| API | Status on Android | How / evidence |
|---|---|---|
| `withAnimation(_:_:)` | **Implemented** | Fuse pushes native provenance and SkipUI's transaction (`Fuse/Animation/Animation.swift:475-496`); SkipUI stamps @State writes and publishes a one-frame "recent withAnimation" marker (`SkipUI/Animation/Animation.swift:98-142,224-235,329-345`). Animatable modifiers capture provenance at construction (`animTx`, `Animation.swift:283-295,655-692`). |
| `withAnimation(_:completionCriteria:_:completion:)` | **Unavailable** | `SkipUI Animation.swift:43-46`; `Fuse Animation.swift:498-501`. |
| `withTransaction`, `Transaction` | **Unavailable in Fuse** | `Fuse/Animation/Transaction.swift:104-112` (SkipUI has it, `SkipUI/Animation/Transaction.swift:115-142`, but Fuse doesn't bridge it). |
| `.animation(_:value:)` | **Implemented** | Sets the environment `_animation` for the modified subtree on the recomposition where `value` changes; infinite animations are re-sent every frame (`SkipUI Animation.swift:50-73`; Fuse `Animation.swift:504-509`). The environment value **overrides** the `withAnimation` transaction for every animatable modifier inside it (`Animation.swift:286-289`), as in SwiftUI. |
| `.animation(_:)` without `value:` | Partial | SkipUI: environment override (`Animation.swift:75-81`). Fuse: only on `Self: Equatable` views (`Fuse Animation.swift:513`). |
| `Binding.animation(_:)` | **Unavailable**, app shim = no-op | `Fuse/Properties/Binding.swift:157-159`; `SV/IOSViewShims.swift:108-112`. |
| `.easeIn/Out/InOut/linear/timingCurve/default` | Implemented | `TweenSpec` with the matching easing (`Animation.swift:466-527`). |
| `.spring*`, `.snappy`, `.bouncy`, `.smooth`, `.interactiveSpring` | **Partial: tween with EaseInOutBack** | `Spring.swift:23-26,40-43,80-83,97-118`. Damping and bounce are ignored; it winds up and overshoots at both ends. |
| `.interpolatingSpring(mass:stiffness:damping:)` | Implemented (real spring) | `Animation.swift:529-535` → `Spring.swift:57-61` (`SpringSpec`). Can't be delayed or repeated. |
| `.delay(_:)` | Implemented on tweens (springs included, since they're tweens) | `Animation.swift:557-571`. **Fuse quirk:** Fuse stores delay and repeat as flags and applies `delay` *before* `repeat*` (`Fuse Animation.swift:62-81,178-182,274-286`), so in `.repeatForever().delay(d)` the delay lands inside every cycle: the stagger drifts instead of holding a fixed phase. |
| `.repeatForever / .repeatCount` | Implemented for duration-based specs | `Animation.swift:593-616` (`InfiniteRepeatableSpec`/`RepeatableSpec`). |
| `.speed` | Implemented for tweens | `Animation.swift:574-590`. |
| `.transition(_:)` | **Partial: only in all-`.id` H/V/ZStacks** | `SkipUI/Animation/Transition.swift:449-456,467-479`; requirement as in §0.1. Overlays, ScrollView content, `ForEach` children and any stack with one un-id'd child get no transition. |
| `.opacity`, `.move(edge:)`, `.offset`, `.slide`, `.push(from:)`, `.identity`, `.asymmetric`, `.combined` | Implemented as Compose enter/exit (when §0.1 holds) | `Transition.swift:100-157,190-270,309-427`. |
| `.scale` / `.scale(scale:anchor:)` | Partial: **anchor ignored** | `scaleIn/scaleOut` with no `transformOrigin` (`Transition.swift:290-303`); Fuse passes the anchor along (`Fuse Transition.swift` `scale(scale:anchor:)`). |
| `AnyTransition.modifier`, `Transition.animation`, `.blurReplace` | **Unavailable** | `Transition.swift:42-55,145-153`; `Fuse Transition.swift:54,71-89,195`. |
| `.contentTransition` (`.opacity`, `.numericText`, `.symbolEffect(.replace)`) | **Unavailable**, app shim = no-op | `SkipUI Transition.swift:458-462`; `Fuse Transition.swift:413-417`; shim `SV/IOSViewShims.swift:209,217-218`. Text swaps instantly. |
| `.symbolEffect` (`.pulse`, `.bounce`, …) | **Unavailable**, app shim = no-op | `SkipUI/Graphics/Symbol.swift:5-13`; `Fuse/Graphics/Symbol.swift:75-84`; shim `IOSViewShims.swift:204-206`. |
| `matchedGeometryEffect` | **Unavailable** | `SkipUI/View/AdditionalViewModifiers.swift:852-855` (no app uses it). |
| `rotationEffect` | Implemented | `graphicsLayer(rotationZ)` animated (`AdditionalViewModifiers.swift:1244-1274`). |
| `rotation3DEffect` | Implemented, approximate perspective | `graphicsLayer(rotationX/Y/Z, cameraDistance = max(0.1, ownSizePx/65)/perspective)` per view (`:1276-1307`). Each layer is flattened. Note: SwiftUI's `rotation3DEffect` is also a per-view `ProjectionTransform` (3×3), so nested rotations flatten there too. The Android difference comes from the per-layer camera distance (computed from each layer's own size) and from the easing. |
| `scaleEffect` (any anchor) | Implemented | `graphicsLayer(scaleX/Y, transformOrigin)` (`:1332-1360`). Named asset images get the modifier twice (known, skill note). |
| `offset` | Implemented | `:862-873`. |
| `opacity` | Implemented | `:1097-1106`. |
| `blur`, `brightness`, `saturation` | Implemented (Compose `blur` draws only on API 31+) | `:253-266,279-290,1310-1318`. |
| `Shape.trim` animation | Implemented (render path) | `Graphics/Shape.swift:170-177`. |
| Custom `Shape` with `animatableData` (e.g. `PieProgress`) | **Not supported** | The path is rebuilt only at the target value (Fuse `Animatable` has no data, `Fuse Animation.swift:371-374`). |
| `GeometryEffect`, custom `Animatable`/`AnimatableModifier` data | **Not supported** | Not in Fuse; `AnimatableModifier` is an empty protocol (`Fuse Animation.swift:466`); README:2654. |
| `keyframeAnimator`, `phaseAnimator`, `PhaseAnimator`, `KeyframeAnimator` | **Not supported** | SkipUI stubs `Animation.swift:1039,1064,1094,1120`; absent in Fuse; app shim draws the initial value (`IOSViewShims+Layout.swift:396-410`). |
| `TimelineView` | Not in Fuse; app shim | `.task` loop: `.periodic` works, and `.animation` ticks at about 30 fps through the bridge (`IOSViewShims.swift:114-160`). |
| `Canvas` | Not in Fuse; app shim | Records fill/stroke ops and draws `Path`s. Static, with no `GraphicsContext` transforms or opacity (`IOSViewShims+Layout.swift:194-260`). |
| `sensoryFeedback` | Implemented (vibration compositions) | `SkipUI/System/SensoryFeedback.swift:48-98`. `.impact(weight:intensity:)` is always `PRIMITIVE_THUD` at 1.0 (`:93-95`), so a "light" slip buzzes as hard as an error. |
| `ScrollViewProxy.scrollTo(_:anchor:)` | Partial: **anchor ignored** | `Containers/ScrollView.swift:166-170` ("anchor is currently ignored"). In a `List` it animates only within the withAnimation frame (`List.swift:248-256`). |
| `List` row insert/move | Partial | `Modifier.animateItem(fadeOutSpec: nil)` (`List.swift:388,418`): placement animates, removals don't fade. |
| `DisclosureGroup` chevron | Implemented | `Containers/DisclosureGroup.swift:145`. |
| Navigation push/pop, tab switch | Implemented (Navigation 3 slide+fade / fade) | README:3333. |
| `ButtonStyle` `configuration.isPressed` | Implemented | `SkipUI/Controls/Button.swift:235-236`; `Fuse/Controls/Button.swift:170-175`. |

---

## 2. Animation inventory (per use)

Status key: **works** (same feel), **degraded** (runs, but differently), **missing** (no motion on Android).
Severity: how often a learner sees it × how much is lost.

### 2a. Flashcards and card flips

| Where | iOS behaviour | APIs | Android status | Sev |
|---|---|---|---|---|
| `A/CardPlayerView.swift:333-336` + `StudyCardFace` `A/DeckViews.swift:106-206` (Android-only rewrite of `iOS/Features/Cards/FlashCardView.swift:358-431`) | Tap flips the card in 3D with a spring (0.5 s, damping 0.7); the card stays put | `rotation3DEffect` ×2, `withAnimation(.spring)` | **Missing.** `withAnimation { flipped.toggle() }` drives no animatable modifier: the face text swaps instantly. The face is a fixed 280 pt (`DeckViews.swift:206`), but the column around it reflows at once (word-class capsule, example line and rating buttons appear and disappear with no transition, `CardPlayerView.swift:338-360`) | **High** |
| `SV/PrepositionCardsView.swift:355-381` (card), `:174` (scene) | Card flips; the face `Group` (if/else on `isFlipped`) is counter-rotated so text reads | nested `rotation3DEffect`, `withAnimation(.spring(0.5,0.7))` | **Degraded.** The construction is the same as on iOS (both platforms flatten each layer, and on both the face switches when the Bool flips, at frame 0). Android adds the EaseInOutBack wind-up (about −18°) and overshoot (about 198°) instead of a spring settle, and a per-layer camera distance (face group and card get different perspective), so the text squeezes out of step with the card. Scene stills: `.animation(.easeInOut(0.3), value:)` drives nothing (stills) | High |
| `SV/VerbPrepositionCardsView.swift:263-273`, `SV/VerbPrepositionReviewView.swift:132,180` | Same flip as above | same | **Degraded**, same as above | Med |
| `iOS/Features/Cards/CardDeck/CardDeckView+CardContent.swift:449` "Question/Answer" button | Flip via button, easeInOut 0.2 | `withAnimation` | Android: same instant swap as the tap (CardPlayerView) | (in row 1) |

### 2b. Answer feedback in drills and games (high frequency)

| Where | iOS behaviour | APIs | Android status | Sev |
|---|---|---|---|---|
| Wrong-answer shake: `SV/ArticleGameView.swift:184-185`, `SV/PrepositionCaseGameView.swift:198-199`, `SV/KasusFeedback.swift:240-241` (every Kasus answer tile), `SV/KasusConceptPanels.swift:198-199,442-443`, `SV/EnglishAnchorPanels.swift:298-299`, `SV/EndingBlocksFlat.swift:37,96` | The word or tile shakes sideways 3× (sin-based, 0.4–0.45 s), colour-free feedback | `GeometryEffect` + `animatableData` (`SV/ShakeEffect.swift:16-26`, `KasusFeedback.swift:366-380`) | **Missing.** The `#if os(Android)` stand-ins return the content unchanged (`ShakeEffect.swift:5-12`, `KasusFeedback.swift:357-364`). Dimming, colour and haptics remain | **High** |
| Right-answer pop: `SV/KasusFeedback.swift:242-247` | The tile pops to 1.08 and springs back | `keyframeAnimator` + `SpringKeyframe` | **Missing** (shim draws `initialValue`) | Med |
| Tile state fill/dim: `KasusFeedback.swift:239,248`, `KasusConceptPanels.swift:200`, `EnglishAnchorPanels.swift:300`, `KasusMarkView.swift:216,294` | Colour/opacity ease 0.2 s | `.animation(.easeOut, value:)` on fill/opacity | **Works** | — |
| Press scale: `SV/KasusFeedback.swift:323-324` | 0.96 press scale | `ButtonStyle.isPressed` + scaleEffect | **Works** | — |
| Verdict / why card: `SV/GrammarDrillShell.swift:184-197` (every Kasus drill) | Card fades and scales in (0.97 from bottom); inputs slide down, snappy 0.3 | `.transition(.opacity.combined(.scale))` in a VStack, `.animation(.snappy, value: answer)` | **Missing.** No `.id`s in the VStack (§0.1), so the card pops in and everything below jumps; the anchor would be ignored anyway | **High** |
| Article game reveal: `SV/ArticleGameView.swift:183,220-226,365-403` | Revealed article cross-fades, hint row slides up, spring on phase | `contentTransition(.opacity)`, `.transition(.opacity+.move)`, `withAnimation(.spring)` | **Missing/degraded.** No cross-fade (shim), hint row pops; colour changes animate with EaseInOutBack | Med |
| Preposition case game: `SV/PrepositionCaseGameView.swift:197,208,405-444` | Same as the article game | same | same | Med |
| Game summary card: `ArticleGameView.swift:81,403,459`, `PrepositionCaseGameView.swift:96,444,500`, `MatchingGameView.swift:76,461,305` | Summary fades and scales in over the board (spring 0.4) | `.transition` in a ZStack with an un-id'd sibling | **Missing** (pops in/out) | Med |
| Matching: matched tiles leave: `SV/MatchingGameView.swift:190,422` | Matched pair shrinks and fades out, the column closes up with a spring | `ForEach` child `.transition(.scale+.opacity)` | **Missing.** ForEach children have no `.id` role, so tiles vanish instantly and the column snaps | Med |
| Progress strip: `SV/KasusFeedback.swift:437` (marks), `:444-445` (score) | Dots fill (snappy); score rolls | `.animation(.snappy)`, `contentTransition(.numericText())` | Dots **degraded** (EaseInOutBack); score **missing** roll | Low |
| Haptics: `GrammarDrillShell.swift:114-121`, `KasusEndingsView.swift:187-193`, `HangmanPlayView.swift:91-95`, `CaseEndingsTable.swift:170`, the games | success/error/light impact | `sensoryFeedback` | **Works**, but `.impact(weight: .light)` is a full-strength THUD (`SensoryFeedback.swift:93-95`) | Low |
| Ending blocks: `SV/EndingBlocksFlat.swift:34,39,61,86-88` | New ending drops in from the top, old flies off up-right; wrong block floats above and fades | asymmetric transition in a ZStack, `.spring(0.38,0.62)` | **Partial.** The ending's ZStack has one id'd child, so its transition runs while no wrong block shows. When `wrong` is shown (no id) the stack drops to the plain path and transitions stop; the wrong block pops. Spring becomes EaseInOutBack | Med |
| Endings table toggle: `SV/KasusEndingsView.swift:921-941` | Chevron rotates, table fades in | rotationEffect, `.transition(.opacity)` | Chevron **works**; table **pops** | Low |
| Kasus round detail chevron: `SV/KasusRoundDetailView.swift:252-266` | Chevron rotates | rotationEffect | **Works** | — |
| Bridge stages: `SV/BridgeModule.swift:130-142` | Each stage slides up from the bottom | ForEach + `.transition(.move+.opacity)` | **Missing** | Low |
| Concept explanation: `SV/KasusConceptPanels.swift:489` | Slides down from the top | `.transition` | **Missing** | Low |
| Case endings detail: `SV/CaseEndingsView.swift:43,74,95` | Detail card slides from the top | `.transition` | **Missing** | Low |
| Sentence badges: `SV/KasusSentences.swift:197` | Badge scales in | overlay `.transition(.scale)` | **Missing** (overlay) | Low |
| Article table drag: `SV/ArticleTableBoardView.swift:85,135,212,234,283` | Hover 1.06, lifted 1.1, pressed 0.96 (snappy) | scaleEffect + `.animation(value:)` | **Works** (EaseInOutBack, so a small dip before the grow) | Low |
| Hangman: `SV/HangmanPlayView.swift:69,173`, `SV/HangmanFlatView.swift:31` | Keyboard key fill (snappy); gallows `Canvas` | `.animation(.snappy)`, Canvas | Key colours **work**; the gallows has no animation on iOS either (Canvas isn't animatable) | — |
| Placement quiz: `SV/PlacementQuizStages.swift:239,317,393,434,465,613` | Question cross-fades (id + opacity), check mark scales in, toggle reveals feedback | `.transition`, `Binding.animation` | Question swap **missing** (ScrollView content), mark **missing** (HStack has un-id'd siblings), toggle row pops | Low |
| Lesson paging: `SV/KasusLessonView.swift:64,89` | Next card slides in from trailing | id + asymmetric transition inside a ScrollView | **Missing** (ScrollView content = Column) | Med |
| Onboarding / placement steps: `SV/OnboardingWizardView.swift:143,347-379,443,463`, `SV/PlacementQuizView.swift:58-181` | Steps cross-fade (SwiftUI's default `.opacity` for inserted views); progress bar slides | `withAnimation { step = … }` | **Missing** (instant swap; `ProgressView(value:)` jumps) | Low (seen once) |

### 2c. Progress, loading, decorative

| Where | iOS behaviour | APIs | Android status | Sev |
|---|---|---|---|---|
| Tagesziel ring `SV/LevelCardRows.swift:91-95` (Home) | Ring fills with a 0.6 s spring | trim + `.animation(.spring(duration:))` | **Degraded.** Trim animates, but with EaseInOutBack: it shrinks a little first, overshoots, settles | Med |
| `SV/ModelLoadingIndicator.swift:24-44` (onboarding, loading panel) | Ring fills linearly; arc spins forever | trim, `withAnimation(.linear.repeatForever)` | **Works** | — |
| `SV/DownloadBadge.swift:46-61` (Settings pane label on Android) | Pie eases to each progress; spinner | custom `Shape` `animatableData`, rotationEffect repeatForever | Pie **steps** (no animatableData); spinner **works** | Low |
| `SV/StoryPhaseRail.swift:31,39,57,63-66` (story generation) | Current step icon pulses, segment fills, shimmer slides back and forth | `symbolEffect(.pulse)`, frame width, offset repeatForever | Pulse **missing**; fill and shimmer **work** | Low |
| `SV/GeneratingStoryAnimations.swift` (whole file, 52 hits; story-generation overlay) | Phase cards cross-scale (`:105`), ripples staggered `.delay(i*0.8)` (`:168-173`), dots staggered (`:215-219`), page flip with id'd transition (`:269`), shimmer sweep (`:235-237`), caret blink, preview blur/desaturate reveal (`:535-560`) | transitions, repeatForever+delay, blur, saturation | Phase transition **missing** (Ellipse sibling has no id); page transition **missing** (PageBacking sibling has no id); preview cross-fade **works** (lone id'd child, `:529-537`); ripples and dots **degraded** (delay inside every cycle, stagger drifts; Fuse ordering); sweep, caret, blur and saturation **work** | Low |
| `SV/RecruiterWarmupView.swift:44-52,149-197` + host `A/TutorViews.swift:891-894` (job-interview warm-up) | Subtitle cross-fade, blurred rings driven by TimelineView(.animation), mic pulse, typing bubble scales in; the overlay fades in | contentTransition, TimelineView, symbolEffect, `.transition` | Rings **work** (shim at about 30 fps); the rest **missing** (overlay pops, no cross-fade, no pulse) | Low |
| `SV/GeneratingStoryView.swift:58-67` | Subtitle cross-fade | contentTransition(.opacity) | **Missing** | Low |
| `SV/SettingsHeader.swift:28-44` | Symbol morphs from `circle.dotted` into the pane icon | `contentTransition(.symbolEffect(.replace))` | **Missing** (one-frame placeholder, then a hard swap) | Low |
| `SV/GestureHelpSheet.swift:144-157,189-212,229-233` | Tap ripple pulses; pill scales up from the bottom | scaleEffect repeatForever; overlay transitions | Ripple **works**; pills **pop** | Low |
| `SV/PencilHelpSheet.swift:146-220` | Stroke draws in, eraser wiggles 6×, ink fades | trim, offset, `.repeatCount(6)` | **Works** (repeatCount through RepeatableSpec) | Low |
| `SV/SchreibblattCelebration.swift:92,138-141,252,267` | Confetti falls (per-piece delay), count rolls | rotation/offset `.linear.delay`, numericText | Confetti **works**; count roll **missing** | Low |
| `SV/SchreibblattFormatPicker.swift:75`, `SV/JournalEntryParts.swift:54`, `SV/WortschatzScopeChips.swift:57-73`, filter bars (`ConversationListFilterBar.swift:81`, `StoryListFilterBar.swift:156`, `PlacementReviewFilterBar.swift:204`), `SV/WortschatzBrowseList.swift:134,155`, `SV/ClassEntryEditorView.swift:169-316`, `SV/SchreibblattWortwahlView.swift:139-338` | Snappy chip and list changes; rows expand | withAnimation(.snappy) | **Degraded.** Colours ease with EaseInOutBack; List rows move (`animateItem`) but don't fade out; inserted non-List views pop | Low |
| `Binding.animation` toggles: `SV/ConversationSetupSections.swift:177,184`, `SV/ClassEntryEditorView.swift:276`, `SV/ClassCourseEditorView.swift:233,237`, `SV/ExtractedTextReviewView.swift:101`, `SV/PlacementQuizStages.swift:317` | Rows under the toggle slide in | `Binding.animation()` | **Missing** (shim no-op) | Low |
| `SV/EndingsModule.swift:164-172` | Elapsed timer rolls digits | TimelineView(.periodic) + numericText | Ticks **work**, no roll | Low |
| `SV/ThemeEnvironment.swift:116,128`, `SV/KasusHubRows.swift:361`, `SV/KasusMnemonicsView.swift:80`, `SV/KasusLessonView.swift:299`, `SV/KasusConceptPanels.swift:418` | Static rotation/zoom (not animated) | rotation/scale | n/a (see the skill note on asset images getting their modifiers twice) | — |
| `A/CelebrationOverlayHost.swift:11-15` | Celebration card `.transition(.opacity)` | transition in a ZStack | **Missing on Android**, but iOS also sets `CelebrationCenter.current` without `withAnimation` (`iOS/Services/CelebrationCenter.swift:92,100`), so iOS doesn't fade either: parity | — |
| `A/JourneyView.swift:117-145` (Android-only) | (iOS: RealityKit climb) | offset + `.linear(8).repeatForever(autoreverses)` | **Works** (stand-in for 3D) | — |
| `A/StoryReadAloud.swift:86-90` | Sentence scrolls to the centre | `ScrollViewReader.scrollTo(_, anchor: .center)` in withAnimation | **Degraded.** Anchor ignored: the spoken sentence lands at the top of the list (`ScrollView.swift:166-170`) | Med (read-aloud) |
| `A/TutorViews.swift:1252` | Chat scrolls to the bottom | scrollTo | Works (the last item clamps to the end) | — |

---

## 3. Android-only rewrites that dropped iOS animation

| iOS (file:line) | Android version | What Android lost |
|---|---|---|
| `iOS/Features/Cards/FlashCardView.swift:358-431` (3D spring flip, counter-rotated face, picture face) | `A/CardPlayerView.swift:333-336` + `A/DeckViews.swift:106-210` `StudyCardFace` | The whole flip: instant swap, and the controls around it reflow. **The biggest gap.** |
| `iOS/App/NavBar.swift:11-22` GeneratingBadge (pulsing dot, scale 1.3 + opacity, repeatForever); `:72` tint cross-fade to the model accent; `:183` selected-tab pill eases 0.2 s; `:47-56` `DownloadBadge` (pie / spinning arc) on the Settings tab | `A/ContentView.swift:56-59,89` Material `TabView` with `.badge(Text("↓"/"…"))` | Animated download pie and spinner on the tab (now a static glyph), the generating pulse (no generation on Android), the pill and tint animation (Material's own indicator animation instead). The shared `DownloadBadge` still animates inside Settings (`SV/SettingsPaneLabel.swift:20`). |
| `iOS/Features/Shared/CelebrationOverlay+Platform.swift:31-80` confetti: TimelineView + Canvas, 72 pieces with triangles, sine sway, fade-out over the last 15% | `SV/CelebrationOverlay+Platform.swift:18-60` (Android file of the same name) | Works, but 48 pieces, bars instead of triangles, no sway, no fade at the bottom (pieces leave the frame). Close enough. |
| `iOS/Features/Home/GeneratingFlashcardsView.swift:79-311` (flipping card stack, rings, id'd card transitions) | none (deck generation isn't on Android) | Not ported (feature gap, not an animation gap) |
| `iOS/Features/Cards/DeckPicturesPill.swift:31-131` (pill slides up, progress ring, pulsing symbol) | none (no card pictures on Android yet, `SV/Spiele+Android.swift`) | Not ported (feature gap) |
| `iOS/Features/Home/*` (HomeView, TodayView, StreakCalendarSection, LevelCardSection, WeekInReviewSection) | `A/HomeView.swift` + shared rows | No iOS-only animations there (grep found none); the Tagesziel ring and streak calendar are shared files. Ring easing is degraded (§2c). |
| RealityKit scenes: `PrepositionSceneView`, `EndingBlocksScene`, `JourneyHeaderScene`, `SchreibblattJubelScene`, `LevelClimbScene` | Stills: `SV/PrepositionScene+Android.swift`, `SV/EndingBlocksScene+Android.swift`, `A/JourneyView.swift:107-146`, `SV/SchreibblattJubelScene+Android.swift` | The 3D character animation (walks, cheers, the resolved preposition pose on flip). Known (parity task 9.x), not a SkipUI issue. |
| `iOS/Features/Stories/StoryReadAloudView.swift:145-186` (centred auto-scroll, highlighted segment) | `A/StoryReadAloud.swift:64-100` | Highlight is the same (bold accent run + tinted row); the centring is lost (anchor ignored). |
| Wortsuche | `A/SpieleView.swift:72-190` (Android-only; iOS has only `Services/Spiele/WordSearchGenerator.swift`) | No iOS screen to compare (nothing lost). |
| Matching, Hangman, Zahlen-Diktat, StreakCalendarView, ModelLoadingIndicator | Shared files | Only the shared-file gaps in §2 (Matching tile exits and summary; Hangman fine; Zahlen-Diktat and the streak calendar have no animations; ModelLoadingIndicator works). |

---

## 4. Recommended fixes (ranked)

All of these use only APIs the SkipUI source shows working. Shared-file changes must keep iOS identical (project rule: splits
are moves). Either put the Android variant under `#if os(Android)` or in a `+Platform` file, or adopt a construction that is
also correct on iOS and show Kyle a side-by-side first.

1. **Flip: two faces, each rotated once, opacity switched at 90° by a delayed zero-length animation.**
   Implementable: the per-view `rotation3DEffect` animates (`AdditionalViewModifiers.swift:1276-1298`); `.animation(_:value:)`
   overrides the transaction for the opacity inside it (`Animation.swift:50-73,286-289`); `.linear(duration: 0).delay(d)` is a
   `TweenSpec(0, delay)` (`Animation.swift:557-561`), so the opacity holds and then jumps at `d`.
   ```swift
   let d = 0.45 // flip length
   ZStack {
       face(back: false)
           .opacity(flipped ? 0 : 1)
           .animation(.linear(duration: 0).delay(d / 2), value: flipped)   // switch at 90°
           .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0))
       face(back: true)
           .opacity(flipped ? 1 : 0)
           .animation(.linear(duration: 0).delay(d / 2), value: flipped)
           .rotation3DEffect(.degrees(flipped ? 0 : -180), axis: (0, 1, 0))
   }
   .onTapGesture { withAnimation(.easeInOut(duration: d)) { flipped.toggle() } }
   ```
   - Each face carries its own card background, so no counter-rotation and no nested layers. The background turns with the
     text, and the hidden face's mirrored side is never visible because it's transparent past 90°.
   - Use `.easeInOut(duration:)`, not `.spring`. The midpoint of any symmetric easing is at `d/2` on both platforms, and SkipUI's
     "spring" is EaseInOutBack (symmetric too, but it winds up first). For a spring feel on Android only, use
     `.interpolatingSpring(mass:stiffness:damping:)` (real `SpringSpec`); then the 90° moment isn't at `d/2`, so stay with the tween.
   - CardPlayerView: render `StudyCardFace(flipped: false)` and `StudyCardFace(flipped: true)` in the ZStack. Hoist `revealed`
     (`DeckViews.swift:116,~210`) into the player and pass it in, or each instance keeps its own. Add `.accessibilityHidden` to the
     invisible face. Keep the reflowing extras (example line, rating buttons) in stable slots, or give them `.opacity` instead of `if`, so the
     column doesn't jump.
   - PrepositionCardsView / VerbPrepositionCardsView: same pattern replacing `Group { if isFlipped … }.rotation3DEffect` plus the
     outer rotation (`PrepositionCardsView.swift:355-381`, `VerbPrepositionCardsView.swift:263-273`).
   - Fallback if the delayed-opacity trick misbehaves in Fuse provenance: drive `showBack` from a `Task.sleep(d/2)` after the
     `withAnimation`. It works, but it's timing-fragile.
   - (Not possible: "one rotation, face picked from the animated angle". Fuse has no `animatableData`/`GeometryEffect`, so the body
     never sees intermediate angles.)

2. **Make transitions fire: give every sibling an `.id`, or isolate the conditional child in its own stack.** Pattern:
   `ZStack { if let a = answer { card.id(a.id).transition(...) } }`. A lone id'd child, or an empty stack, stays on the
   AnimatedContent path (`ZStack.swift:52,75-79`: `0 < 0` is false), so both enter and exit animate. The animation must come from
   `withAnimation` or an `.animation(_, value:)` on the stack. Priority sites: `GrammarDrillShell.swift:190-197` (feedback card),
   the game summary cards (`ArticleGameView.swift:81`, `PrepositionCaseGameView.swift:96`, `MatchingGameView.swift:76`),
   `MatchingGameView.swift:188-191` (add `.id(tile.id)` on each ForEach child; the VStack then holds only id'd children),
   `ArticleGameView.swift:220-226`, `KasusLessonView.swift:62-66` (move the card out of the ScrollView's direct content into a
   `ZStack { card.id(page) }`), `EndingBlocksFlat.swift:36-40` (`.id("wrong")` on the wrong block). `.id` is a no-op change on
   iOS for views that are already conditionally inserted (it only resets their state on id change), so most of these can go into
   the shared file directly. Drop `anchor:` expectations: Android scales about the centre.

3. **Shake: replace the empty Android `ShakeEffect`/`KasusShake` with a stepped offset.** On `shakes` change, run a `.task(id:)` that
   steps `@State var dx` through `[-7, 7, -5, 5, -2, 0]` with `withAnimation(.linear(duration: 0.06))` plus `Task.sleep(60 ms)`,
   and apply `.offset(x: dx)`. `offset` is animated with transaction provenance (`AdditionalViewModifiers.swift:862-873`). Put it in the
   existing `#if os(Android)` branches (`ShakeEffect.swift:5-12`, `KasusFeedback.swift:357-364`): one change covers 7 call sites.
   Avoid `.repeatCount(n, autoreverses: true)` on an offset unless `n` is odd (Compose's reverse repeat ends at the start value).

4. **Right-answer pop** (`KasusFeedback.swift:242-247`): Android branch using `@State var pop = 1.0`; on `.pickedRight`,
   `withAnimation(.easeOut(duration: 0.14)) { pop = 1.08 }`, then after 140 ms
   `withAnimation(.interpolatingSpring(mass: 1, stiffness: 300, damping: 18)) { pop = 1 }`, with `.scaleEffect(pop)`.

5. **Spring look-alikes:** under `#if os(Android)`, or in a tiny shared `Motion` helper with per-platform values, map
   `.snappy`/`.spring(response:)` to `.easeOut(duration:)` where wind-up is visible (scales, flips, rings: `LevelCardRows.swift:95`,
   `ArticleTableBoardView.swift`), or to `.interpolatingSpring(mass:stiffness:damping:)` where no delay or repeat is needed. Use colour-only
   changes as they are.

6. **Read-aloud centring:** after `scrollTo(index)`, nothing can offset the list from SwiftUI (anchor ignored, `ScrollView.swift:166-170`).
   Options: scroll to `index - 1` so the spoken line sits second, or add a small transpiled helper calling
   `LazyListState.animateScrollToItem(i, scrollOffset = -viewportHeight/2)`. Low effort, visible in Stories.

7. **Tab badge:** `TabView.badge` takes only `Text`. Keep the glyph, or render the shared `DownloadBadge` in the Settings tab's
   `.tabItem` label. Unverified whether SkipUI's tabItem accepts a custom view beyond Label; check before promising it.

8. **Fuse delay+repeat ordering:** in `GeneratingStoryAnimations.swift:170-173,216-219` use
   `.delay(...)` on a one-shot `withAnimation` started with a staggered `Task.sleep(i*0.8)` instead of `.repeatForever().delay()`. Or file
   upstream: `Fuse/Animation/Animation.swift:70-79` should apply delay after repeat (as `StartOffset`, which SkipUI already supports
   at `Animation.swift:561-564`).

9. **No-op shims, leave as they are** (symbolEffect, numericText, Binding.animation). Where cheap, emulate: subtitle cross-fade by
   `Text(x).id(x).transition(.opacity)` in a lone-child ZStack (fix 2); toggle-revealed rows by `withAnimation` in `.onChange`.

10. **Haptics:** for `.impact(weight: .light)` slips, use `.selection` on Android (a light TICK, `SensoryFeedback.swift:70-72`) so a
    near-miss doesn't buzz like an error.

### Unverified / for a person check
- Whether the iOS flips (FlashCardView, PrepositionCard) also show the new face from frame 0. By the code they do: the Bool flips at
  once and SwiftUI's `rotation3DEffect` is a per-view 3×3 projection. A slow-motion iOS recording against the Pixel would settle how much of
  the "text spins separately" complaint is Android-specific (camera distance, EaseInOutBack) and how much is shared.
- Compose `cameraDistance` units vs Skip's `size/65` approximation. Measure a mid-flip screenshot on the Pixel.
