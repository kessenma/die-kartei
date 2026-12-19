# Ziele · Learning goals

Design for a richer goal picker in Die Kartei. Draft, not in the repo yet. Answers Kyle's note on
NAVIGATION.md Q4 ("4 rows is fine, but I want a richer goal selection … depending on what a user
selects, this goal section should reflect that … adjust your goal after you pick one").

Wireframes: `wireframes/wireframes.html` (boards g1–g6), PNGs in `wireframes/png/`.
Decisions for Kyle: https://questions.diekartei.app/b/goals

Read against branch `nav-redesign` @ 59f20494 (HeutePlan.swift, FeatureCatalog.swift, TodayPlanner.swift,
OnboardingWizardView.swift, SyncDocuments.swift, docs-site start/einstellungen/fortschritt).

---

## 1. What the app has today

- **Onboarding** (`OnboardingWizardView`, `hasSeenOnboardingV2`): 3 steps. Willkommen → Dein Tutor
  (download offer) → Wo stehst du? (placement check, or "I already know my level"). No goal question.
- **Level**: `german.level` (A1–C1), synced through the learner settings record with
  `germanLevelSetAt` (last writer wins). Settings ▸ Your Level.
- **Tagesziel**: `dailyGoalMinutes` (5/10/15/20/30, default 10), Settings ▸ Gamification. Only drives the ring.
- **Heute ▸ Dein Plan** (`HeutePlan.build`, shared with Android): up to 3 of `TodayPlanner`'s Up Next
  intents in its fixed order (resume, class, Förderplan, worksheet redo, Goethe box, verbs, class words,
  due cards, weak grammar, easy round, Hör-Check, journal, chat), then one rotating skill slot
  (Hören, Lieder, Schreiben, Sprechen, Lesen, Spiele, Schreibblatt, one per day in turn). 4 rows.
- **Üben ▸ Ziele**: two "goal" rooms, Deutschkurs and Beruf (job ads, interview). Fixed order.
- **Content that already fits goals**: 23 conversation scenarios (café, bakery, restaurant, bar,
  transport, hotel, airport, doctor, pharmacy, flat viewing, bank, phone call, job interview, boss …),
  100 topic ideas for AI decks in 10 categories (Reisen, Essen & Trinken, Arbeit & Beruf …), Goethe
  word lists A1–B1, the Zahlen-Diktat (prices, times), job-ad reader + interview mode, Aufsatz prüfen,
  Schreibblatt (iPad Pencil; paper on iPhone, Mac and Android), Lieder, Geschichten, games.

So nothing knows *why* the learner is here. Every learner gets the same plan order and the same Üben.

## 2. What other apps do (short)

| App | What it asks | Does the answer change anything? |
|---|---|---|
| Duolingo | Why are you learning (7 answers: fun, career, travel, people, education, productive, other), how much you know (as can-do lines, not A1–C2), daily goal 5/10/15/20 min (Casual … Intense), start from scratch or find my level.[1][2] | Learners report the reason does not change the course.[3] The daily goal does drive the streak. 18 screens before first value.[2] |
| Babbel | Level and goal (travel, work, school, enrichment) at signup.[4] Since 2019 the motivation picks suggested courses: hobby, career, friends & family, travel, mental workout.[5] | Yes: suggested courses; travel and business content live in topic categories.[6] |
| Busuu | Study Plan: why you learn, target level, study days/time, minutes per day (5–30, 10 recommended), then an estimated finish date.[7] | Yes, but buried in Me ▸ Settings, paid tier only, one plan per account, and a new plan deletes the old one.[7] |
| Memrise | Positions itself for "people with a specific reason": exam, work, relationships, travel.[8] Scenarios were replaced by goal-based Wordlists; points were dropped ("points don't help you speak").[9] | Yes: wordlists per goal. |
| Speak | A conversational onboarding with the tutor that gathers goals ("Magic Onboarding"); personalisation changes a shared curriculum backbone rather than building one per user.[10] | Yes: lessons made for you. |
| Anki | No goals. The community fills the gap with deadline add-ons: pick a deck and an exam date, get a daily new-card number and a countdown.[11][12] | n/a |
| Lingoda | 5-minute CEFR placement test; courses framed by goal ("for work, study and your exam"); official exams booked separately.[13][14] | Course choice. |
| Goethe-Institut | A1–B1 Vocabulary Trainer app (by level);[15] free exam training per level online.[16] | n/a |

What seems to work:
- **Few one-tap questions**, levels described as things you can do (Duolingo), minutes 5–30 (Duolingo, Busuu).
- **The answer visibly changes what you see** (Babbel, Memrise, Speak). Asking and not using it reads as
  data collection (Duolingo's reason, per its users).
- **A date makes it concrete**: Busuu's finish date, Anki's deadline add-ons.
- **Content customisation belongs in onboarding; tutorials don't** (NN/g: "skip onboarding whenever
  possible", but picking language and level is the kind that makes the app useful).[17]
- Specific goals beat vague ones in goal-setting research (Locke & Latham).[18]

What doesn't:
- Long flows before the first exercise (Duolingo's 18 screens).
- The goal hidden in Settings, one plan only, changing it wipes it (Busuu).
- Hiding features from people who picked "wrong" (our own research.md P8: never hide tabs).

## 3. Exams and industries that shape a goal

| Exam | Levels | What it weighs | What that means for the plan |
|---|---|---|---|
| Goethe-Zertifikat A1–C2 | A1 (Start Deutsch 1) … C2 | 4 modules (Lesen, Hören, Schreiben, Sprechen), each out of 100, each passed alone at 60; no compensation. B1: Lesen 65 min, Hören ~40, Schreiben 60, Sprechen ~15 in pairs.[19][20] | Train the **weakest** module most; all four count equally. |
| ÖSD Zertifikat B1 | A1–C2 | Same 4 modules, built with the Goethe-Institut, taken singly or together.[21] | Same as Goethe. |
| telc Deutsch B1 (Zertifikat Deutsch) | A1–C1 | Written 225 points (reading, **Sprachbausteine** = grammar/vocab gaps, listening, a letter) + oral 75; 60% needed in each part.[22] | Grammar matters more than in Goethe (gap tasks); oral must pass alone. |
| DTZ (Deutsch-Test für Zuwanderer) | A2–B1 | Hören+Lesen, Schreiben (a letter), Sprechen. B1 needs Sprechen **plus** one of the other two. 12 everyday fields (Ämter, Arbeit, Wohnen, Gesundheit …).[23][24] | Speaking first; everyday-life topics. |
| TestDaF | B2–C1 (TDN 3–5) | 4 sections reported separately; most degrees want TDN 4 in all four, so the weakest section is your result. Writing = describe a graph + argue.[25][26] | Balance, academic topics, graph writing. |
| DSH | DSH-1/2/3 | Written (lecture listening, specialist text, academic grammar structures, own text) then oral; DSH-2 needed for most degrees.[27] | Lecture listening, academic grammar. |
| telc Deutsch B1·B2 Pflege / Goethe-Test PRO Pflege | B1–B2 | 4 skills with care tasks (handover, care plans, phone messages). The nursing licence needs B2.[28][29][30] | Care vocabulary + speaking at work. |

Industries:
- **IT**: about half of software/IT ads in Germany are open to English speakers (vs 16% of all ads),[31]
  and on one IT job board 964 of 1,581 ads required German.[32] German matters most for the interview,
  the ad itself and the team around you: vocab + reading ads + interview speaking. That's Kyle's case.
- **Pflege / healthcare**: regulated; B2 for the licence, a specialist exam in some states; only 9% of
  healthcare ads open to English speakers.[28][31]
- **Engineering**: the title "Ingenieur" needs recognition; no fixed language level by law.[33]
- **Hospitality**: guest talk from day one; ordering, complaints, numbers. Overlaps with travel content.

## 4. The goal list

Eight main goals on one screen (2×4 grid), plus three "about you" switches that are not goals.

| Goal | One line | Pushes |
|---|---|---|
| **Von Null an** · From zero | The basics, step by step, no tutor needed. | Goethe A1 words in small sets, phrases, der/die/das, Zahlen, short dialogues |
| **Für den Beruf** · For work | Words and talk for your field (pick it: IT, Pflege, Technik, Gastro, Büro, Handwerk, other). | Your field's words (decks, Schreibblatt), job ads, interview, formal Sie |
| **Reisen & Alltag** · Travel | Café, Bäckerei, market, restaurant, train, hotel. | Phrases, scenario chats, numbers/prices, listening |
| **Prüfung** · Exam | Goethe, telc, ÖSD, DTZ, TestDaF, DSH (+ level, optional date). | The exam's skill mix, weakest module first, countdown |
| **Leben in Deutschland** · Moving here | Amt, Wohnung, Arzt, Bank, Briefe. | Everyday-life scenarios, formal letters, DTZ fields |
| **Studium** · University | Lectures, papers, seminar talk. | Text/Link reading, listening, essay writing, TestDaF/DSH |
| **Familie & Freunde** · People | Talk with a partner, family, friends. | Conversation, listening, du, songs |
| **Aus Spaß** · For fun | Songs, stories, games, no pressure. | Lieder, Geschichten, Spiele, light review |

"About you" (step 3, all optional):
- **Ich bin in einem Deutschkurs** → Deutschkurs gets pushed (the app already notices courses).
- **Deutsch ist nicht meine erste Fremdsprache** (+ which: English, Dutch, Spanish …) → faster pace, false
  friends, fewer basics. Kyle's "second or third language" fits better here than as a goal: it says
  *how* someone learns, not *what for*, and it combines with any goal.
- **Ich frische auf** (had German before) → suggests the placement check, review-heavy first weeks.

Secondary interests: up to 3 chips (Wortschatz, Handschrift, Grammatik, Hören, Sprechen, Lesen, Lieder,
Spiele). They add weight on top of the main goal.

## 5. What a goal changes

Nothing is ever hidden. A goal changes order, weight and suggestions.

**Heute ▸ Dein Plan (still 4 rows)**
1. **Row 1: what's due.** Resume, class, worksheet redo, due cards, Goethe box: unchanged, never pushed
   down by a goal (spaced repetition is time-sensitive).
2. **Row 2: Für dein Ziel.** One goal anchor a day, rotating through the goal's list (IT: Schreibblatt
   with IT words, a job ad, the interview, an IT deck; Travel: a phrase pack, a café/bakery chat, prices
   heard once; Exam: the weakest module's task).
3. **Row 3: the planner's next item, re-ranked by the goal.** Intents sorted by their skill's weight;
   ones at weight 0–1 (grammar for Kyle) come through on about 2 days a week instead of daily.
4. **Row 4: the skill slot, weighted.** Instead of one-a-day in turn, a cycle as long as the weights'
   sum where each skill appears as often as its weight (smooth weighted round robin on the day index,
   so every device picks the same). The goal decides what the skill opens: Lesen → a job ad for IT, a
   menu/sign text for travel, an exam Lesen part for Prüfung. Kyle's cycle (13 days): Wortschatz 4,
   Handschrift 3, Sprechen 2, Lesen 2, Hören 1, Schreiben 1, Grammatik 0.

Each goal row says why it's there ("Für dein Ziel"). Minutes/day scales the rows (8 vs 15 words on the
Schreibblatt), not the row count.

**Üben**: a "Für dein Ziel" strip of 3–4 tiles on top; sections ordered by the goal's weights; a small
goal dot on matching tiles. Search and every section stay.

**Suggested decks / packs**: on picking a goal, one "Start here" offer (IT: an IT-Grundwortschatz pack and
"make a deck from a job ad"; Travel: the café/market phrase packs; Exam: Goethe words for the exam level).

**Weekly targets** (phase 2): a small "Diese Woche" row on Heute: the goal's mix as counts
(e.g. Wortschatz 4/5, Handschrift 2/3, Sprechen 1/2, Grammatik 1/2), from minutes × weights. Counts,
not XP.

**Exam countdown**: with a date, Heute's goal pill reads "Goethe B1 · noch 85 Tage"; in the last 14 days
row 2 becomes timed exam-format tasks; after the date, one card asks "Wie lief's?" and offers the next
goal (e.g. B2, or Beruf).

**Strength** (one setting): Leicht (only row 4 weighted) · **Ausgewogen** (rows 2–4, recommended) ·
Stark (rows 2–4 and the planner's grammar/chat only when weighted in).

Weights (0–3, the presets; the learner can say Mehr/Normal/Weniger per skill):

| Goal | Wort | Hand | Gram | Hören | Spr | Lesen | Schr | Lieder/Spiele |
|---|---|---|---|---|---|---|---|---|
| Von Null an | 3 | 1 | 2 | 2 | 1 | 1 | 1 | 1 |
| Beruf (IT) | 3 | 2 | 1 | 1 | 2 | 2 | 1 | 0 |
| Reisen | 2 | 0 | 1 | 2 | 3 | 1 | 0 | 1 |
| Prüfung (Goethe) | 2 | 1 | 2 | 2 | 2 | 2 | 2 | 0 |
| Leben in D | 2 | 0 | 1 | 2 | 3 | 2 | 2 | 0 |
| Studium | 2 | 0 | 2 | 3 | 1 | 3 | 2 | 0 |
| Familie | 1 | 0 | 1 | 3 | 3 | 1 | 1 | 2 |
| Aus Spaß | 1 | 1 | 1 | 1 | 1 | 2 | 1 | 3 |

Kyle's own setup: Beruf ▸ IT ▸ Bewerbung + Im Job, Wortschatz **Mehr**, Handschrift **Mehr**, Grammatik
**Weniger**, 20 min. His Heute: due cards (IT deck) · Schreibblatt with 10 IT words · a job ad or the
interview · grammar about twice a week.

Handschrift on every device: iPad = Pencil Schreibblatt; iPhone, Mac, Android = the paper Schreibblatt
(print, write, mark), which exists today. Same feature, same row everywhere (no platform-only rule).

## 6. Onboarding and changing it later

New flow, max 5 screens, each with "Später":
1. Willkommen (exists)
2. **Dein Ziel**: the 8 tiles. One tap + Weiter.
3. **Details + Zeit**: only what the goal needs (Beruf: field + what for; Prüfung: exam, level, date or
   "no date yet"), the minutes (5/10/15/20/30, writes the existing `dailyGoalMinutes`), the "about you"
   switches and interest chips. Ends with a preview "So sieht dein Tag aus".
4. Dein Tutor (exists; the goal can shape the pitch: Von Null an works without a download)
5. Wo stehst du? (exists; for Prüfung it suggests checking against the exam level)

Skip = no goal = today's plan exactly.

Existing users (Kyle included) never see the wizard again: Heute shows one card, "Neu: Wofür lernst du?",
with Ziel wählen / Nicht jetzt. Gone after either tap.

Changing it:
- **Settings ▸ Dein Ziel · Your goal**, first section with Your Level: main goal, details, exam date,
  minutes, Mehr/Normal/Weniger per skill, strength.
- **Heute**: the goal pill under the title opens a sheet (switch goal, edit, "Mehr Einstellungen").
- Changing keeps every deck, chat and streak; only the steering changes. Old goals are kept in a short
  history so "back to my old goal" is one tap.

## 7. Data model (core, Foundation-only, shared with Android)

New file `DieKarteiCore/…/Features/Goals/LearningGoal.swift` (+ `core_files.txt`):

```swift
nonisolated enum GoalKind: String, Codable, CaseIterable, Sendable {
    case basics, work, travel, exam, living, study, people, fun
}
nonisolated enum GoalField: String, Codable, CaseIterable, Sendable {      // for .work
    case it, care, engineering, hospitality, office, trades, other
}
nonisolated enum GoalExam: String, Codable, CaseIterable, Sendable {       // for .exam
    case goethe, telc, oesd, dtz, testdaf, dsh, carePflege
}
nonisolated enum PlanSkill: String, Codable, CaseIterable, Sendable {
    case wortschatz, handschrift, grammatik, hoeren, sprechen, lesen, schreiben, spass
}
nonisolated enum Emphasis: Int, Codable, Sendable { case less = -1, normal = 0, more = 1 }
nonisolated enum GoalStrength: String, Codable, Sendable { case light, balanced, strong }

nonisolated struct LearningGoal: Codable, Equatable, Sendable {
    var kind: GoalKind
    var field: GoalField?
    var fieldNote: String?              // "SAP Basis", free text
    var purposes: [String]              // "bewerbung", "imJob" …
    var exam: GoalExam?
    var examLevel: String?              // "B1"
    var examDate: Date?
    var interests: [PlanSkill]          // up to 3
    var emphasis: [PlanSkill: Emphasis] // learner's overrides
    var strength: GoalStrength = .balanced
    var inCourse: Bool = false
    var otherLanguages: [String] = []   // "en", "nl"
    var refreshing: Bool = false
    var setAt: Date
}

nonisolated enum GoalWeights {          // the table in §5, pure
    static func weights(for goal: LearningGoal) -> [PlanSkill: Int]
}
nonisolated struct GoalAnchor: Equatable, Sendable {   // one "Für dein Ziel" row
    let id: String; let featureID: String; let title: String; let subtitle: String
    let systemImage: String; let minutes: Int; let deckHint: String?
}
nonisolated enum GoalPlan {
    static func anchors(for goal: LearningGoal, context: GoalContext) -> [GoalAnchor]
    static func anchor(dayIndex: Int, goal: LearningGoal, context: GoalContext) -> GoalAnchor?
    static func rank(_ recs: [TodayRecommendation], goal: LearningGoal) -> [TodayRecommendation]
    static func weightedSkill(dayIndex: Int, weights: [PlanSkill: Int],
                              excluding: Set<HeuteSkill>) -> HeuteSkill
    static func daysLeft(until: Date, from: Date, calendar: Calendar) -> Int?
}
```

`GoalContext` carries what the view knows (has an IT deck? a job ad? the tutor? a Pencil?) so anchors
that can't run fall back to the next one.

How HeutePlan takes it:

```swift
static func build(recommendations: [TodayRecommendation], dayIndex: Int, done: HeuteDoneLog,
                  cap: Int = 4, goal: LearningGoal? = nil, context: GoalContext = .none) -> [HeutePlanItem]
```

- `goal == nil` → today's output byte for byte (the existing tests pin it).
- With a goal: time-sensitive intents first, then the goal anchor (`Source.goal(GoalAnchor)`), then
  `GoalPlan.rank` of the rest, then `weightedSkill` for the slot. `HeuteSkill` stays the slot's type
  and gains `.wortschatz` (new words from the goal's deck/pack) and `.grammatik` (a quick round), used
  only by the weighted slot; the no-goal rotation keeps its explicit seven.
- The view maps `GoalAnchor.featureID` through the existing `FeatureDestination` (iOS) / route table
  (Android). The done log already stores rows by id, so goal rows tick like the others.

Storage and sync: `learner.goal` (JSON) + `learner.goal.history` in UserDefaults, carried by the learner
settings record like `germanLevel`/`germanLevelSetAt` (last writer wins on `setAt`). Android keeps the
same keys in its settings store. `dailyGoalMinutes` stays the minutes field (no second copy).

## 8. Content each goal needs that doesn't exist yet

| Content | For | Exists today | Effort |
|---|---|---|---|
| IT-Grundwortschatz pack (~300 words/phrases, B1–B2, articles, examples, checked with the Wiktionary validator) | Beruf ▸ IT | Kyle's own decks, AI topic decks, job-ad decks | M |
| IT interview question bank (~40 German questions + useful answers' chunks) for the interview mode | Beruf ▸ IT | interview mode (free-form) | S |
| Schreibblatt preset "10 words from your goal deck" | Beruf, any | Schreibblatt from any deck | S |
| Unterwegs phrase packs: Café, Bäckerei, Markt, Restaurant, Bahn, Hotel, Apotheke, Notfall (~25 each) | Reisen, Leben in D | scenarios (café, bakery, restaurant, transport, hotel …), AI topic decks | M |
| Amt/Wohnung/Arzt phrase pack + formal letter prompts | Leben in D, DTZ | scenarios (doctor, pharmacy, flat viewing, bank, phone call) | S–M |
| Exam blueprint table (modules, minutes, pass rules per exam) | Prüfung | — | S |
| Exam-format tasks: Lesen matching, Hören richtig/falsch heard once/twice, Schreiben prompts with the exam's points, Sprechen "gemeinsam planen" with the tutor. Our own items in the official format; never copy Modellsätze (link to the free official ones) | Prüfung | Hören room, Aufsatz prüfen, scenarios | M per exam (Goethe B1 first) |
| Timed mock (Modellsatz-style) | Prüfung | — | L |
| Beginner path "Erste Schritte" (works without the tutor) | Von Null an | Goethe A1 words, der/die/das, Zahlen | M |
| False friends EN–DE (~100) + cognate hints | other languages | — | S–M |
| Lecture listening + graph-description prompts | Studium, TestDaF | Text/Link reading, Aufsatz | M–L |
| Pflege / Technik / Gastro word packs | Beruf | AI topic decks | M each (needs a domain check) |
| Family scenarios (dinner with in-laws, kids, phone call home) | Familie | scenarios (small talk, plans, party) | S |

S ≈ a day, M ≈ a few days, L ≈ a week+ (agent time, incl. Android).

## 9. Phases

**Phase 1: goals that steer (no new content).** Core model + weight table + `GoalPlan` (pure, tested,
in `core_files.txt`); `HeutePlan.build(goal:)` with the nil path unchanged; onboarding steps 2–3;
Settings ▸ Dein Ziel; Heute goal pill + sheet + the one-time card for existing users; Üben "Für dein Ziel"
strip and section order; exam date countdown; sync field. Anchors use only what ships (Kyle's IT decks →
Schreibblatt, job ads, interview; scenarios; Goethe words; Aufsatz; Zahlen). iOS/iPad/Mac and Android
together. ~1–2 build agent runs.

**Phase 2: first content packs + weekly targets.** IT-Grundwortschatz, IT interview questions, the
Unterwegs packs (Café, Bäckerei, Markt, Restaurant first), the Schreibblatt goal preset, "Diese Woche" row.

**Phase 3: exam training.** Blueprints for all exams; Goethe B1 tasks in all four modules, then
telc B1 / DTZ; weakest-module tracking; the last-14-days mode; timed mock later.

**Phase 4: wider.** Leben in D pack, Studium, false friends, other fields (need someone from the field
to check), weights that learn from what the learner actually does and skips.

## 10. Open questions (on the board)

Board `goals`, 10 questions, recommendation first:
G1 the eight goals · G2 "second language" as a switch · G3 strength (Ausgewogen) · G4 Weniger/Normal/Mehr
per skill · G5 two new onboarding screens · G6 a one-time Heute card for existing users · G7 optional exam
date + countdown + last-14-days mode · G8 phase 1 = steering only · G9 first packs (IT, then Unterwegs) ·
G10 Settings row + Heute pill, weekly counts in phase 2.

## Sources

1. Screenrove, Duolingo onboarding flow (captured 2026-09-24): https://screenrove.com/duolingo/flows
2. UserOnboarding Academy, Duolingo onboarding screen by screen (2026-11-05): https://useronboarding.academy/onboarding-teardowns/duolingo
3. r/duolingo, "Do the reasonings matter?": https://www.reddit.com/r/duolingo/comments/1hbodj9/do_the_reasonings_matter/
4. Babbel, How Babbel works: https://www.babbel.com/how-babbel-works
5. Babbel Magazine, course overview update (2019): https://www.babbel.com/en/magazine/course-overview-update
6. Babbel Help, Finding the right course: https://support.babbel.com/hc/en-us/articles/360037498532-Finding-the-right-course
7. Busuu Help, What's a Study Plan?: https://help.busuu.com/hc/en-us/articles/16097312171153-What-s-a-Study-Plan-How-do-I-make-one
8. Memrise, llms.txt (who Memrise is for): https://www.memrise.com/llms.txt
9. Memrise, new experience: https://explore.memrise.com/new-experience
10. Latent Space, Speak: building an AI tutor around the learner: https://latent.space/reading/speak-personalized-language-learning/
11. AnkiWeb, Deadline Tracker add-on: https://ankiweb.net/shared/info/1337739605
12. AnkiWeb, Dynamic Deadline New Cards: https://ankiweb.net/shared/info/233119313
13. Lingoda, German level test: https://www.lingoda.com/en/german-level-test/
14. Lingoda, B2 course page: https://www.lingoda.com/en/p/german-b2-upper-intermediate/
15. App Store, Goethe-Institut Vocabulary Trainer: https://apps.apple.com/us/app/vocabulary-trainer/id556856424
16. Goethe-Institut, Exam training B1: https://www.goethe.de/en/spr/prf/ueb/pb1.html
17. NN/g, Mobile-app onboarding: https://www.nngroup.com/articles/mobile-app-onboarding/
18. Locke & Latham (2002), Building a practically useful theory of goal setting, American Psychologist 57(9): https://doi.org/10.1037/0003-066X.57.9.705
19. Goethe-Institut, Durchführungsbestimmungen B1: https://www.goethe.de/pro/relaunch/prf/de/Durchfuehrungsbestimmungen_B1.pdf
20. Myndaq, Goethe-Zertifikat format (timings, 60-point rule, from the Durchführungsbestimmungen): https://myndaq.com/blog/goethe-zertifikat-exam-format
21. ÖSD, Zertifikat B1: https://osd.at/en/portfolio-item/osd-zertifikat-b1-zb1/
22. telcexam.net, telc Deutsch B1 format (secondary; official page https://www.telc.net/en/language-examinations/certificate-exams/german/certificate-german-telc-german-b1/): https://telcexam.net/en/guides/telc-b1-exam
23. g.a.s.t., Der DTZ auf einen Blick: https://www.gast.de/de/forschung-entwicklung/entwicklung/auftraege/deutsch-test-fuer-zuwanderer-dtz/der-dtz-auf-einen-blick
24. Weiterbildungsportal RLP, DTZ (pass rule, parts): https://weiterbildungsportal-rlp.de/g4291
25. Goethe-Institut, TestDaF: https://www.goethe.de/ins/de/en/prf/testdaf.html
26. DeutschPass, TestDaF format (4×4): https://mydeutschpass.com/guides/testdaf-format
27. dsh.de, DSH structure and grades: https://www.dsh.de/en/dsh/
28. Alimun, German for nurses (B2 for the licence): https://alimun.com/blog/german-for-nurses-b1-b2
29. Goethe-Institut, Pflege exams (Goethe-Test PRO Pflege and telc B1·B2 Pflege): https://www.goethe.de/prj/dlp/de/magazin-sprache/22240675.html
30. Nursing in Germany, telc Deutsch B1·B2 Pflege: https://nursingingermany.com/telc-deutsch-b1-b2-pflege/
31. Qarera, English-speaking jobs in Europe 2026: https://www.qarera.com/reports/english-speaking-jobs-europe-2026
32. techport.io, English-speaking IT jobs in Germany: https://techport.io/en/guide/english-speaking-it-jobs-germany
33. Service Berlin, recognition as an engineer: https://service.berlin.de/dienstleistung/350441/pdf/en/
34. Die Kartei, docs/navigation/research.md P8 (goal and level picker) and [11] Busuu, [62] Duolingo.
