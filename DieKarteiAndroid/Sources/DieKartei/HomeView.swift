@testable import DieKarteiCore
import SwiftUI

/// The Home tab, as iOS's `HomeHubView`: "For You" (the tutor card, then Up Next from the shared
/// `TodayPlanner`) or "All Activities" (the category tiles and the wide Deutschkurs, Schreibblatt, Schreiben and Hören cards). The tiles,
/// rows, the Up Next card, the tutor card and the level card's rows are iOS's own views
/// (SharedViews). Only the categories Android has are tiled; iOS's This Week and Monatsbericht
/// aren't here yet.
struct HomeView: View {
    /// Grammar has its own tab, so its tile brings that tab forward instead of pushing a copy
    /// (what the iOS Home tile does too).
    let openGrammar: () -> Void
    /// The tutor card's "Get the teacher": Settings ▸ Model & Downloads, as on iOS.
    let openTutorModel: () -> Void

    /// Off = "For You", on = the tile hub. iOS's key and default.
    @AppStorage("home.showAllActivities") var showAllActivities = false
    /// PROTOTYPE (UI_POLISH.md Phase 8a): the For You order (`home.layout` in defaults.xml).
    @AppStorage(HomeLayout.key) var homeLayout: HomeLayout = .classic
    @State var tutors = TutorStore.shared
    @State var settings = LearnerSettings.shared
    @State var log = StudyLog.shared

    /// The categories with a screen on Android, in iOS's grid order. Batch isn't ported yet.
    static let categories: [ActivityCategory] = ActivityCategory.allCases.filter {
        $0 != .batch
    }

    /// iOS's Home rooms with no screen here yet, named in the Settings footer: the categories left
    /// out above, then iOS's wide cards other than Hören (their tiles' titles).
    static var roomsNotOnAndroid: [String] {
        ActivityCategory.allCases.filter { !categories.contains($0) }.map(\.title)
            + ["Zeichnen"]
    }

    /// The category tiles two by two, as iOS's two-column grid.
    var tileRows: [[ActivityCategory]] {
        stride(from: 0, to: Self.categories.count, by: 2).map {
            Array(Self.categories[$0..<min($0 + 2, Self.categories.count)])
        }
    }

    @ViewBuilder
    func categoryTile(_ category: ActivityCategory) -> some View {
        if category == .grammar {
            Button(action: openGrammar) {
                ActivityCategoryTile(category: category)
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink {
                ActivityCategoryDestination(category: category)
            } label: {
                ActivityCategoryTile(category: category)
            }
            .buttonStyle(.plain)
        }
    }
    /// iOS's inset, matching a grouped list's section cards.
    let hubInset: CGFloat = 20

    var body: some View {
        if showAllActivities {
            activityHub
        } else {
            forYouList
        }
    }

    // MARK: - For You

    var forYouList: some View {
        List {
            Section {
                modePicker
                    .listRowBackground(Color.clear)
            }
            if let nudge = tutorNudge {
                Section {
                    ModelNudgeBanner(content: nudge, status: tutors, onAction: openTutorModel)
                        .listRowBackground(Color.clear)
                }
            }
            if homeLayout.upNextFirst {
                TodaySection()
            }
            if settings.gamificationEnabled {
                LevelCardSection()
            }
            StreakCalendarSection(compact: homeLayout.compactStreak)
            WeekInReviewSection()
            // iOS's Monatsbericht, once there's a month of snapshots. Handed its note: SkipUI runs no
            // `.task` on a Group that starts out empty, and an empty section leaves a gap.
            if let note = MonthlyNoteBuilder.note(snapshots: ProgressSnapshotStore.document().snapshots) {
                MonthlyNoteSection(note: note)
            }
            if !homeLayout.upNextFirst {
                TodaySection()
            }
        }
        .navigationTitle("Home")
        .themedListScreen()
        // As iOS's Home: the goal, level and streak moments, checked on appear and whenever the
        // log grows (every check dedupes in `CelebrationCenter`).
        .onAppear { evaluateGamification() }
        .onChange(of: ExperienceService.totalXP(log.days)) { _, _ in evaluateGamification() }
    }

    func evaluateGamification() {
        CelebrationCenter.shared.evaluate(studyDays: log.days, manager: settings)
        // As iOS's Home: the journey's weekly snapshot (the Monatsbericht reads them).
        ProgressSnapshots.recordIfDue()
    }

    // MARK: - All Activities

    var activityHub: some View {
        ScrollView {
            VStack(spacing: 18) {
                modePicker

                if let nudge = tutorNudge {
                    ModelNudgeBanner(content: nudge, status: tutors, onAction: openTutorModel)
                }

                VStack(spacing: 14) {
                    // Rows of two rather than a LazyVGrid: inside this ScrollView the lazy grid
                    // took the scrolling over, so the page stopped scrolling and the wide cards
                    // below were squeezed into what was left of the screen.
                    VStack(spacing: 14) {
                        ForEach(tileRows, id: \.self) { row in
                            HStack(alignment: .top, spacing: 14) {
                                ForEach(row) { category in
                                    categoryTile(category)
                                        .frame(maxWidth: .infinity)
                                }
                                if row.count == 1 {
                                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                                }
                            }
                        }
                    }

                    // iOS's order: Job prep, Deutschkurs, then Schreibblatt above Zeichnen and
                    // Schreiben.
                    NavigationLink {
                        JobPrepHubView()
                    } label: {
                        JobPrepTile()
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        ClassNotesHubView()
                    } label: {
                        ClassNotesTile()
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        SchreibblattHubView()
                    } label: {
                        SchreibblattTile()
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        SchreibenHubView()
                    } label: {
                        SchreibenTile()
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        HoerenView()
                    } label: {
                        HoerenTile()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, hubInset)
            .padding(.top, 8)
            .padding(.bottom, hubInset)
        }
        .navigationTitle("Home")
        .themedScreen()
    }

    // MARK: - Shared

    var modePicker: some View {
        Picker("Home mode", selection: $showAllActivities) {
            Text("For You").tag(false)
            Text("All Activities").tag(true)
        }
        .pickerStyle(.segmented)
    }

    /// iOS's Home card (`ModelUpgradeNudge(kind: .tutor)`): a download under way, or "Kein Tutor
    /// geladen" until a tutor is on the phone. Nothing once one is.
    var tutorNudge: ModelNudgeContent? {
        _ = tutors.filesVersion
        return .tutor(ModelReadiness.current, status: tutors)
    }
}

// MARK: - Fortschritt

/// iOS's `LevelCardSection` on Android's study log: the level card (opening Fortschritt) and the
/// Tagesziel ring (iOS's rows, LevelCardRows.swift). XP is read off every logged day, as on iOS,
/// so a phone with history starts at the level that history earned. The pyramid row opens the
/// Lernpyramide (its label is iOS's, PyramidRows.swift); its layers are read on appear.
struct LevelCardSection: View {
    @State var log = StudyLog.shared
    @State var settings = LearnerSettings.shared
    @State var pyramid: [PyramidLayerState] = []

    var body: some View {
        let days = log.days
        Section {
            NavigationLink {
                FortschrittView()
            } label: {
                LevelCardLabel(level: ExperienceService.level(for: days), todayXP: ExperienceService.todayXP(days))
            }
            DailyGoalRow(todaySeconds: ExperienceService.todaySeconds(days), goalMinutes: settings.dailyGoalMinutes)
            if settings.gamificationPyramidEnabled {
                NavigationLink {
                    PyramidView()
                } label: {
                    PyramidHomeTeaserLabel(layers: pyramid)
                }
                .onAppear { pyramid = PyramidInputs.read().layers }
            }
        } header: {
            Text("Fortschritt · Progress").themedSectionHeader()
        }
        .themedListRow()
    }
}

// MARK: - This Week

/// iOS's `WeekInReviewSection` on Android's study log and chats: iOS's block
/// (WeekInReviewContent.swift) with the core's numbers. The recap opens a chat on the week's shaky
/// structures (`GespraechView(recapFocuses:)`).
struct WeekInReviewSection: View {
    @State var log = StudyLog.shared
    @State var chats = ChatHistory.shared
    @State var coach = CoachMemory.shared
    @State var rangeStart = WeekInReviewContent.defaultStart
    @State var rangeEnd = WeekInReviewContent.defaultEnd
    @State var usesCustomRange = false
    @State var isRangeExpanded = false
    @State var recap = false

    var review: WeekInReview {
        guard usesCustomRange else {
            return WeekInReviewService.summary(days: log.days, conversations: chats.chats)
        }
        let cal = Calendar.current
        let start = cal.startOfDay(for: rangeStart)
        // The picker names an inclusive last day; the service window is half-open.
        let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: rangeEnd)) ?? start
        return WeekInReviewService.summary(days: log.days, conversations: chats.chats,
                                           from: start, to: max(end, start), periodLabel: "in this range")
    }

    var weakFocuses: [GrammarFocus] { WeekInReviewService.weakFocuses(coach.memory.grammar) }

    var body: some View {
        WeekInReviewContent(
            review: review,
            rangeStart: $rangeStart,
            rangeEnd: $rangeEnd,
            usesCustomRange: $usesCustomRange,
            isRangeExpanded: $isRangeExpanded,
            recapSubtitle: WeekInReviewService.recapSubtitle(weakFocuses),
            startRecap: { recap = true }
        )
        .navigationDestination(isPresented: $recap) {
            GespraechView(recapFocuses: weakFocuses)
        }
    }
}

// MARK: - Your Streak

/// iOS's `StreakCalendarSection` on Android's study log: iOS's section (StreakCalendarView.swift)
/// fed from the same `StudyDayRecord`s the streak and XP read.
struct StreakCalendarSection: View {
    @State var log = StudyLog.shared
    /// PROTOTYPE (Phase 8a): this week's strip only, tap → the month (`HomeLayout`).
    var compact: Bool = false

    var body: some View {
        StreakCalendarSectionBody(log: StreakLog(log.days), compact: compact)
    }
}

// MARK: - Up Next

/// iOS's `TodaySection(style: .hero)`: the plan's first pick as the Up Next card with Start, the
/// rest under "Also good right now". The plan is the shared `TodayPlanner`, fed from Android's
/// stores; a pick whose screen Android doesn't have yet (a generated deck, a class) is left out.
struct TodaySection: View {
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue
    @State var store = StudyStore.shared
    @State var log = StudyLog.shared
    @State var coach = CoachMemory.shared
    @State var hoeren = HoerenHistory.shared
    @State var journal = JournalLibrary.shared
    /// Set to present the 30-second lesson for a weak spot with no drill on Android.
    @State var lessonFocus: GrammarFocus?
    /// Set to start a der/die/das round over everything, as iOS's Up Next does for Artikel.
    @State var launch: GrammarLaunch?

    var level: GoetheLevel { GoetheLevel(rawValue: levelRaw) ?? .a1 }

    var body: some View {
        let recs = recommendations
        Section {
            if let pick = recs.first {
                row(pick, hero: true)
            }
        } header: {
            header
        } footer: {
            Text("Picked for you from your coach's memory, what's due, and your streak.")
                .font(.caption2)
        }
        .themedListRow()
        if recs.count > 1 {
            Section {
                ForEach(Array(recs.dropFirst())) { rec in
                    row(rec)
                }
            } header: {
                Text("Also good right now").themedSectionHeader()
            }
            .themedListRow()
        }
    }

    var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Up Next")
                .themedSectionHeader()
            Spacer()
            if log.streak > 0 {
                Label("\(log.streak)", decorativeSystemImage: "flame.fill")
                    .themedLabel(.caption.weight(.bold), size: 13)
                    .foregroundStyle(Color.orange)
                    .labelStyle(.titleAndIcon)
                    .accessibilityLabel(log.streak == 1 ? "1 Tag in Folge" : "\(log.streak) Tage in Folge")
            }
        }
        .textCase(nil)
        .sheet(item: $lessonFocus) { focus in
            GrammarLessonSheet(focus: focus)
        }
        .grammarLaunchCover($launch)
    }

    // MARK: Rows

    @ViewBuilder
    func row(_ rec: TodayRecommendation, hero: Bool = false) -> some View {
        switch rec.intent {
        case .wortschatz:
            // The Goethe box's hub, its Start one tap away (iOS starts the session from here).
            NavigationLink { WortschatzHubView() } label: { rowLabel(rec, hero: hero) }
        case .chat:
            // As iOS: the Speaking page, with New Conversation on top.
            NavigationLink { ConversationPracticeView() } label: { rowLabel(rec, hero: hero) }
        case .grammar(let focus):
            // As iOS's `GrammarRoute`: Artikel starts a round, the prepositions push their hub.
            if focus == .artikel {
                Button { launch = GrammarLaunch.articleRound(level: level) } label: { rowLabel(rec, hero: hero, chevron: true) }
                    .buttonStyle(.plain)
            } else if GrammarDrillScreen.has(focus) {
                NavigationLink { GrammarDrillScreen(focus: focus) } label: { rowLabel(rec, hero: hero) }
            } else {
                Button { lessonFocus = focus } label: { rowLabel(rec, hero: hero, chevron: true) }
                    .buttonStyle(.plain)
            }
        case .hoerCheck:
            // As iOS: the four-weekly Hör-Check (iOS's `HoerenCheckView`, linked).
            NavigationLink { HoerenCheckView(modelManager: LearnerSettings.shared) } label: { rowLabel(rec, hero: hero) }
        case .write(let prompt):
            // As iOS: today's Tagebuch page, with the day's prompt on it while it's blank.
            NavigationLink { JournalTodayWriteView(prompt: prompt) } label: { rowLabel(rec, hero: hero) }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    func rowLabel(_ rec: TodayRecommendation, hero: Bool, chevron: Bool = false) -> some View {
        if hero {
            TodayHeroRow(rec: rec)
        } else {
            TodayRow(rec: rec, showsChevron: chevron)
        }
    }

    /// The intents with a screen on Android.
    static func opens(_ intent: TodayIntent) -> Bool {
        switch intent {
        case .wortschatz, .chat, .grammar, .hoerCheck, .write: true
        default: false
        }
    }

    // MARK: Plan inputs

    var recommendations: [TodayRecommendation] {
        Self.recommendations(store: store, log: log, coach: coach, hoeren: hoeren, journal: journal)
    }

    /// Today's plan from Android's stores (also Heute's „Dein Plan“, `HeutePlanSection`).
    static func recommendations(store: StudyStore, log: StudyLog, coach: CoachMemory, hoeren: HoerenHistory,
                                journal: JournalLibrary) -> [TodayRecommendation] {
        // The box's counts under the learner's scope, style and daily budget, as iOS's Today.
        let box = WortschatzService.summary(
            cards: store.box, scope: WortschatzScope.load(), style: WortschatzPrefs.style(),
            leitnerSession: store.leitnerSession, budgetRemaining: log.newWordsLeftToday)
        let memory = coach.memory
        let snapshot = TodaySnapshot(
            // Own decks' due cards wait for a review across decks on Android.
            dueCardCount: 0,
            weaknesses: CoachMemory.isOn ? memory.shakyFocuses : [],
            hasCoachContent: !memory.vocab.isEmpty || !memory.slips.isEmpty,
            streak: log.streak,
            studiedToday: log.studiedToday,
            hasStartedLearning: log.days.contains(where: \.hasActivity) || memory.sessionCount > 0
                || !store.cards.isEmpty,
            dayIndex: Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0,
            wortschatz: .init(due: box.due, new: box.new),
            writing: JournalEntries.writingInfo(journal.entries, level: LearnerSettings.shared.germanLevel,
                                                dayIndex: Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0),
            hoerCheckDue: hoeren.isCheckDue()
        )
        return TodayPlanner.plan(snapshot).filter { Self.opens($0.intent) }
    }
}

/// The Android screen a grammar weak spot pushes, where there is one (Artikel launches its round
/// instead). The rest get iOS's 30-second lesson (`GrammarLessonSheet`), as on iOS for structures
/// without an exercise.
struct GrammarDrillScreen: View {
    let focus: GrammarFocus

    static func has(_ focus: GrammarFocus) -> Bool {
        switch focus {
        case .praepositionen, .wechselpraepositionen, .perfekt: true
        default: false
        }
    }

    var body: some View {
        switch focus {
        case .perfekt: PerfektView()
        default: PraepositionenHubView()
        }
    }
}

// MARK: - Category pages

/// What a hub tile pushes, as iOS's `ActivityCategoryDestination`: a category page where there
/// are several tools, else the tool itself.
struct ActivityCategoryDestination: View {
    let category: ActivityCategory

    var body: some View {
        switch category {
        case .listening:
            PhraseLibraryView()
        case .spiele:
            SpieleView()
        default:
            ActivityCategoryView(category: category)
        }
    }
}

/// One category's tools, as iOS's `ActivityCategoryView`: iOS's rows, the category's line as the
/// footer. Only the tools Android has.
struct ActivityCategoryView: View {
    let category: ActivityCategory

    var body: some View {
        List {
            Section {
                rows
            } footer: {
                Text(category.subtitle).font(.caption2)
            }
            .themedListRow()
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
    }

    @ViewBuilder
    var rows: some View {
        switch category {
        case .vocabulary:
            NavigationLink { WortschatzHubView() } label: {
                ActivityRow("Wortschatz · Goethe", "A1–B1 word lists · due today · your word box", "archivebox")
            }
            NavigationLink { MatchingDeckPickerView() } label: {
                ActivityRow("Card Matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
            }
        case .speaking:
            // iOS's Speaking tile opens the conversation list ("Conversation Practice"); Android
            // also has Satz prüfen.
            NavigationLink { ConversationPracticeView() } label: {
                ActivityRow("Gespräch", "Talk with the tutor; every line gets corrected", "bubble.left.and.bubble.right.fill")
            }
            NavigationLink { SatzPruefenView() } label: {
                ActivityRow("Satz prüfen", "One sentence, checked by the tutor", "checkmark.bubble")
            }
        case .reading:
            // iOS's Reading page; papers and photo scans aren't on Android yet.
            NavigationLink { StoryListView() } label: {
                ActivityRow("Read a Short Story", "The AI writes at your level, then quizzes you", "book.pages")
            }
        default:
            EmptyView()
        }
    }
}
