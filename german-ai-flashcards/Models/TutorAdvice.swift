import Foundation

// MARK: - Which tutor for this device (shared with Android)

extension MLXModel {
    /// The in-house German tutors, best first. The UI keeps them together rather than letting a size
    /// or parameter sort scatter them: the E2B tutor is ~2B and the Granite tutor 2B, so both would
    /// otherwise land below every 4B–8B stock model in the list, underneath models they outscore on
    /// this app's own grammar suite.
    ///
    /// Not all one family: the two Gemmas are the same fine-tune at two capacities, and the Granite
    /// is a different base entirely, trained on the same German material to reach the 4 GB devices
    /// neither Gemma fits. What they share is being tuned for this app's correction task, which is
    /// what this list is for.
    static let germanTutors: [MLXModel] = [.gemma4_E4B_german, .gemma4_E2B_german, .granite41_3B_german, .granite2B_german]

    /// Whether this is one of the in-house German tutors.
    var isGermanTutor: Bool { Self.germanTutors.contains(self) }

    /// **The one function that answers "which model for this phone."**
    ///
    /// The best tutor a device with `ramGB` can run: E4B where there's room, E2B on a 6 GB
    /// phone, the Granite 3B below that. Nil only on a device smaller than any tutor, which no
    /// iPhone meeting the deployment target is — the callers keep their fallbacks anyway, since
    /// "nil means no tutor fits" is cheaper to keep true than to re-derive.
    ///
    /// This replaced a four-bucket `recommendedOrder`/`recommendationRank` sort. With one family
    /// at four sizes there is nothing to rank: the tutors are already in quality order, so the
    /// question collapses to "which is the first one that fits". The rule itself is
    /// ``TutorAdvice/lead``.
    static func leadTutor(ramGB: Int) -> MLXModel? {
        TutorAdvice(ramGB: ramGB).lead
    }
}

/// What the app says about the tutors on a device with `ramGB` of memory: which one it suggests,
/// which ones may struggle, and when to ask before a download or a load. Both apps read these
/// rules (iOS's Model settings and pickers, Android's Model & Downloads and onboarding), so the
/// advice can't drift apart.
///
/// Built on the fixed RAM tiers of ``MLXModel/minimumRAMGB``, not on a live reading: the advice
/// drives layout and must not change as the app allocates. iOS's runtime check is `MemoryBudget`.
struct TutorAdvice: Equatable {
    /// The device's RAM in GB, as marketed (``marketedGB(physicalBytes:)``).
    let ramGB: Int
    /// The RAM from which E4B is suggested over E2B. iOS: E4B's own floor (8 GB).
    let e4bFromRAMGB: Int

    init(ramGB: Int, e4bFromRAMGB: Int = MLXModel.gemma4_E4B_german.minimumRAMGB) {
        self.ramGB = ramGB
        self.e4bFromRAMGB = e4bFromRAMGB
    }

    /// The RAM from which the Android app suggests E4B rather than E2B (onboarding, Home, the
    /// Recommended tag). 8 is iOS's rule. Open question: Kyle runs E2B on his 8 GB Pixel, and
    /// `docs/android-parity/questions.md` #7 asks whether Android should suggest E2B below 12 GB.
    /// If so, this becomes 12; nothing else changes (an 8 GB phone may still run E4B unwarned).
    static let androidE4BFromRAMGB = 8

    /// Physical memory in GB as marketed. The OS reports RAM minus the kernel/SoC carveout (a
    /// 12 GB iPhone reads back around 11.2 GB, an 8 GB Pixel 9a 7.4 GB), so rounding to nearest
    /// would understate every device whose carveout tops half a GB. The carveout only ever
    /// subtracts, so rounding *up* recovers the marketing number on every tier.
    nonisolated static func marketedGB(physicalBytes: UInt64) -> Int {
        Int((Double(physicalBytes) / 1_073_741_824).rounded(.up))
    }

    /// Whether this device has the RAM tier `model` is sized for. Apple Intelligence has no tier
    /// (its floor is 0); its own eligibility check is the iOS app's business.
    func fits(_ model: MLXModel) -> Bool {
        model.minimumRAMGB <= ramGB
    }

    /// The tutor to suggest: the best one that fits, holding E4B back below ``e4bFromRAMGB``.
    var lead: MLXModel? {
        MLXModel.germanTutors.first { model in
            fits(model) && (model != .gemma4_E4B_german || ramGB >= e4bFromRAMGB)
        }
    }

    /// Every tutor but the suggested one, those that fit first.
    ///
    /// The two-pass partition is load-bearing: a single `filter` keeps `germanTutors` order, which
    /// on a 4 GB phone puts both Gemma tutors (neither of which it can run) above the one
    /// alternative it can.
    var others: [MLXModel] {
        let rest = MLXModel.germanTutors.filter { $0 != lead }
        return rest.filter(fits) + rest.filter { !fits($0) }
    }

    /// The suggested tutor, then ``others``: the order a tutor list shows them in.
    var ordered: [MLXModel] {
        (lead.map { [$0] } ?? []) + others
    }

    /// How many tutors need more memory than this device has.
    var oversizedCount: Int {
        MLXModel.germanTutors.filter { !fits($0) }.count
    }

    /// Whether a model gets the "May struggle" tag and the memory check before it downloads or
    /// loads. The check informs rather than blocks: a slow model someone chose is better than a
    /// model they can't reach.
    func needsMemoryCheck(_ model: MLXModel) -> Bool {
        !model.isAppleIntelligence && !fits(model)
    }

    /// Whether a load that nobody confirmed should be refused: the model is over this device's
    /// tier and the learner hasn't said "use it anyway" in the memory check (`optedIn`).
    func refusesLoad(_ model: MLXModel, optedIn: Bool) -> Bool {
        needsMemoryCheck(model) && !optedIn
    }
}
