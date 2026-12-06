//
//  ReadAloudDebug.swift
//  german-ai-flashcards
//
//  `-hoeren.debugOpen readAloud…` (DEBUG): the Verstanden? screens the simulator can't reach (it
//  has no microphone). See docs/ON_DEVICE_AI.md ▸ 3 ▸ Debug launch arguments.
//
//  - readAloud: the wireframe's sentence answered with „meine“ for „meiner“, revealed, „Jetzt du“.
//  - readAloudRecording: the same with a fake recording running (bars, 0:03).
//  - readAloudResult: the result from a canned transcript, `-hoeren.debugHeard "<text>"` (default:
//    the wireframe's „…zu meiner Grußmutter nach Wirzburg“).
//  - readAloudDenied: the microphone refused.
//  - readAloudFinish: a three-sentence round's finish with two sentences read aloud.
//  - readAloudProbe / readAloudProbeResults: Settings ▸ Developer ▸ Vorlese-Probe, fresh or with a
//    canned run.
//

#if DEBUG
import SwiftUI

struct ReadAloudDebugScreen: View {
    let open: HoerenDebugOpen

    static let sentence = DiktatSentence(text: "Wir fahren am Wochenende zu meiner Großmutter nach Würzburg.", english: nil,
                                         levelRaw: "A2", source: .vocab, headword: "die Großmutter",
                                         headwordEnglish: "grandmother", target: "Großmutter")

    var body: some View {
        switch open {
        case .readAloudProbe:
            ReadAloudProbeView()
        case .readAloudProbeResults:
            ReadAloudProbeView(cannedResults: ReadAloudProbeView.cannedResults)
        case .readAloudFinish:
            let sentences = [
                Self.sentence,
                DiktatSentence(text: "Wir haben die Ausschreibung gestern gelesen.", english: nil, levelRaw: "A2",
                               source: .perfekt, headword: nil, headwordEnglish: nil),
                DiktatSentence(text: "Das Mädchen kauft einen neuen Rock.", english: nil, levelRaw: "A1",
                               source: .vocab, headword: "das Mädchen", headwordEnglish: "girl", target: "Mädchen"),
            ]
            DiktatDebugCover {
                DiktatView(config: DiktatConfig(level: .a2, playback: .study, sentences: sentences, sourceRaw: "vocab"),
                           debugAnswer: "Wir fahren am Wochenende zu meine Großmutter nach Würzburg",
                           debugStage: "finishReadAloud")
            }
        default:
            // Two sentences, so the step's button reads „Weiter“ (on the last one: „Fertig“).
            DiktatDebugCover {
                DiktatView(config: DiktatConfig(level: .a2, playback: .study, sentences: [Self.sentence, Self.sentence], sourceRaw: "vocab"),
                           debugAnswer: "Wir fahren am Wochenende zu meine Großmutter nach Würzburg",
                           debugStage: open.rawValue)
            }
        }
    }
}
#endif
