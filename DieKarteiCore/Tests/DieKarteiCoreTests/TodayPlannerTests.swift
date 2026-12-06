import Testing
@testable import DieKarteiCore

/// The Today plan both apps show on Home (Up Next and "Also good right now"). iOS's own planner
/// tests (RightAndFastTests, ClassLoopTests, …) cover the rest of its rules.
@MainActor
struct TodayPlannerTests {
    func snapshot(started: Bool = true) -> TodaySnapshot {
        TodaySnapshot(dueCardCount: 0, weaknesses: [], hasCoachContent: false, streak: 0,
                      studiedToday: false, hasStartedLearning: started, dayIndex: 0)
    }

    @Test func coldStartOffersADeckThenAChat() {
        let plan = TodayPlanner.plan(snapshot(started: false))
        #expect(plan.map(\.id) == ["generate", "chat"])
        #expect(plan[0].title == "Create your first deck")
        #expect(plan[1].title == "Start a streak today")
    }

    @Test func wortschatzLeadsWithDueAndNewWords() {
        var s = snapshot()
        s.wortschatz = .init(due: 12, new: 5)
        s.streak = 3
        let plan = TodayPlanner.plan(s)
        #expect(plan.first?.intent == .wortschatz)
        #expect(plan.first?.title == "Wortschatz · 12 due + 5 new")
        #expect(plan.first?.subtitle == "Goethe A1–B1 · ~2 min")
        #expect(plan.first?.accent == .indigo)
        #expect(plan.last?.title == "Keep your 3-day streak")
    }

    @Test func weakSpotsRotateByDay() {
        var s = snapshot()
        s.weaknesses = [.dativ, .artikel]
        s.dayIndex = 1
        let plan = TodayPlanner.plan(s)
        #expect(plan.first?.intent == .grammar(.artikel))
        #expect(plan.first?.title == "Artikel practice")
    }

    @Test func hoerCheckUsesTheHoerenRoomsMark() {
        var s = snapshot()
        s.hoerCheckDue = true
        let rec = TodayPlanner.plan(s).first { $0.intent == .hoerCheck }
        #expect(rec?.systemImage == RoomSymbol.hoeren)
        #expect(rec?.accent == .hoeren)
    }

    @Test func aFoerderplanNamesTodaysTask() {
        var s = snapshot()
        s.foerderplan = .init(focus: .dativ, day: Foerderplan.length)
        let rec = TodayPlanner.plan(s).first
        #expect(rec?.title == "Förderplan · Dativ, Tag 10 von 10")
        #expect(rec?.subtitle == "Re-check: one round, then see how far it moved")
    }

    @Test func readinessOffersATutorOnlyWhenOneFits() {
        let none = ModelReadiness(appleIntelligence: false, tutor: nil, fittingTutor: .gemma4_E2B_german, hasImageModel: false)
        #expect(none.canOfferTutor && none.offerableTutor == .gemma4_E2B_german && none.tier == .offline)
        let tooSmall = ModelReadiness(appleIntelligence: false, tutor: nil, fittingTutor: nil, hasImageModel: false)
        #expect(!tooSmall.canOfferTutor)
        let ready = ModelReadiness(appleIntelligence: false, tutor: .gemma4_E2B_german, fittingTutor: .gemma4_E4B_german, hasImageModel: false)
        #expect(!ready.canOfferTutor && ready.offerableTutor == nil && ready.tier == .tutor)
    }
}
