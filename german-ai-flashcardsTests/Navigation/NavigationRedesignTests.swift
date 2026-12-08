//
//  NavigationRedesignTests.swift
//  german-ai-flashcardsTests
//
//  The rooms navigation's pure parts (docs/NAVIGATION.md): the label language, the tabs and
//  their rules, the Meins kinds and pins, the Mac's Go-menu keys, the feature search with its
//  synonyms, the one-time NEU tags, and Heute's plan (cap, rotation, done checks).
//

import Foundation
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct LabelLanguageTests {
    @Test func pairInEveryMode() {
        #expect(BilingualLabel.text(de: "Hören", en: "Listening", mode: .both) == "Hören · Listening")
        #expect(BilingualLabel.text(de: "Hören", en: "Listening", mode: .german) == "Hören")
        #expect(BilingualLabel.text(de: "Hören", en: "Listening", mode: .english) == "Listening")
    }

    @Test func missingOrSameEnglishShowsOneWord() {
        #expect(BilingualLabel.text(de: "Decks", en: "Decks", mode: .both) == "Decks")
        #expect(BilingualLabel.text(de: "Stammtisch", en: nil, mode: .both) == "Stammtisch")
        #expect(BilingualLabel.text(de: "Stammtisch", en: "  ", mode: .english) == "Stammtisch")
    }

    @Test func literalPairsSplitOnTheFirstDot() {
        #expect(BilingualLabel.text("Zuletzt · Recent", mode: .german) == "Zuletzt")
        #expect(BilingualLabel.text("Zuletzt · Recent", mode: .english) == "Recent")
        #expect(BilingualLabel.text("Zuletzt · Recent", mode: .both) == "Zuletzt · Recent")
        // Der · Die · Das keeps everything after the first separator as its English side.
        let parts = BilingualLabel.split("Der · Die · Das")
        #expect(parts?.de == "Der")
        #expect(parts?.en == "Die · Das")
        // No separator: the same string in every mode.
        for mode in LabelLanguage.allCases {
            #expect(BilingualLabel.text("Just English here", mode: mode) == "Just English here")
        }
        #expect(BilingualLabel.split(" · Recent") == nil)
    }

    @Test func singleAndTitle() {
        #expect(BilingualLabel.single(de: "Meins", en: "Library", mode: .both) == "Meins")
        #expect(BilingualLabel.single(de: "Meins", en: "Library", mode: .german) == "Meins")
        #expect(BilingualLabel.single(de: "Meins", en: "Library", mode: .english) == "Library")
        let both = BilingualLabel.title(de: "Hören", en: "Listening", mode: .both)
        #expect(both.primary == "Hören" && both.secondary == "Listening")
        let english = BilingualLabel.title(de: "Hören", en: "Listening", mode: .english)
        #expect(english.primary == "Listening" && english.secondary == nil)
        #expect(BilingualLabel.title(de: "Hören", en: "Listening", mode: .german).secondary == nil)
    }

    @Test func chooseGivesEachModeItsOwnSpelling() {
        let both = "Paare · Pairs 12"
        #expect(BilingualLabel.choose(both: both, de: "Paare 12", en: "Pairs 12", mode: .both) == both)
        #expect(BilingualLabel.choose(both: both, de: "Paare 12", en: "Pairs 12", mode: .german) == "Paare 12")
        #expect(BilingualLabel.choose(both: both, de: "Paare 12", en: "Pairs 12", mode: .english) == "Pairs 12")
    }

    @Test func englishOnItsOwnStartsWithACapital() {
        // A gloss written lowercase after the German reads as a label on its own.
        #expect(BilingualLabel.text(de: "Englisch", en: "the English", mode: .english) == "The English")
        #expect(BilingualLabel.text("Bei null · from zero", mode: .english) == "From zero")
        // Beide keeps it exactly as written; names keep their own capitals.
        #expect(BilingualLabel.text(de: "Englisch", en: "the English", mode: .both) == "Englisch · the English")
        #expect(BilingualLabel.standalone("iCloud") == "iCloud")
        #expect(BilingualLabel.standalone("a") == "a")
        #expect(BilingualLabel.standalone("") == "")
        #expect(BilingualLabel.title(de: "Wo", en: "where it fits", mode: .english).primary == "Where it fits")
    }

    @Test func sweptPairsStayByteIdenticalInBeide() {
        // The sweep's promise: Beide renders every literal exactly as before.
        let literals = ["Zuletzt · Recent", "Lies ich das richtig? · Confirm what you wrote",
                        "Alle Einträge · All 12", "Neu in 1.4 · New in this version",
                        "Schreib deinen Aufsatz · Write your essay here.", "Fertig · Done"]
        for literal in literals {
            #expect(BilingualLabel.text(literal, mode: .both) == literal)
        }
        #expect(BilingualLabel.text("Alle Einträge · All 12", mode: .german) == "Alle Einträge")
        #expect(BilingualLabel.text("Lies ich das richtig? · Confirm what you wrote", mode: .english)
                == "Confirm what you wrote")
        // A German half that itself holds a dot goes through text(de:en:), never the literal split.
        #expect(BilingualLabel.text(de: "Der · Die · Das üben", en: "Practise the articles", mode: .german)
                == "Der · Die · Das üben")
    }

    @Test func storedChoiceDefaultsToBoth() {
        let defaults = UserDefaults(suiteName: "LabelLanguageTests")!
        defaults.removePersistentDomain(forName: "LabelLanguageTests")
        let saved = SharedDefaults.store
        SharedDefaults.store = defaults
        defer { SharedDefaults.store = saved }
        #expect(LabelLanguage.current == .both)
        defaults.set("english", forKey: LabelLanguage.defaultsKey)
        #expect(LabelLanguage.current == .english)
        defaults.set("klingon", forKey: LabelLanguage.defaultsKey)
        #expect(LabelLanguage.current == .both)
        #expect(NavLayout.current == .rooms)
        defaults.set("classic", forKey: NavLayout.defaultsKey)
        #expect(NavLayout.current == .classic)
    }
}

@MainActor
@Suite struct NavTabTests {
    @Test func barIsFiveTabsInOrder() {
        #expect(NavTab.barTabs.map { $0.label(.both) } == ["Heute", "Üben", "Grammatik", "Meins", "Einstellungen"])
        #expect(NavTab.barTabs.map { $0.label(.german) } == ["Heute", "Üben", "Grammatik", "Meins", "Einstellungen"])
        #expect(NavTab.barTabs.map { $0.label(.english) } == ["Today", "Practice", "Grammar", "Library", "Settings"])
    }

    @Test func rawValuesRoundTrip() {
        let all = NavTab.barTabs + NavRoom.allCases.map { .room($0) } + MeinsKind.allCases.map { .kind($0) }
        for tab in all {
            #expect(NavTab(rawValue: tab.rawValue) == tab)
        }
        #expect(NavTab(rawValue: "hoeren") == .room(.hoeren))
        #expect(NavTab(rawValue: "kind:nope") == nil)
        #expect(NavTab(rawValue: "") == nil)
    }

    @Test func everyTabPopsOnReselectAndKeepsItsPlace() {
        for tab in NavTab.barTabs {
            #expect(tab.popsToRootOnReselect)
            #expect(!tab.popsToRootOnArrival)
        }
    }

    @Test func sidebarPlacesBelongToTheirTab() {
        #expect(NavTab.room(.spiele).barTab == .ueben)
        #expect(NavTab.kind(.lieder).barTab == .meins)
        #expect(NavTab.grammatik.barTab == .grammatik)
    }

    @Test func roomsSplitIntoSkillsAndGoals() {
        #expect(NavRoom.skills == [.wortschatz, .lesen, .hoeren, .sprechen, .schreiben, .spiele])
        #expect(NavRoom.goals == [.deutschkurs, .beruf])
    }
}

@MainActor
@Suite struct MeinsTests {
    @Test func emptyKindsHideAndOrderIsFixed() {
        let visible = MeinsKind.visible(counts: [.lieder: 3, .decks: 14, .tagebuch: 0, .handouts: 2])
        #expect(visible.map(\.kind) == [.decks, .lieder, .handouts])
        #expect(visible.map(\.count) == [14, 3, 2])
        #expect(MeinsKind.visible(counts: [:]).isEmpty)
    }

    @Test func pinsToggleNewestFirstAndCap() {
        var pins: [String] = []
        pins = MeinsPins.toggled(pins, "lieder:a")
        pins = MeinsPins.toggled(pins, "decks:b")
        #expect(pins == ["decks:b", "lieder:a"])
        pins = MeinsPins.toggled(pins, "lieder:a")
        #expect(pins == ["decks:b"])
        for i in 0..<20 { pins = MeinsPins.toggled(pins, "decks:\(i)") }
        #expect(pins.count == MeinsPins.limit)
        #expect(pins.first == "decks:19")
    }

    @Test func pinsDecodeDropsJunkAndKeepPinOrder() {
        let keys = MeinsPins.decode("lieder:a\nnonsense\ndecks:b\nkind:\n")
        #expect(keys == ["lieder:a", "decks:b"])
        #expect(MeinsPins.decode(MeinsPins.encode(keys)) == keys)
        let now = Date()
        let items = [
            MeinsFeedItem(ref: .init(kind: .decks, id: "b"), title: "Deck", date: now),
            MeinsFeedItem(ref: .init(kind: .lieder, id: "a"), title: "Lied", date: now.addingTimeInterval(-60)),
        ]
        #expect(MeinsPins.pinned(items, keys: ["lieder:a", "gone:x", "decks:b"]).map(\.title) == ["Lied", "Deck"])
    }

    @Test func itemRefKeys() {
        let ref = MeinsItemRef(kind: .geschichten, id: "1234")
        #expect(ref.key == "geschichten:1234")
        #expect(MeinsItemRef(key: ref.key) == ref)
        #expect(MeinsItemRef(key: "geschichten:") == nil)
        #expect(MeinsItemRef(key: "x:1") == nil)
    }

    @Test func recentIsNewestFirstAndCapped() {
        let base = Date()
        let items = (0..<10).map { MeinsFeedItem(ref: .init(kind: .tagebuch, id: "\($0)"), title: "\($0)",
                                                 date: base.addingTimeInterval(Double($0) * 60)) }
        #expect(MeinsFeed.recent(items, limit: 3).map(\.title) == ["9", "8", "7"])
        #expect(MeinsFeed.recent(items, limit: -1).isEmpty)
    }

    @Test func addMenuIsInRoomOrderAndEndsWithImport() {
        #expect(MeinsAddAction.allCases.first == .deck)
        #expect(MeinsAddAction.allCases.last == .importDeck)
        #expect(Set(MeinsAddAction.allCases.map(\.german)).count == MeinsAddAction.allCases.count)
    }
}

@MainActor
@Suite struct NavShortcutsTests {
    @Test func neverTheSameKeyTwice() {
        for count in [0, 4, 9, 13, 15, 30] {
            let keys = NavShortcuts.keys(count: count, zeroIndex: count > 3 ? count - 1 : nil).compactMap { $0 }
            #expect(Set(keys).count == keys.count)
        }
    }

    @Test func libraryKeepsCommandZero() {
        let keys = NavShortcuts.keys(count: 15, zeroIndex: 14)
        #expect(keys.prefix(9).map { $0.map(String.init) } == (1...9).map { "\($0)" })
        #expect(keys[14] == "0")
        #expect(keys[9...13].allSatisfy { $0 == nil })
    }

    @Test func withoutZeroOnlyNine() {
        let keys = NavShortcuts.keys(count: 11)
        #expect(keys.compactMap { $0 }.count == 9)
        #expect(keys[9] == nil && keys[10] == nil)
    }
}

@MainActor
@Suite struct FeatureSearchTests {
    @Test func catalogIdsAreUniqueAndEveryRoomHasTiles() {
        let ids = FeatureCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for room in NavRoom.allCases {
            #expect(!FeatureCatalog.mainFeatures(in: room).isEmpty, "\(room) has no tiles")
        }
    }

    @Test func liederLiveInHoerenAndLesen() {
        #expect(FeatureCatalog.features(in: .hoeren).contains { $0.id == "lieder" })
        #expect(FeatureCatalog.features(in: .lesen).contains { $0.id == "lieder" })
        #expect(!FeatureCatalog.features(in: .spiele).contains { $0.id == "lieder" })
    }

    @Test func hiddenFeaturesHaveTiles() {
        for id in ["stammtisch", "aufsatz", "satzVerbessern", "lieder", "hoerCheck", "perfekt"] {
            #expect(FeatureCatalog.feature(id) != nil, "\(id) has no door in Üben")
        }
    }

    @Test func synonymsFindTheGermanName() {
        #expect(FeatureSearch.search("dictation").first?.id == "diktat")
        #expect(FeatureSearch.search("homework").map(\.id) == ["deutschkurs"], "not Beruf's \"work\"")
        #expect(FeatureSearch.search("translate a song").first?.id == "lieder")
        #expect(FeatureSearch.search("essay").first?.id == "aufsatz")
        #expect(FeatureSearch.search("fix your sentences").first?.id == "satzVerbessern")
        #expect(FeatureSearch.search("past tense").first?.id == "perfekt")
        #expect(FeatureSearch.search("several people").first?.id == "stammtisch")
        #expect(FeatureSearch.search("songs").first?.id == "lieder")
    }

    @Test func umlautsAnyWay() {
        for query in ["Hör", "hoer", "hor", "HÖR"] {
            #expect(FeatureSearch.search(query).contains { $0.id == "hoerCheck" }, "\(query)")
        }
        #expect(FeatureSearch.search("ubungen").contains { $0.id == "deutschkurs" })
        #expect(FeatureSearch.search("galgenmannchen").first?.id == "galgen")
    }

    @Test func nameMatchesRankAboveSynonyms() {
        // "Karten" is the deck tile's name; Karten-Paare starts with it too, and both beat a
        // feature that only lists "cards" among its synonyms.
        let results = FeatureSearch.search("karten").map(\.id)
        #expect(results.prefix(2).contains("karten"))
        #expect(results.prefix(2).contains("matching"))
    }

    @Test func emptyQueryFindsNothing() {
        #expect(FeatureSearch.search("").isEmpty)
        #expect(FeatureSearch.search("   ").isEmpty)
        #expect(FeatureSearch.search("zzzqqq").isEmpty)
    }

    @Test func ownThingsMatchByTitle() {
        #expect(FeatureSearch.matches(title: "99 Luftballons", query: "luft"))
        #expect(FeatureSearch.matches(title: "Mein Wochenende in München", query: "munchen"))
        #expect(!FeatureSearch.matches(title: "Im Café", query: ""))
    }
}

@MainActor
@Suite struct NewTagsTests {
    @Test func newUntilSeenOnce() {
        let lieder = FeatureCatalog.feature("lieder")!
        let diktat = FeatureCatalog.feature("diktat")!
        #expect(NewTags.isNew(lieder, seen: []))
        #expect(!NewTags.isNew(diktat, seen: []), "only flagged features carry the tag")
        let stored = NewTags.markingSeen("lieder", in: "")
        #expect(!NewTags.isNew(lieder, seen: NewTags.decode(stored)))
        #expect(NewTags.markingSeen("lieder", in: stored) == stored)
        #expect(NewTags.decode(NewTags.markingSeen("aufsatz", in: stored)) == ["lieder", "aufsatz"])
    }
}

@MainActor
@Suite struct HeutePlanTests {
    @Test func planRowsTakeThePlannersOwnMinutes() {
        let line = HeutePlan.timedSubtitle("Spaced repetition · ~4 min")
        #expect(line.subtitle == "Spaced repetition" && line.minutes == 4)
        #expect(HeutePlan.timedSubtitle("Verbs with prepositions · ~12 min").minutes == 12)
        // No estimate, or not a number: the line stays and the table's minutes apply.
        #expect(HeutePlan.timedSubtitle("Covered in class this week").minutes == nil)
        #expect(HeutePlan.timedSubtitle("Covered in class this week").subtitle == "Covered in class this week")
        #expect(HeutePlan.timedSubtitle("Goethe · ~x min").minutes == nil)
        let review = TodayRecommendation(intent: .reviewDueCards, title: "Review 30 due cards",
                                         subtitle: "Spaced repetition · ~4 min", systemImage: "circle", accent: .blue)
        let items = HeutePlan.build(recommendations: [review], dayIndex: 0, done: HeuteDoneLog(day: "", entries: []))
        #expect(items.first?.minutes == 4)
        #expect(items.first?.subtitle == "Spaced repetition")
    }

    private func rec(_ intent: TodayIntent, _ title: String) -> TodayRecommendation {
        TodayRecommendation(intent: intent, title: title, subtitle: "", systemImage: "circle", accent: .blue)
    }

    private var many: [TodayRecommendation] {
        [rec(.reviewDueCards, "Karten"), rec(.grammar(GrammarFocus.allCases[0]), "Grammatik"),
         rec(.wortschatz, "Wortschatz"), rec(.verbReview, "Verben"), rec(.generateDeck, "Deck"),
         rec(.easyRound(count: 10), "Leicht")]
    }

    private let today = HeuteDoneLog(day: "2026-12-07", entries: [])

    @Test func cappedWithTheSkillSlotLast() {
        let items = HeutePlan.build(recommendations: many, dayIndex: 0, done: today)
        #expect(items.count == 4)
        if case .skill = items.last?.source {} else { Issue.record("the skill slot is last") }
        #expect(HeutePlan.build(recommendations: many, dayIndex: 0, done: today, cap: 99).count == HeutePlan.maxItems)
        #expect(HeutePlan.build(recommendations: many, dayIndex: 0, done: today, cap: 1).count == HeutePlan.minItems)
    }

    @Test func fewRecommendationsStillGetTheSkill() {
        let items = HeutePlan.build(recommendations: [rec(.chat, "Gespräch")], dayIndex: 3, done: today)
        #expect(items.count == 2)
        #expect(items.first?.title == "Gespräch")
    }

    @Test func skillRotatesByDay() {
        let skills = (0..<HeuteSkill.allCases.count).map { HeutePlan.rotatingSkill(dayIndex: $0) }
        #expect(Set(skills).count == HeuteSkill.allCases.count, "every skill gets its day")
        #expect(HeutePlan.rotatingSkill(dayIndex: 0) == HeutePlan.rotatingSkill(dayIndex: HeuteSkill.allCases.count))
        #expect(HeutePlan.rotatingSkill(dayIndex: -1) == HeuteSkill.allCases.last)
    }

    @Test func skillSlotSkipsWhatThePlanCovers() {
        let day = HeuteSkill.allCases.firstIndex(of: .sprechen)!
        #expect(HeutePlan.rotatingSkill(dayIndex: day) == .sprechen)
        let items = HeutePlan.build(recommendations: [rec(.chat, "Gespräch")], dayIndex: day, done: today)
        #expect(items.last?.id != "skill-sprechen")
    }

    @Test func doneItemsStayCheckedAndWeiterSkipsThem() {
        var log = today
        let first = HeutePlan.build(recommendations: many, dayIndex: 0, done: log)
        log = log.marking(first[0])
        #expect(log.marking(first[0]) == log, "marking twice changes nothing")
        // The planner stops recommending what was done; the row stays, checked.
        let after = HeutePlan.build(recommendations: Array(many.dropFirst()), dayIndex: 0, done: log)
        #expect(after.first?.title == "Karten")
        #expect(after.first?.isDone == true)
        #expect(after.first?.source == .done)
        #expect(HeutePlan.next(after)?.title == "Grammatik")
        #expect(after.count == 4)
    }

    @Test func minutesLeftCountsOpenRowsOnly() {
        let items = HeutePlan.build(recommendations: many, dayIndex: 0, done: today)
        let total = items.reduce(0) { $0 + $1.minutes }
        #expect(HeutePlan.minutesLeft(items) == total)
        let log = today.marking(items[0])
        let after = HeutePlan.build(recommendations: many, dayIndex: 0, done: log)
        #expect(HeutePlan.minutesLeft(after) == total - items[0].minutes)
    }

    @Test func doneLogIsForOneDay() {
        let log = today.marking(HeutePlan.build(recommendations: many, dayIndex: 0, done: today)[0])
        let stored = log.encoded()
        #expect(HeuteDoneLog.decode(stored, today: "2026-12-07") == log)
        #expect(HeuteDoneLog.decode(stored, today: "2026-12-08").entries.isEmpty)
        #expect(HeuteDoneLog.decode("garbage", today: "2026-12-07").entries.isEmpty)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(HeuteDoneLog.dayStamp(Date(timeIntervalSince1970: 0), calendar: calendar) == "1970-01-01")
    }

    @Test func allDoneLeavesNothingForWeiter() {
        var log = today
        for item in HeutePlan.build(recommendations: Array(many.prefix(2)), dayIndex: 0, done: today) {
            log = log.marking(item)
        }
        let items = HeutePlan.build(recommendations: [], dayIndex: 0, done: log)
        #expect(HeutePlan.next(items) == nil)
        #expect(HeutePlan.minutesLeft(items) == 0)
    }
}
