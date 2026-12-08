@testable import DieKarteiCore
import SwiftUI

/// Heute · Today (rooms layout, docs/NAVIGATION.md; iOS HeuteView.swift): what to do now. The week
/// strip with the streak, the tutor card while there is no tutor, „Dein Plan“ (today's Up Next cut
/// to 3–5 rows plus a rotating skill, the shared `HeutePlan`), Zuletzt (your newest things across
/// kinds), and a small Fortschritt row. This Week and the Monatsbericht live in Fortschritt.
struct HeuteView: View {
    /// The tutor card's "Get the teacher": Settings ▸ Model & Downloads.
    let openTutorModel: () -> Void

    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback
    @State var tutors = TutorStore.shared
    @State var settings = LearnerSettings.shared
    @State var log = StudyLog.shared
    @State var route: HeuteRoute?
    @State var studying: DeckRecord?

    @State var decks = DeckLibrary.shared
    @State var chats = ChatHistory.shared
    @State var phrases = PhraseBook.shared
    @State var stories = StoryLibrary.shared
    @State var songs = SongLibrary.shared
    @State var journal = JournalLibrary.shared
    @State var sheets = SchreibblattShelf.shared
    @State var classNotes = ClassNotesLibrary.shared
    @State var jobs = JobPrepLibrary.shared

    var stores: MeinsSource.Stores {
        MeinsSource.Stores(decks: decks, chats: chats, phrases: phrases, stories: stories, songs: songs,
                           journal: journal, sheets: sheets, classNotes: classNotes, jobs: jobs)
    }

    /// iOS's tutor card: a download under way, or "Kein Tutor geladen" until a tutor is on the
    /// phone. Nothing once one is.
    var tutorNudge: ModelNudgeContent? {
        _ = tutors.filesVersion
        return .tutor(ModelReadiness.current, status: tutors)
    }

    var body: some View {
        let recent = MeinsFeed.recent(MeinsSource.feed(stores, perKind: 4), limit: 8)
        List {
            Section {
                BiTitle("Heute", "Today")
                    .listRowBackground(Color.clear)
            }

            StreakCalendarSection(compact: true)

            if let nudge = tutorNudge {
                Section {
                    ModelNudgeBanner(content: nudge, status: tutors, onAction: openTutorModel)
                        .listRowBackground(Color.clear)
                }
            }

            HeutePlanSection(onOpen: { route = $0 })

            if !recent.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(MeinsRowKey.keyed(recent, "zuletzt"), id: \.key) { row in
                                ZuletztCard(item: row.item, onOpenDeck: openDeck)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                } header: {
                    BiSectionHeader("Zuletzt", "Recent")
                }
            }

            Section {
                NavigationLink {
                    FortschrittView()
                } label: {
                    FortschrittRowLabel(days: log.days, showsXP: settings.gamificationEnabled)
                }
                if settings.gamificationPyramidEnabled {
                    NavigationLink {
                        PyramidView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "triangle")
                                .accessibilityHidden(true)
                                .foregroundStyle(.tint)
                                .frame(width: 30)
                            BiText("Lernpyramide", "Learner pyramid").foregroundStyle(Color.primary)
                        }
                    }
                }
            } header: {
                BiSectionHeader("Fortschritt", "Progress")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(BilingualLabel.single(de: "Heute", en: "Today", mode: mode))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: Binding(get: { route != nil }, set: { if !$0 { route = nil } })) {
            if let route { HeuteRouteDestination(route: route) }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        // As the classic Home: the goal, level and streak moments, and the weekly snapshot.
        .onAppear {
            stores.reload()
            CelebrationCenter.shared.evaluate(studyDays: log.days, manager: settings)
            ProgressSnapshots.recordIfDue()
        }
        .onChange(of: ExperienceService.totalXP(log.days)) { _, _ in
            CelebrationCenter.shared.evaluate(studyDays: log.days, manager: settings)
        }
    }

    func openDeck(_ item: MeinsFeedItem) {
        guard let id = UUID(uuidString: item.ref.id) else { return }
        studying = decks.decks.first { $0.id == id }
    }
}

// MARK: - Dein Plan

/// Where a Heute plan row leads, handed to the screen that owns the navigation stack.
struct HeuteRoute: Identifiable {
    enum Target {
        case skill(HeuteSkill)
        case intent(TodayIntent)
    }

    let id: String
    let target: Target
}

/// „Dein Plan · Your plan“ (iOS `TodaySection(style: .heute)`): today's Up Next from the shared
/// planner on Android's stores (only the intents Android can open), cut by the shared `HeutePlan`
/// to 3–5 rows with minutes, a check once started, and one Weiter button.
struct HeutePlanSection: View {
    let onOpen: (HeuteRoute) -> Void

    @AppStorage(HeuteDoneLog.defaultsKey) var heuteDoneRaw = ""
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback
    @State var store = StudyStore.shared
    @State var log = StudyLog.shared
    @State var coach = CoachMemory.shared
    @State var hoeren = HoerenHistory.shared
    @State var journal = JournalLibrary.shared
    /// A weak spot with no drill on Android: iOS's 30-second lesson.
    @State var lessonFocus: GrammarFocus?
    /// Artikel: a der/die/das round over everything, as Up Next does.
    @State var launch: GrammarLaunch?

    var dayIndex: Int { Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0 }

    var heuteDone: HeuteDoneLog {
        HeuteDoneLog.decode(heuteDoneRaw, today: HeuteDoneLog.dayStamp(Date()))
    }

    var items: [HeutePlanItem] {
        let recs = TodaySection.recommendations(store: store, log: log, coach: coach, hoeren: hoeren, journal: journal)
        return HeutePlan.build(recommendations: recs, dayIndex: dayIndex, done: heuteDone)
    }

    var body: some View {
        let items = items
        let next = HeutePlan.next(items)
        Section {
            ForEach(items) { item in
                Button { start(item) } label: { HeutePlanRow(item: item) }
                    .buttonStyle(.plain)
                    .disabled(item.isDone && item.source == .done)
            }
            if let next {
                Button { start(next) } label: {
                    Text(verbatim: "\(BilingualLabel.single(de: "Weiter", en: "Continue", mode: mode)): \(next.title)")
                        .font(.headline)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .listRowBackground(Color.clear)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .accessibilityHidden(true)
                        .foregroundStyle(Color.green)
                    BiText("Alles erledigt für heute", "All done for today")
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                BiText("Dein Plan", "Your plan").themedSectionHeader()
                Text(verbatim: "· \(HeutePlan.minutesLeft(items)) min")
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
        .themedListRow()
    }

    /// Starts a plan row and checks it off for today.
    func start(_ item: HeutePlanItem) {
        heuteDoneRaw = heuteDone.marking(item).encoded()
        switch item.source {
        case .done:
            break
        case .skill(let skill):
            onOpen(HeuteRoute(id: item.id, target: .skill(skill)))
        case .recommendation(let intent):
            if case .grammar(let focus) = intent, focus == .artikel {
                launch = GrammarLaunch.articleRound(level: GoetheLevel(rawValue: levelRaw) ?? .a1)
            } else if case .grammar(let focus) = intent, !GrammarDrillScreen.has(focus) {
                lessonFocus = focus
            } else {
                onOpen(HeuteRoute(id: item.id, target: .intent(intent)))
            }
        }
    }
}

/// One plan row: a check circle, the name and its line, the minutes (iOS `HeutePlanRow`).
struct HeutePlanRow: View {
    let item: HeutePlanItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                .spokenAs(item.isDone ? "Done" : "Not done yet")
                .font(.title3)
                .foregroundStyle(item.isDone ? Color.green : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? Color.secondary : Color.primary)
                    .lineLimit(2)
                Text(verbatim: item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Text(verbatim: "\(item.minutes) min")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

/// The screen a plan row opens.
struct HeuteRouteDestination: View {
    let route: HeuteRoute

    var body: some View {
        switch route.target {
        case .skill(let skill):
            if let id = skill.featureID, AndroidCatalog.feature(id) != nil {
                FeatureDestination(featureID: id)
            } else {
                RoomDestination(room: skill.room)
            }
        case .intent(let intent):
            switch intent {
            case .wortschatz: WortschatzHubView()
            case .chat: ConversationPracticeView()
            case .grammar(let focus): GrammarDrillScreen(focus: focus)
            case .hoerCheck: HoerenCheckView(modelManager: LearnerSettings.shared)
            case .write(let prompt): JournalTodayWriteView(prompt: prompt)
            default: EmptyView()  // filtered out by `TodaySection.opens`
            }
        }
    }
}

// MARK: - Fortschritt and Zuletzt

/// The Fortschritt row: the level and today's XP when Gamification is on, a plain door when off
/// (the switch hides decorations, never the screen).
struct FortschrittRowLabel: View {
    let days: [StudyDayRecord]
    let showsXP: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .accessibilityHidden(true)
                .foregroundStyle(.tint)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                BiText("Fortschritt", "Progress").foregroundStyle(Color.primary)
                if showsXP {
                    let level = ExperienceService.level(for: days)
                    Text(verbatim: "Level \(level.level) · \(level.rank.germanName) · +\(ExperienceService.todayXP(days)) XP heute")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Your week, your month, your path")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A Zuletzt card: one of your newest things, any kind.
struct ZuletztCard: View {
    let item: MeinsFeedItem
    let onOpenDeck: (MeinsFeedItem) -> Void

    var body: some View {
        MeinsItemRow(item: item, onOpenDeck: onOpenDeck)
            .buttonStyle(.plain)
            .frame(width: 220, alignment: .leading)
            .padding(12)
            .themedCard()
    }
}
