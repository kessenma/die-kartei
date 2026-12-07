# Die Kartei: navigation and information-architecture research brief

Prepared 7 Dec 2026 to inform the Home + Library redesign. Each claim from an outside source carries a numbered citation; the Sources list at the end comes from the citation ledger. "[unverified]" marks things I could not confirm in a fetched source. Method notes: Babbel's help centre blocks scripted fetches (Cloudflare), so the Babbel and Busuu help-centre text below comes from search-engine excerpts of those pages, not a full page read. Apple developer pages were read through Apple's JSON documentation endpoint.

## Executive summary

- **Comparable apps put the next lesson on one tab and gather everything else on a second tab.** Duolingo (Home path + Practice tab), Babbel (Learn + Practice), Speak (Course + Practice), Headspace (Today + Explore) and LingQ 7 (Home + Explore) all do this.[1][5][16] Headspace dropped its per-category tabs because its user research favoured a single Today tab, and the categories moved into Explore.[25]
- **The "extras" tab is usually grouped by skill.** Babbel's Practice tab has four groups: Vocabulary, Listening, Speaking and Grammar.[5] Duolingo's Practice tab offers Mistakes, Words, Speak and Listen, and also brings back Stories, Radio and Adventures.[1] This maps closely onto Die Kartei's Hören / Schreiben / Speaking / Reading tiles.
- **Apps with a lot of user-created content have a separate Library holding only that content.** Apple Books keeps Home ("what you're reading now, suggestions, goals") apart from Library ("everything you own, plus collections").[32] Apple Music's Library has sections the user can edit.[31] Readwise Reader keeps Home, Library, Feed and Search fixed and lets users pin extra views.[18]
- **Platform guidance favours few tabs, never actions in the tab bar, and a sidebar for depth.** HIG: "Use a tab bar to support navigation, not to provide actions", avoid the overflow More tab, and use a tab bar that can turn into a sidebar for complex apps. If users can customise the tabs, keep the default set to five or fewer.[34] Material 3 allows 3–5 destinations in a navigation bar and switches to a rail on medium or larger windows.[42][43]
- **The app's iOS 26.2 deployment target allows all the modern APIs.** That covers `Tab`/`TabSection`, `.sidebarAdaptable` (a top tab bar on iPad that turns into a sidebar; always a sidebar on macOS) and a search tab via `Tab(role: .search)`. It also covers `tabBarMinimizeBehavior` and `tabViewBottomAccessory` from iOS 26.[37][38][40]
- **NN/g research supports this direction.** Hidden navigation roughly halves discoverability.[48] Deep hierarchies are harder to use unless shortcuts lead straight to lower levels.[46] Progressive disclosure that needs 3+ levels is a signal to simplify.[47] A page that only launches other pages (a navigation hub) costs an extra step each time and gives up prime space.[45] Duplicate entry points help when users genuinely expect an item in two places, but overused they become "extreme polyhierarchy".[55][56]
- **Recommendation to test first:** a "Today / Üben / Meins" split. Today is a session plan, Üben is a skill-grouped practice hub (absorbing the All Activities grid and the Grammar tab's entry), and Meins is a Library of user-created things only. Add a search tab, and use the iPad/Mac sidebar to show the full tree. Validate with a tree test before building.[51]

---

## 1. How comparable apps structure top-level navigation

### 1a. Language-learning apps

| App | Tabs (as documented) | "My content" vs "things to do" | How secondary features surface |
|---|---|---|---|
| **Duolingo** | Bottom bar: Home (path), Practice (dumbbell), Leaderboard (shield), Quests (chest), Profile (face), plus a notifications (bell) icon. Further items sit behind a "•••" extended menu, and which icons show varies by device and course.[1][2] | Home is a single guided path. Stories were folded into the path instead of having their own tab.[3] There is no user-content library. Mistakes and Words are "collections" inside Practice.[2] | The Practice tab (made free Feb 2026) groups Mistakes / Words / Speak / Listen and revisits Stories / Radio / Adventures. Max-only Video Call and Roleplay reviews live there too.[1] A Feb 2026 refresh unified headers across tabs, tiered by "each tab's purpose".[4] |
| **Babbel** | Learn · Practice · Progress per the help centre;[6] a Speak tab was added Sept 2025.[8] (An older review listed Home/Review/Live/Explore, so the layout has changed over time.) | Learn = upcoming lessons on the path, plus "Ongoing topics" and started podcasts. "Show topics" at the bottom browses extra lessons.[5] | Practice is "organized into different skill areas: Vocabulary, Listening, Speaking, Grammar"; availability varies by language.[5] Podcasts, the Grammar Guide and Speak are reached from Practice on mobile.[7] Progress holds goal, courses, stats and challenges.[5] |
| **Busuu** | Learn · Community · Live · Review · Me (press-kit screenshots).[9] | Review holds Vocabulary and Grammar with Weak/Medium/Strong strength buckets and a "Your saved words" filter.[9][10] | The goal-based Study Plan (reason, target CEFR level, days, minutes per day) is buried under Me ▸ Settings.[11] This is a discoverability anti-pattern for a key feature. |
| **Memrise** | Home, Lessons and Profile tabs are named in the FAQ;[12] the full list is [unverified]. | Home shows "My Activities". Lessons holds the path and lets you switch "Wordlists" at the top.[12] | The new experience bundles everything into "My Lessons" sessions that mix vocab, pronunciation, video and AI chat. "My Words" is the personal dictionary.[13] |
| **AnkiMobile** | No tab bar. The deck list is the start screen; toolbar icons lead to stats, browser and preferences, and bottom buttons to Add/Export and Sync.[14] | It is entirely user content: decks *are* the navigation. | Tools are icons on the deck list. It is the opposite extreme from a curated app. |
| **LingQ 7 (Nov 2026)** | Mobile: Home + Explore are named; the Vocabulary screen was rebuilt. Full tab list [unverified].[15] | Home "brings together today's review, your progress and your playlist on one screen". Explore is "finding something new".[15] | On the web, the Library page has Review and Listen widgets beside lessons, so actions sit next to the content.[15] |
| **Speak** | Course (Home) + Practice (swipe left), plus a Free Talk tab.[16][17] | Home = a course path of speech bubbles; the next lesson pulses.[16] | Dec 2025: "Made for You" and "Jump In Lessons" moved off Home into Practice. FAQ: "Nothing's been removed… just reorganized under Course and Practice tabs."[16] |
| **Drops** | Home + Explore (others [unverified]).[20][21] | Home: resume the last topic and challenge at the top, then level-based suggestions.[20] | Explore added search plus browsing of 90+ categories / 800+ topics. "All our review tools are now in one place in the Explore tab" (Dojo, Favorites, Word Collection, Quiz).[21] |
| **Mondly** | Categories · Lessons · Statistics · Leaderboard · Shop (FAQ, undated).[22] | Categories is a map of 33 topics. Lessons shows per-lesson progress and has search.[22] | Daily lessons, weekly quizzes, chatbot lessons and professional lessons sit as content types inside the structure.[23] |
| **Clozemaster** | Tab list [unverified]; an "Account tab" was added recently.[24] | The dashboard has Today's Plan / Review all / Quick Play.[24] | "Make the dashboard yours! Turn Today's Plan, Review all and Quick Play on or off for each course." Pinned collections download offline.[24] |
| **Readwise Reader** | Mobile: Home, Library (sections: Books, Articles…), a Views icon and Account in the bottom bar.[18][19] | Home has the Daily Digest at the top. Library = the user's documents.[19] | Home, Library, Feed and Search are fixed. Other views can be pinned, unpinned and reordered.[18] |

### 1b. Non-language multi-feature apps

| App | Tabs | Split | Secondary features |
|---|---|---|---|
| **Headspace** | Today · Explore · Profile[25][64] | It used to have tabs per category (meditation, focus, movement, sleep). User research led to one Today tab that gives "one-tap access to activities… for morning, afternoon, and night… without bringing up specific categories".[25] | Explore is "the gateway to that vast bank of content — including those former category-based parts of the core navigation… simplicity at the surface… incredible depth underneath."[25] |
| **Apple Fitness (iOS 18)** | Summary · Fitness+ · Sharing [unverified]; the Fitness+ area has For You / Explore / Library / Search[26] | Summary is a card dashboard the user can rearrange.[26] | "Edit Summary" lets you add, remove and reorder cards.[26][27] |
| **Apple Music** | Home · New (renamed from Browse in iOS 18) · Library · Search (Radio [unverified])[30][31] | Home = recommendations "tailored for you"; Library = your own music.[31] | Library categories are editable ("Edit Sections").[31] New is a personalized feed edited by curators.[30] |
| **Apple Books** | Home · Library · Book Store · Audiobooks · Search[32] | Home: currently reading, suggestions, want-to-read, reading goals. Library: everything owned or added, plus Collections.[32] | Collections (Want to Read, Samples, Finished, custom) live inside Library.[32] |
| **Apple Podcasts (iOS 18)** | Home · Browse · Library · Search[33] | Home: You Might Like, More to Discover, Shared with You.[33] Library: followed shows. | Browse = editorial; Search with no query shows featured categories.[33] |
| **Notion mobile** | An always-present bar: Home · Search · Inbox · New page[28] | Home lists Shared / Private / Favorites, matching the desktop sidebar.[28] | Here the "create" action sits in the bar, which HIG advises against for iOS. A 2026 Reddit thread reports Home was later removed from the bar ([unverified] whether that is current).[29] |

**Takeaways for Die Kartei**

1. Nearly every app separates **"continue / today"** from **"browse everything"**, and gives each its own tab.[1][5][25]
2. **"My stuff" becomes its own tab only when users create or collect a lot of it** (Books, Music, Podcasts, Reader, Anki). Die Kartei qualifies: decks, chats, stories, phrases, essays, course notes, songs.
3. Practice and extras hubs are **grouped by skill**, not by feature name.[1][5]
4. Apps that redesign **move features rather than delete them, and say where they went** (Speak's "Previously on Home → Now in Practice" table).[16]

---

## 2. Platform guidance

### Apple HIG: tab bars (updated for Liquid Glass Jul/Dec 2025, terminology Jun 2026)[34]
- "Use a tab bar to support navigation, not to provide actions… If you need to provide controls that act on elements in the current view, use a toolbar instead."[34]
- "Avoid overflow tabs… the trailing tab becomes a More tab… The More tab makes it harder for people to reach and notice content on tabs that are hidden."[34]
- "Don't disable or hide tab bar buttons, even when their content is unavailable… If a section is empty, explain why."[34]
- "Use single words whenever possible" for labels.[34]
- iPadOS: "If your app is more complex, you can provide the option to convert the tab bar to a sidebar." If users can customise tabs, "aim for a default list of five or fewer to preserve continuity between compact and regular view sizes."[34]
- iOS: the tab bar floats on Liquid Glass. It can minimise on scroll with an attached accessory (e.g. the Music MiniPlayer), and "can include a dedicated search tab at the trailing end."[34]
- Note: the current HIG text no longer states a hard "max 5 on iPhone". The five-or-fewer figure appears in the customisation guidance, and the overflow "More" tab is the practical ceiling.[34]

### Apple HIG: sidebars[35]
- "Consider using a tab bar first… If you need to expose more areas than fit in a tab bar, the tab bar's convertible sidebar-style appearance can provide access to content that people use less frequently."[35]
- "In general, show no more than two levels of hierarchy in a sidebar." Let people customise sidebar contents where possible.[35]

### SwiftUI APIs (available at the app's iOS 26.2 target)
- `TabView` + `Tab` + `TabSection`: a TabSection declares a secondary tab hierarchy. With `.sidebarAdaptable`, sections appear in the iPad sidebar. On iPhone the secondary tabs appear in the bottom bar without the section header.[37]
- `.sidebarAdaptable`: iPadOS shows a top tab bar that can turn into a sidebar, iOS a bottom bar, macOS/tvOS always a sidebar.[38] This could give the Mac app a full feature tree for free, while iPhone stays at 4–5 tabs.
- `Tab(role: .search)` gets the default title and icon and is pinned to the trailing edge.[37] "If no tabs are specified as the search tab, the tab view will apply search to all tabs."[39] On iOS 26, selecting it replaces the tab bar with a search field. On iPad and Mac the field appears centred above browsing suggestions.[40]
- HIG search: the *standard* search tab opens a landing page suited "to provide suggestions, promote discovery, and encourage exploration". The *button* style jumps straight to the keyboard.[36] For Die Kartei, a standard search tab could double as a list of "all activities".
- iOS 26: `.tabBarMinimizeBehavior(.onScrollDown)` and `.tabViewBottomAccessory` (a view that sits above the bar and moves inline when the bar minimises).[40][41] A "Continue: Deck X · 12 due" accessory is a possible use.
- `TabViewCustomization` lets users reorder or hide tabs and sidebar items (the HIG's Music example pins a playlist).[34]

### Material 3 / Android (relevant to the Skip port)
- Navigation bar: "three to five destinations"; each needs an icon and label, and one is always active.[42] "Use navigation for distinct pages and tabs for related content within a page."[42]
- Navigation rail: 3–7 items when collapsed, for medium (600–839 dp) and larger windows. With more than five destinations, consider a modal expanded rail. Never show a rail and a bar at the same time.[43]
- Compose `NavigationSuiteScaffold` switches bar ↔ rail by window size class.[44] It is the Android counterpart of `.sidebarAdaptable`.

---

## 3. UX research (mostly NN/g)

**Hub-and-spoke / Home as launcher.** "The navigation hub is a page (usually the homepage) that lists all the navigation options… devotes the homepage exclusively to navigation (at the expense of content), and incurs an extra step (back to the hub) for each use." It "can work well in task-based… apps, especially when users tend to limit themselves to using only one branch… during a single session."[45] Die Kartei's "All Activities" grid is a hub of this kind, sitting inside a tab bar. That suits single-purpose sessions but costs a step every time.

**Tab bars vs hidden navigation.** Tab bars suit "relatively few navigation options. If your site has more than 5 options, it's hard to fit them."[45] In NN/g's quantitative study, "discoverability is cut almost in half by hiding a website's main navigation". On mobile, hidden navigation was used in 57% of cases vs 86% for combination (visible + more) navigation.[48] Recommendation: "Use visible navigation options (if you have only 4-5 top-level choices)."[49]

**Depth vs breadth.** "Content is more discoverable when it's not buried under multiple intervening layers. All other things being equal, deep hierarchies are more difficult to use."[46] Few categories per level make labels "more generic and, thus, more confusing". For deep trees, "it's critical to provide alternative navigation options: shortcuts that lead directly to lower levels."[46] Die Kartei's 3–5 levels fall in that territory.

**Progressive disclosure.** "Initially, show users only a few of the most important options." Research says novices "understand a system better when you help them prioritize features". "If you have so many features that you need 3 or more levels, consider simplifying your design… Use traditional techniques like card sorting to get the grouping right."[47] Frequency-of-use statistics should set the split.[47]

**Feature richness ("kitchen-sink").** "The more engaged users are, the more features an application can sustain. But most users have low commitment." More features mean busier screens, bigger menus and more decision time.[53] "Featuritis can be an exhausting disease for users"; buyers are drawn to long feature lists but choose more easily among fewer options.[54]

**Duplicate entry points (polyhierarchy).** Listing an item under two parents helps when users split on where it "belongs" (Target put Nintendo Switch under both Video Games and Electronics, but not under Toys).[55] Overused, it becomes "Extreme Polyhierarchy": "numerous weak categories and listing products multiple times".[56] "Too Many Navigation Techniques… you don't get the sum of each technique's benefits. You get a mess."[56] Made-up labels hurt findability.[56] (Die Kartei mixes German and English labels: Phrasen, Spiele, Hören, Beruf.)

**Findability vs discoverability; testing.** Findability means users can find what they know exists. Discoverability means they come across what they did not know about.[52] "Card sorting is used to generate ideas for an IA while tree testing is used to evaluate IA options."[51] Tree tests ask users to find features in a text-only hierarchy (Treejack and similar tools).[51] NN/g lists four methods to tell whether a failure comes from the IA or the UI.[52]

**Recognition over recall / recents.** "Providing access to the pages recently visited… can help users resume tasks that they left incomplete and that may have difficulty recalling."[50] Memory activation depends on practice, recency and context,[50] which supports Recents and Continue rows over making users remember where a feature lives.

**Personalisation vs customisation.** Personalisation is done by the system and customisation by the user.[57] There are "countless tales of companies investing heavily in customization only to find that users rarely — if ever — customize".[58] "People usually stick with defaults."[59] Implication: make the default Today plan good, and treat pin/edit as a power-user extra.

**Onboarding.** "Skip onboarding whenever possible." Deck-of-cards tutorials "didn't improve task performance". The useful kind is customisation that changes what the user sees, not visual themes.[59]

**Subnavigation.** NN/g compares accordions, sequential menus, section menus and category landing pages for mobile subnavigation. The right one depends on how many lower-level categories exist and how users move.[63] A missing category landing page is listed among the top IA mistakes.[56]

---

## 4. Learning-app-specific organisation

**By skill.** Babbel's Practice tab is organised by Vocabulary / Listening / Speaking / Grammar.[5] Duolingo's Practice tab uses Mistakes / Words / Speak / Listen.[1] The CEFR Companion Volume "replaces the traditional model of the four skills (listening, speaking, reading, writing), which has increasingly proved inadequate", moving to four modes: reception, production, interaction and mediation.[60][61] For labels, the four skills are what learners recognise. The CEFR modes are a useful check (e.g. the AI conversation partner is *interaction*, separate from speaking drills).

**By goal or level (CEFR).** Busuu's Study Plan asks why you are learning, the target proficiency level, study days, time and minutes per day (5–30), then gives an estimated completion date.[11] Duolingo's onboarding asks for the course, why you are learning, a daily goal and where to start.[62] Babbel's Learn tab suggests a level check to new starters.[5] Level-based recommendations appear in Drops' Home.[20]

**By session ("today's plan").** Headspace's Today tab is the clearest case: activities by time of day, no categories.[25] Clozemaster's Today's Plan has editable daily totals, per-collection settings and reordering, and can be switched off per course.[24] LingQ 7's Home holds "today's review, your progress and your playlist".[15] Duolingo's path is the extreme version: practice and stories are built in, so learners don't have to decide.[3]

**By content type.** Mondly groups by topic categories plus content types (daily lessons, chatbot lessons, professional lessons).[22][23] Drops' Explore browses 90+ categories.[21] Content-type grouping is how Die Kartei's Library segments work today (Decks / Chats / Reading / Phrases).

**Handling a growing feature set without overwhelming beginners**
- *Move into a hub, keep the path clean:* Speak moved "Made for You" and "Jump In" off Home into Practice.[16] Headspace moved its categories into Explore.[25]
- *Show only what applies:* Duolingo and Babbel show Practice items only when the course supports them ("availability… depends on the language").[1][5] HIG warns against *hiding tabs*, but hiding rows *within* a hub is fine.[34]
- *Pins and favourites:* Busuu "Your saved words";[10] Drops Favorites;[21] Readwise pinned views;[18] Clozemaster pinned collections.[24]
- *Editable dashboard:* Apple Fitness "Edit Summary";[26] Clozemaster toggles per course.[24] (Expect few users to use it.[58])
- *Unlockables:* I found no primary source of a major language app *unlocking navigation destinations* over time. Duolingo gates by course and subscription tier rather than by learner progress.[1] [unverified] as a pattern in this category.

---

## 5. Patterns worth prototyping for Die Kartei

Current state: 4 tabs (Home, Grammar, Library, Settings). Home = For You + an All Activities tile grid (~10 categories). Library = Decks / Chats / Reading / Phrases. Features sit 3–5 levels deep, and Home overlaps Library.

### P1. "Heute / Üben / Meins" split (Today · Practice · My stuff)
Tabs: **Heute** (session plan + continue), **Üben** (all activities grouped by skill, including the Grammar course), **Meins** (Library: only things the learner made or saved), **Suche** (search role), with **Settings** moved to a toolbar or profile button. Model: Headspace Today/Explore,[25] Babbel Learn/Practice,[5] Apple Books Home/Library.[32]
- Pros: one clear rule per tab ("do now" / "find anything" / "my things"), which removes the Home–Library overlap. It matches the competitor norm and keeps four content tabs plus search. Settings is not a destination people visit often.
- Cons: the Grammar tab, the app's biggest course, loses its top-level slot, and current users relearn where things are. Speak-style "where did it go" notes are needed.[16] Moving Settings off the bar goes against what iOS users expect in some apps.

### P2. Skill-grouped practice hub replacing the All Activities grid
Sections: Wortschatz (decks, Phrasen, word games), Grammatik, Lesen (stories, songs), Hören (dictation, numbers, gist), Sprechen (AI partner), Schreiben (journal, handwriting sheets), plus "Kurs & Beruf" (Deutschkurs tracker, job prep). Each section header opens a category landing page.[63][56] Model: Babbel and Duolingo Practice.[1][5]
- Pros: labels learners recognise. It puts 15+ features one level below a tab, a flatter tree with specific labels.[46] It also maps onto CEFR reception and production.[60]
- Cons: some features cross skills (song translator = reading + listening; homework grading = writing + course). That needs restrained polyhierarchy (two parents at most), or it turns into the "extreme polyhierarchy" mistake.[55][56]

### P3. Today as a generated session plan, not a launcher
Today shows 3–5 cards: due cards → one grammar unit → one skill rotation (e.g. Hören today) → continue the last story or chat. It includes streak/level and a "Plan anpassen" sheet. Model: Clozemaster Today's Plan (editable totals, toggles),[24] Headspace Today,[25] LingQ 7 Home.[15]
- Pros: beginners get one next step without having to learn the IA. It brings features to the surface by rotating them, which helps discoverability.[52]
- Cons: the plan needs logic and tuning (what counts as "due" for essays or homework?). A bad plan feels prescriptive. Power users want direct access, so it needs a "Mehr üben" link to Üben.

### P4. Library = user content only, with editable sections and pins
Meins holds Decks, Chats, Stories, Songs, Journal entries, Kursnotizen, Arbeitsblätter, Phrasen and Bewerbungen. The visible segments come from an editable list (Apple Music "Edit Sections"[31]) and the top has "Angeheftet" (pinned). Activities that create content (start a chat, generate a story) live in Üben/Today, while the *results* live here.
- Pros: one home for every artifact, which ends the "is it in Home or Library?" question. It scales as features grow, and pins aid recognition.[50]
- Cons: nine content types is too many for a segmented control, so it needs a list of type rows or chips. Users may expect "Chats" to be a place to *start* a chat as well, so add a + per section.

### P5. Search tab as the universal "find any feature or item"
`Tab(role: .search)` with a *standard* landing page listing every activity A–Z, grouped by skill, plus recent items. Results search both features ("Diktat") and content (deck names, story titles, phrases).[36][37][40]
- Pros: a findability backstop for a deep tree.[46] It is cheap on iOS 26 and pinned at the trailing edge by the system.[37] The A–Z list replaces "All Activities" without a hub tab.
- Cons: it needs a feature index with synonyms (EN/DE: "dictation" ↔ "Diktat"). Users are poor at writing queries, so it cannot replace navigation.[45] The Android side needs its own build.

### P6. iPad/Mac sidebar with the full tree (`.sidebarAdaptable` + `TabSection`)
iPhone keeps 4 tabs plus search. On iPad (sidebar mode) and Mac, the sidebar shows TabSections: Heute; Üben ▸ (Wortschatz, Grammatik, Lesen, Hören, Sprechen, Schreiben, Kurs & Beruf); Meins ▸ (Decks, Chats, Stories…). Two levels at most.[35][37][38] On Android, use `NavigationSuiteScaffold` bar ↔ rail.[44]
- Pros: large screens get breadth (every skill one click away) without crowding the phone. Users can customise the sidebar (`TabViewCustomization`).[34][35] The Mac target gets a native sidebar automatically.[38]
- Cons: two navigation models to keep consistent. HIG warns sidebar selections must not change the current tab unexpectedly.[35] It needs testing on Pencil-heavy iPad flows, where full screen matters.

### P7. "Weiter" bottom accessory + Recents
iOS 26 `tabViewBottomAccessory` shows the single most relevant resume item (e.g. "Weiter: Kapitel 3 · Die Verwandlung" or "12 Karten fällig"). The bar minimises on scroll in long lists.[40][41] Each hub also gets a "Zuletzt benutzt" row.[50]
- Pros: resuming takes one tap from any tab, and it relies on recognition rather than recall.[50] It uses space that is new in the iOS 26 design.
- Cons: HIG's example is a media player, and an always-on accessory may read as clutter. It is iOS 26 only, so Android needs its own equivalent. Choosing *which* item to show needs a rule.

### P8. Goal and level picker that sets the default view
Onboarding (and Settings) asks: level (A1–C1), why you're learning (course/class, exam, job, travel, fun), and minutes per day. The answers decide which Üben sections expand by default, what Heute rotates, and whether the "Deutschkurs" and "Beruf" sections show at the top or collapse. Model: Busuu Study Plan,[11] Duolingo onboarding.[62]
- Pros: a beginner sees about 4 relevant sections instead of 10+. This is personalisation, which needs no user effort.[57] Kurs and Beruf are niche, so they don't crowd everyone else.
- Cons: wrong guesses hide features. Keep everything reachable in Üben and Search, and don't hide *tabs*.[34] Onboarding adds friction, so keep it short and skippable.[59]

### P9 (lower priority). Show what applies + "Neu" badges in hubs
Rows the learner can't use yet (e.g. handwriting sheets on iPhone without Pencil, Mac-only model features) collapse into a "Mehr" disclosure instead of showing at full weight. Newly shipped features get a one-time "Neu" tag in Üben, not a tab badge (HIG reserves badges for critical information).[34]
- Pros: progressive disclosure based on actual capability.[47] New features get discovered without onboarding screens.[59]
- Cons: it is extra logic to keep up to date. Explain empty or unavailable states instead of hiding them silently.[34]

### Suggested validation (before building)
1. **Open card sort** (15–20 participants) of ~35 feature cards to check P2's skill groups.[51]
2. **Tree test** comparing the current IA with P1+P2+P4, on tasks like "find the dictation exercise", "open the notes from your last class" and "translate a song". Measure success and directness.[51][52]
3. Check DEBUG analytics or on-device usage counts per feature to set Today and Üben order (frequency of use decides the initial split).[47]

---

## Not verified / gaps
- Exact current tab lists for Memrise, LingQ 7 mobile, Drops, Clozemaster and Apple Fitness (iOS 18+) were not confirmed from a primary page. Apple Music's Radio tab was not confirmed in the fetched Apple Support text.
- Babbel and Busuu help-centre text was read from search-engine excerpts (the pages block scripted access), not a full page.
- The Mondly FAQ is undated and may describe an older layout.
- No primary source found for language apps that *unlock* navigation destinations as the learner progresses.
- Notion's 2026 bar change is reported only on Reddit.
- I found no published usage data or A/B results on Home-vs-Library splits in language apps. Duolingo reports only "higher engagement across tabs" after its 2026 refresh.[4]

## Sources

[1] https://blog.duolingo.com/guide-to-duolingo-practice-hub — Duolingo: Practice any skill, any time in the Practice tab (Feb 2026)
[2] https://play.google.com/store/apps/editorial?id=mc_apps_editorial_user_education_duolingo_new_fcp&hl=en — Google Play editorial: Learn a new language with Duolingo
[3] https://blog.duolingo.com/new-duolingo-home-screen-design — Duolingo: Introducing the new learning path (2022)
[4] https://blog.duolingo.com/core-tabs-redesign — Duolingo: How we refreshed our core tabs (Feb 2026)
[5] https://support.babbel.com/hc/en-us/articles/25075048448274-New-app-interface — Babbel Help: New app interface
[6] https://support.babbel.com/hc/en-gb/articles/360029715892-Using-the-Babbel-app-on-a-mobile-device — Babbel Help: Using the Babbel app on a mobile device
[7] https://support.babbel.com/hc/en-gb/articles/360037561672-Getting-started — Babbel Help: Getting started
[8] https://www.babbel.com/press/en-us/releases/babbel-speak — Babbel press: Introducing Babbel Speak (Sep 2025)
[9] https://www.busuu.com/press/_03-links/all-about-busuu.pdf — Busuu press kit: All about Busuu
[10] https://help.busuu.com/hc/en-us/articles/16941990776593-How-can-I-review-my-vocabulary — Busuu Help: How can I review my vocabulary?
[11] https://help.busuu.com/hc/en-gb/articles/16097312171153-What-s-a-Study-Plan-How-do-I-make-one — Busuu Help: What's a Study Plan?
[12] https://explore.memrise.com/help — Memrise Help FAQ
[13] https://explore.memrise.com/new-experience — Memrise: New Experience Info Hub
[14] https://docs.ankiweb.net/ankimobile/deck-list — AnkiMobile Manual: The Deck List
[15] https://www.lingq.com/blog/lingq-7 — LingQ 7.0: What's New (Nov 2026)
[16] https://help.speak.com/en/articles/11430473-explore-your-new-home-screen — Speak Help: Explore Your New Home Screen (Dec 2025)
[17] https://www.speak.com/blog/winter-2025 — Speak: Winter 2025 release
[18] https://docs.readwise.io/reader/docs/faqs/navigation — Readwise Reader Docs: Navigation
[19] https://docs.readwise.io/reader/llms.txt — Readwise Reader documentation index
[20] https://languagedrops.com/blog/welcome-to-your-brand-new-home — Drops: Welcome to Your Brand New Home (2023)
[21] https://languagedrops.com/blog/introducing-the-drops-explore-tab — Drops: Introducing the Explore tab
[22] https://www.mondly.com/faq/main-app-sections — Mondly FAQ: main app sections
[23] https://www.mondly.com/faq/how-is-main-app-structured — Mondly FAQ: how is the main app structured
[24] https://apps.apple.com/us/app/clozemaster-vocabulary-builder/id1149199075 — Clozemaster App Store listing (version history)
[25] https://developer.apple.com/news/?id=fkfnhq8u — Apple Developer: Behind the Design: Headspace (2023)
[26] https://9to5mac.com/2025/01/02/apples-journal-and-fitness-apps-deserve-your-attention-heres-why — 9to5Mac: Journal and Fitness apps (Jan 2025)
[27] https://www.digitaltrends.com/phones/how-to-customize-the-apple-fitness-app-in-ios-18 — Digital Trends: Customize Apple Fitness in iOS 18
[28] https://www.notion.com/help/workspaces-on-mobile — Notion Help: Workspaces on mobile
[29] https://www.reddit.com/r/Notion/comments/1qtohxf/so_the_notion_mobile_app_has_no_home_button — r/Notion: mobile app has no home button anymore?
[30] https://artistsupport.cdn-apple.com/support/5487-ios-18-whats-new — Apple Music for Artists: iOS 18 what's new (Browse becomes New)
[31] https://support.apple.com/en-mn/guide/iphone/iph0138fb328/26/ios/26 — Apple Support: Play music on iPhone (iOS 26)
[32] https://spineshelf.app/apple-books-home-tab — Spine: What the Home tab in Apple Books shows vs Library
[33] https://support.apple.com/en-gb/guide/iphone/iph19bb8e705/18.0/ios/18.0 — Apple Support: Find podcasts on iPhone (iOS 18)
[34] https://developer.apple.com/design/human-interface-guidelines/tab-bars — Apple HIG: Tab bars
[35] https://developer.apple.com/design/human-interface-guidelines/sidebars — Apple HIG: Sidebars
[36] https://developer.apple.com/design/human-interface-guidelines/search-fields — Apple HIG: Search fields
[37] https://developer.apple.com/documentation/swiftui/enhancing-your-app-content-with-tab-navigation — SwiftUI: Enhancing your app's content with tab navigation
[38] https://developer.apple.com/documentation/swiftui/tabviewstyle/sidebaradaptable — SwiftUI: sidebarAdaptable
[39] https://developer.apple.com/documentation/swiftui/tabrole/search — SwiftUI: TabRole.search
[40] https://developer.apple.com/videos/play/wwdc2025/323 — WWDC25: Build a SwiftUI app with the new design
[41] https://www.donnywals.com/exploring-tab-bars-on-ios-26-with-liquid-glass — Donny Wals: Tab bars on iOS 26 with Liquid Glass
[42] https://m3.material.io/components/navigation-bar/guidelines — Material 3: Navigation bar guidelines
[43] https://m3.material.io/components/navigation-rail/guidelines — Material 3: Navigation rail guidelines
[44] https://developer.android.com/develop/adaptive-apps/guides/build-adaptive-navigation — Android: Build adaptive navigation (NavigationSuiteScaffold)
[45] https://www.nngroup.com/articles/mobile-navigation-patterns — NN/g: Basic Patterns for Mobile Navigation
[46] https://www.nngroup.com/articles/flat-vs-deep-hierarchy — NN/g: Flat vs. Deep Website Hierarchies
[47] https://www.nngroup.com/articles/progressive-disclosure — NN/g: Progressive Disclosure
[48] https://www.nngroup.com/articles/hamburger-menus — NN/g: Hamburger Menus and Hidden Navigation Hurt UX Metrics
[49] https://www.nngroup.com/articles/find-navigation-mobile-even-hamburger — NN/g: How to Make Navigation Discoverable on Mobile
[50] https://www.nngroup.com/articles/recognition-and-recall — NN/g: Memory Recognition and Recall in User Interfaces
[51] https://www.nngroup.com/articles/card-sorting-tree-testing-differences — NN/g: Card Sorting vs. Tree Testing
[52] https://www.nngroup.com/articles/navigation-ia-tests — NN/g: Low Findability and Discoverability
[53] https://www.nngroup.com/articles/feature-richness-and-user-engagement — NN/g: Feature Richness and User Engagement
[54] https://www.nngroup.com/articles/simplicity-vs-choice — NN/g: Simplicity Wins over Abundance of Choice
[55] https://www.nngroup.com/articles/polyhierarchy — NN/g: Polyhierarchies Improve Findability
[56] https://www.nngroup.com/articles/top-10-ia-mistakes — NN/g: Top 10 IA Mistakes
[57] https://www.nngroup.com/articles/customization-personalization — NN/g: Customization vs. Personalization
[58] https://www.nngroup.com/articles/customization-of-uis-and-products — NN/g: Customization of UIs and Products
[59] https://www.nngroup.com/articles/mobile-app-onboarding — NN/g: Mobile-App Onboarding
[60] https://rm.coe.int/cefr-companion-volume-with-new-descriptors-2018/1680787989 — Council of Europe: CEFR Companion Volume (2018)
[61] https://rm.coe.int/teacher-education-implications-and-opportunities-piccardo-/1680788b27 — Piccardo (CoE): CEFR/CV teacher education — four modes
[62] https://screenrove.com/duolingo/flows — Screenrove: Duolingo onboarding flow, step by step
[63] https://www.nngroup.com/articles/mobile-subnavigation — NN/g: Mobile Subnavigation
[64] https://pmc.ncbi.nlm.nih.gov/articles/PMC10986332/figure/F2 — JMIR mHealth 2024, Fig. 2: Headspace Today, Explore, Profile tabs
