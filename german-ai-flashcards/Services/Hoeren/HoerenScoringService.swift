//
//  HoerenScoringService.swift
//  german-ai-flashcards
//
//  Saves a finished Hören round, credits the day (`StudyDay.hoerenItems`, XP through
//  `ExperienceService`), and hands Diktat misses to the coach memory.
//
//  What reaches the profile is deliberately small. A dictation miss is listening evidence, and an
//  unstressed -en or -em is close to inaudible in a synthetic voice, so nothing here moves
//  `profile.grammar` (`applyDrillResult` would turn an estimate into earned pyramid fill). Ending
//  misses go in as tagged slips (`MemorySource.diktat`, at most two a round, so the 20-slip LRU
//  keeps the learner's own conversation slips) and headword misses as vocabulary touches. Which
//  ones is `DiktatCoachNotes`; the stats are `HoerenStats` (both shared with Android).
//

import Foundation
import SwiftData

@MainActor
enum HoerenScoringService {

    /// Inserts the round and credits the day. Items count right or wrong.
    static func save(_ round: HoerenRound, in context: ModelContext) {
        context.insert(round)
        StudyLogService.record(.hoeren(max(1, round.askedCount)), seconds: round.durationSeconds, in: context)
        if round.kind == .diktat { noteDiktat(round.items, in: context) }
        try? context.save()
    }

    /// Ending misses as cloze-ready slips, tagged with their grammar point; missed headwords as
    /// vocabulary the coach can work in. What goes in is `DiktatCoachNotes` (shared with Android).
    static func noteDiktat(_ items: [HoerenItem], in context: ModelContext) {
        let notes = DiktatCoachNotes.notes(items)
        if !notes.slips.isEmpty { LearnerMemoryService.noteSlips(notes.slips, in: context) }
        if !notes.vocab.isEmpty { LearnerMemoryService.noteVocabEncounters(notes.vocab, source: MemorySource.diktat, in: context) }
    }
}
