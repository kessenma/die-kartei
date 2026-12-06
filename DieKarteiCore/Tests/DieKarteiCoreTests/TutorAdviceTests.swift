import Foundation
import Testing
@testable import DieKarteiCore

/// The memory rules both apps give their tutor advice from (TutorAdvice.swift).
@MainActor
struct TutorAdviceTests {
    @Test func marketedSizeRoundsTheKernelsShareBackUp() {
        let gib: UInt64 = 1_073_741_824
        #expect(TutorAdvice.marketedGB(physicalBytes: 7_752_748 * 1024) == 8)   // Pixel 9a MemTotal
        #expect(TutorAdvice.marketedGB(physicalBytes: 8_122_276 * 1024) == 8)   // the emulator
        #expect(TutorAdvice.marketedGB(physicalBytes: gib * 112 / 10) == 12)     // a 12 GB iPhone
        #expect(TutorAdvice.marketedGB(physicalBytes: gib * 55 / 10) == 6)
        #expect(TutorAdvice.marketedGB(physicalBytes: gib * 6) == 6)
    }

    /// iOS's rule: the first tutor, best first, whose RAM floor the device meets.
    @Test func leadIsTheBestTutorThatFits() {
        #expect(TutorAdvice(ramGB: 12).lead == .gemma4_E4B_german)
        #expect(TutorAdvice(ramGB: 8).lead == .gemma4_E4B_german)
        #expect(TutorAdvice(ramGB: 6).lead == .gemma4_E2B_german)
        #expect(TutorAdvice(ramGB: 4).lead == .granite41_3B_german)
        #expect(TutorAdvice(ramGB: 3).lead == nil)
        for ram in 0...16 {
            #expect(MLXModel.leadTutor(ramGB: ram) == TutorAdvice(ramGB: ram).lead)
        }
    }

    /// Android's E4B threshold is iOS's rule today; questions.md #7 may raise it to 12.
    @Test func e4bThresholdOnlyMovesTheSuggestion() {
        #expect(TutorAdvice.androidE4BFromRAMGB == MLXModel.gemma4_E4B_german.minimumRAMGB)
        let raised = TutorAdvice(ramGB: 8, e4bFromRAMGB: 12)
        #expect(raised.lead == .gemma4_E2B_german)
        #expect(raised.fits(.gemma4_E4B_german))
        #expect(!raised.needsMemoryCheck(.gemma4_E4B_german))
        #expect(TutorAdvice(ramGB: 12, e4bFromRAMGB: 12).lead == .gemma4_E4B_german)
    }

    @Test func othersListThoseThatFitFirst() {
        let small = TutorAdvice(ramGB: 4)
        #expect(small.others == [.granite2B_german, .gemma4_E4B_german, .gemma4_E2B_german])
        #expect(small.ordered == [.granite41_3B_german, .granite2B_german, .gemma4_E4B_german, .gemma4_E2B_german])
        #expect(small.oversizedCount == 2)
        let six = TutorAdvice(ramGB: 6)
        #expect(six.ordered == [.gemma4_E2B_german, .granite41_3B_german, .granite2B_german, .gemma4_E4B_german])
        #expect(six.oversizedCount == 1)
        #expect(TutorAdvice(ramGB: 8).ordered == MLXModel.germanTutors)
        #expect(TutorAdvice(ramGB: 8).oversizedCount == 0)
        #expect(TutorAdvice(ramGB: 2).ordered == MLXModel.germanTutors)
    }

    @Test func memoryCheckOnlyForTutorsOverTheTier() {
        let six = TutorAdvice(ramGB: 6)
        #expect(six.needsMemoryCheck(.gemma4_E4B_german))
        #expect(!six.needsMemoryCheck(.gemma4_E2B_german))
        #expect(!six.needsMemoryCheck(.appleIntelligence))
        #expect(six.refusesLoad(.gemma4_E4B_german, optedIn: false))
        #expect(!six.refusesLoad(.gemma4_E4B_german, optedIn: true))
        #expect(!six.refusesLoad(.gemma4_E2B_german, optedIn: false))
    }

    @Test func germanTutorsAreTheGGUFTutors() {
        #expect(MLXModel.germanTutors == MLXModel.ggufTutors)
        #expect(MLXModel.germanTutors.allSatisfy { $0.isGermanTutor })
        #expect(!MLXModel.appleIntelligence.isGermanTutor)
    }
}
