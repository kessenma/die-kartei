//
//  VocabGameSetupView.swift
//  german-ai-flashcards
//
//  Popper's and Runner's start screen: Tippen or Sprechen on top, then a collapsible options
//  section (the article toggle, reading aloud, pictures only, calm motion, and Popper's length
//  and pace), then the shared source rows, each saying how many of its words bring a picture.
//  Everything is an `@AppStorage` key (docs/SPRECHSPIELE.md ▸ A lists them).
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews), whose
//  `GameSetupView` reads its own decks.
//

import SwiftUI

struct VocabGameSetupView: View {
    let kind: SpielKind

    @Environment(ActivityRouter.self) var router
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @AppStorage("spiele.popper.mode") var popperModeRaw = VocabGameMode.tap.rawValue
    @AppStorage("spiele.runner.mode") var runnerModeRaw = VocabGameMode.tap.rawValue
    /// One switch for both games: the learner decides whether the article counts.
    @AppStorage("spiele.vocab.requiresArticle") var requiresArticle = false
    @AppStorage("spiele.vocab.readAloud") var readAloud = true
    @AppStorage("spiele.vocab.picturesOnly") var picturesOnly = false
    @AppStorage("spiele.vocab.calm") var calm = false
    @AppStorage("spiele.vocab.showOptions") var showOptions = true
    @AppStorage("spiele.popper.duration") var durationRaw = VocabPopperDuration.s60.rawValue
    @AppStorage("spiele.popper.difficulty") var difficultyRaw = VocabPopperDifficulty.normal.rawValue

    var modeRaw: Binding<String> { kind == .runner ? $runnerModeRaw : $popperModeRaw }
    var mode: VocabGameMode { VocabGameMode(rawValue: modeRaw.wrappedValue) ?? .tap }

    var requirements: GameWordRequirements {
        VocabGameRules.requirements(mode: mode, picturesOnly: picturesOnly)
    }

    var options: VocabGameOptions {
        VocabGameOptions(mode: mode, requiresArticle: requiresArticle, readAloud: readAloud,
                         calm: calm || reduceMotion, picturesOnly: picturesOnly,
                         duration: VocabPopperDuration(rawValue: durationRaw) ?? .s60,
                         difficulty: VocabPopperDifficulty(rawValue: difficultyRaw) ?? .normal)
    }

    var body: some View {
        GameSetupView(kind: kind, requirementsOverride: requirements) {
            Picker("Spielart · Mode", selection: modeRaw) {
                ForEach(VocabGameMode.allCases) { mode in
                    Text("\(mode.germanTitle) · \(mode.englishTitle)").tag(mode.rawValue)
                }
            }
            .segmentedOrMenuPicker()

            Text(modeBlurb)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                withAnimation(Motion.snappy(duration: 0.2)) { showOptions.toggle() }
            } label: {
                HStack {
                    Text("\(kind.germanTitle)-Optionen · Options")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: showOptions ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showOptions {
                optionRows
            }
        } start: { pool in
            router.launch(.vocabGame(VocabGameSession(
                kind: kind, words: pool.words, topic: pool.label, deckID: pool.deckID,
                generatorRaw: pool.generatorRaw, options: options, toppedUp: pool.toppedUp)))
        }
    }

    @ViewBuilder
    var optionRows: some View {
        option(Toggle("Mit Artikel · Article counts", isOn: $requiresArticle),
               requiresArticle
                ? (mode == .speak ? "Say „der Apfel“: „Apfel“ alone or „die Apfel“ doesn't count."
                   : "The words show their article, and the wrong article is one of the choices.")
                : "„Apfel“ counts for „der Apfel“.")

        if mode == .tap {
            option(Toggle("Vorlesen · Read aloud", isOn: $readAloud),
                   kind == .popper ? "Hear the word to find, in the app's voice." : "Hear each word you clear.")
        }

        option(Toggle("Nur mit Bild · Pictures only", isOn: $picturesOnly),
               "Off: a card without a picture flies as its English meaning.")

        option(Toggle("Ruhig · Calm motion", isOn: $calm),
               reduceMotion ? "On by itself: Reduce Motion is on."
                : (kind == .popper ? "No spinning, slower arcs, no bursts." : "A steadier, slower run."))

        if kind == .popper {
            Picker("Dauer · Length", selection: $durationRaw) {
                ForEach(VocabPopperDuration.allCases) { duration in
                    Text("\(duration.rawValue) s").tag(duration.rawValue)
                }
            }
            Picker("Tempo · Pace", selection: $difficultyRaw) {
                ForEach(VocabPopperDifficulty.allCases) { difficulty in
                    Text(difficulty.germanTitle).tag(difficulty.rawValue)
                }
            }
        }
    }

    /// A switch with its one-line explanation under it, in one row.
    func option(_ toggle: some View, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            toggle
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    var modeBlurb: String {
        switch (kind, mode) {
        case (.runner, .speak):
            "Say the word for the next picture before you bump into it. \(VocabGameCopy.speakCheck)"
        case (.runner, _):
            "Tap the word for the next picture. Three mistakes end the round."
        case (_, .speak):
            "Say any flying picture's word to pop it. \(VocabGameCopy.speakCheck)"
        default:
            "Tap the picture of the word shown at the top. Three mistakes end the round."
        }
    }
}
