//
//  DiktatOptionsSections.swift
//  german-ai-flashcards
//
//  Diktat's options, one `Section` per view so both apps' lists draw them (docs/HOEREN.md ▸ Diktat ▸
//  Options): writing (iPad), voices, music while a word is read (iOS), strict spelling. The setup
//  shows them under the round; the exercise's slider button opens the same sections in a sheet
//  (`DiktatOptionsSheet`). Every choice is an `@AppStorage` key in `DiktatPrefs`, the same for every
//  round. Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews);
//  what a device can offer comes from each app's `DiktatDevice` (`DiktatView+Platform.swift`).
//

import SwiftUI

/// Stift or Tastatur, and with the Stift, Scribble or ink that stays. iPad only.
struct DiktatWritingSection: View {
    /// The round is a table (Diktat ▸ Wörter on an iPad): the Pencil's ink always stays there, so
    /// the fade/stays choice steps aside.
    var tableRound = false

    @AppStorage(DiktatPrefs.inputKey) var inputRaw = DiktatInput.pencil.rawValue
    @AppStorage(DiktatPrefs.inkKey) var inkRaw = DiktatInk.fade.rawValue

    var body: some View {
        Section {
            DiktatInputToggle()
            if inputRaw == DiktatInput.pencil.rawValue && !tableRound {
                Picker("Mit dem Stift · With the Pencil", selection: $inkRaw) {
                    ForEach(DiktatInk.allCases) { Text($0.label).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
            }
        } header: {
            Text("Schreiben · Writing").themedSectionHeader()
        } footer: {
            Text(footer)
        }
        .themedListRow()
    }
}

extension DiktatWritingSection {
    var footer: String {
        let pencil = inputRaw == DiktatInput.pencil.rawValue
        if tableRound {
            return pencil ? "Stift: write each word in its row. Your writing stays, and you mark it yourself against the answers."
                          : "Tastatur: type each word in its row. The app checks it, and you can change its mark."
        }
        return pencil ? (DiktatInk(rawValue: inkRaw) ?? .fade).detail + " Drag the writing area by its bar, resize it by its corner."
                      : "Type the answer with the keyboard."
    }
}

/// The pencil / keyboard switch, with icons, so it's plain that both work.
struct DiktatInputToggle: View {
    @AppStorage(DiktatPrefs.inputKey) var inputRaw = DiktatInput.pencil.rawValue

    var body: some View {
        Picker("Eingabe · Input", selection: $inputRaw) {
            Label("Stift", decorativeSystemImage: "pencil.and.scribble").tag(DiktatInput.pencil.rawValue)
            Label("Tastatur", decorativeSystemImage: "keyboard").tag(DiktatInput.keyboard.rawValue)
        }
        .pickerStyle(.segmented)
        .accessibilityHint("Write the answer with the Pencil or type it")
    }
}

/// Which voice reads: one, a random one per word, or the ticked ones in turn.
struct DiktatVoiceSection: View {
    /// The device's German voices, best first.
    let voices: [DiktatVoiceOption]

    @AppStorage(DiktatPrefs.voiceModeKey) var modeRaw = DiktatVoiceMode.one.rawValue
    @AppStorage(DiktatPrefs.voicesKey) var voicesRaw = ""

    var mode: DiktatVoiceMode { DiktatVoiceMode(rawValue: modeRaw) ?? .one }
    var chosen: [String] { DiktatPrefs.voices(from: voicesRaw) }

    var body: some View {
        Section {
            Picker("Stimmen · Voices", selection: $modeRaw) {
                ForEach(DiktatVoiceMode.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)

            if mode == .one {
                Picker("Stimme · Voice", selection: oneBinding) {
                    Text("App-Stimme · App voice").tag("")
                    ForEach(voices) { v in
                        Text(title(v)).tag(v.id)
                    }
                    if let missing = chosen.first, !voices.contains(where: { $0.id == missing }) {
                        Text("Not on this device").tag(missing)
                    }
                }
                .pickerStyle(.menu)
                .tint(HoerenTile.tint)
            } else {
                ForEach(voices) { v in
                    Button {
                        toggle(v.id)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(v.name).foregroundStyle(.primary)
                                Text(subtitle(v)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if chosen.contains(v.id) {
                                Image(systemName: "checkmark").foregroundStyle(HoerenTile.tint)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                        .accessibilityAddTraits(chosen.contains(v.id) ? .isSelected : .noTraits)
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text("Stimmen · Voices").themedSectionHeader()
        } footer: {
            Text(footer)
        }
        .themedListRow()
    }

    private var oneBinding: Binding<String> {
        Binding(get: { chosen.first ?? "" },
                set: { voicesRaw = DiktatPrefs.raw(voices: $0.isEmpty ? [] : [$0]) })
    }

    private func toggle(_ id: String) {
        var list = chosen
        if let at = list.firstIndex(of: id) { list.remove(at: at) } else { list.append(id) }
        voicesRaw = DiktatPrefs.raw(voices: list)
    }

    private func title(_ v: DiktatVoiceOption) -> String {
        v.quality == .basic ? v.name : "\(v.name) · \(v.quality.label)"
    }

    private func subtitle(_ v: DiktatVoiceOption) -> String {
        ([v.quality.label] + (v.detail.map { [$0] } ?? [])).joined(separator: " · ")
    }

    private var footer: String {
        let installed = voices.map(\.id)
        let using = DiktatVoicePlan.candidates(mode: mode, chosen: chosen, installed: installed).count
        switch mode {
        case .one:
            return voices.count < 2 ? "One voice reads every word. " + DiktatDevice.moreVoicesHint
                                    : "One voice reads every word. Premium and Enhanced voices sound most natural."
        case .random:
            return chosen.isEmpty ? "A voice picked at random for each word, from all \(installed.count) German voices. Tick some to choose from those."
                                  : "A voice picked at random for each word, from the \(using) you ticked."
        case .alternate:
            return chosen.isEmpty ? "All \(installed.count) German voices in turn. Tick some to take turns with those."
                                  : "The \(using) voices you ticked take turns, word by word."
        }
    }
}

/// What other apps' music does while a word is read. iOS only.
struct DiktatMusicSection: View {
    @AppStorage(DiktatPrefs.musicKey) var musicRaw = HoerenMusic.duck.rawValue

    var body: some View {
        Section {
            Picker("Musik beim Vorlesen", selection: $musicRaw) {
                ForEach(HoerenMusic.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Musik beim Vorlesen · Music").themedSectionHeader()
        } footer: {
            Text((HoerenMusic(rawValue: musicRaw) ?? .duck).detail + " For music from another app.")
        }
        .themedListRow()
    }
}

/// Typos count as heard unless spelling is strict.
struct DiktatSpellingSection: View {
    @AppStorage(DiktatPrefs.strictKey) var strict = false

    var body: some View {
        Section {
            Toggle(isOn: $strict) {
                Text("Strenge Rechtschreibung · Strict spelling")
            }
            .tint(HoerenTile.tint)
        } footer: {
            Text(strict ? "A word with one letter off counts as wrong."
                        : "A long word with one letter off (Auschreibung for Ausschreibung) counts as heard and is marked as a typo.")
        }
        .themedListRow()
    }
}

/// Verstanden? · Read it aloud: after a sentence is revealed, an optional step to read it aloud
/// and see which words the speech recognizer understood (`ReadAloudCheck`). Off by default. Shown
/// where the device can record (`DiktatDevice.readAloudAvailable`), for sentence rounds only.
struct DiktatReadAloudSection: View {
    @AppStorage(DiktatPrefs.readAloudKey) var readAloud = false

    var body: some View {
        Section {
            Toggle(isOn: $readAloud) {
                Text("Verstanden? · Read it aloud")
            }
            .tint(HoerenTile.tint)
        } footer: {
            Text(Self.footer(readAloud))
        }
        .themedListRow()
    }

    static func footer(_ on: Bool) -> String {
        on ? "After each sentence: Jetzt du. Read it aloud, see which words the speech recognizer understood, and hear yourself next to the voice. Sentences only; no score."
           : "Off. Turn it on to read each sentence aloud after it's revealed and see which words the speech recognizer understood."
    }
}

/// The options during a round: the same sections in a sheet.
struct DiktatOptionsSheet: View {
    let voices: [DiktatVoiceOption]
    let showsWriting: Bool
    let showsMusic: Bool
    /// Verstanden? (a sentence round on a device that can record).
    var showsReadAloud = false

    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            List {
                if showsWriting { DiktatWritingSection() }
                if !voices.isEmpty { DiktatVoiceSection(voices: voices) }
                if showsMusic { DiktatMusicSection() }
                DiktatSpellingSection()
                if showsReadAloud { DiktatReadAloudSection() }
            }
            .themedListScreen()
            .navigationTitle("Optionen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}
