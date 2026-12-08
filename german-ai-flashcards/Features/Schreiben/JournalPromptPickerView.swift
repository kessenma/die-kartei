//
//  JournalPromptPickerView.swift
//  german-ai-flashcards
//
//  Where an essay starts: a prompt. Vorschlag is the coach's pick (a bank prompt that practises a
//  shaky structure at the learner's level, else one at random); Bank browses the shipped prompts
//  by topic; Vom Tutor has the downloaded tutor write one on a topic, through the gate, with the
//  bank as fallback; Eigenes Thema is the learner's own. Whichever way, the prompt is frozen on
//  the new entry.
//
//  Shared with Android: the level, the coach's shaky structures, the tutor and where the new essay
//  goes come from a `JournalPromptHost` (iOS: `JournalPromptBox`, JournalPromptPickerView+Platform.swift).
//

import SwiftUI

struct JournalPromptPickerView: View {
    let host: any JournalPromptHost

    @Environment(\.dismiss) var dismiss

    enum Tab: String, CaseIterable, Identifiable {
        case suggestion, bank, tutor, own
        var id: String { rawValue }
        var label: String {
            switch self {
            case .suggestion: "Vorschlag"
            case .bank: "Bank"
            case .tutor: "Vom Tutor"
            case .own: "Eigenes"
            }
        }
    }

    @State var tab: Tab = .suggestion
    @State var level: CEFRLevel = .a2
    @State var suggestion: WritingPrompt?
    @State var suggestionIsCoachPick = false
    @State var shown: Set<String> = []
    @State var topic = ""
    @State var tutorPrompt: String?
    @State var tutorNote: String?
    @State var generating = false
    @State var ownPrompt = ""
    @State var ownTarget = true

    private var shaky: [GrammarFocus] { host.shakyFocuses }

    private var tutorAvailable: Bool { host.tutorAvailable }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("", selection: $tab) {
                        ForEach(Tab.allCases) { Text($0.label).tag($0) }
                    }
                    .promptTabPickerStyle()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    Picker(BilingualLabel.text("Niveau · Level"), selection: $level) {
                        ForEach([CEFRLevel.a1, .a2, .b1, .b2]) { Text($0.rawValue).tag($0) }
                    }
                }
                .themedListRow()

                switch tab {
                case .suggestion: suggestionSection
                case .bank: bankSection
                case .tutor: tutorSection
                case .own: ownSection
                }
            }
            .themedListScreen()
            .navigationTitle("Neuer Aufsatz")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear {
                level = WritingPromptBank.bankLevel(for: host.declaredLevel)
                if suggestion == nil { suggest() }
            }
            .onChange(of: level) { _, _ in shown = []; suggest() }
        }
    }

    // MARK: - Vorschlag

    @ViewBuilder private var suggestionSection: some View {
        Section {
            if let suggestion {
                promptCard(de: suggestion.de, en: suggestion.en, focus: suggestion.grammarFocus,
                           target: suggestion.targetWords, scaffold: suggestion.scaffold)
                Button {
                    start(prompt: suggestion, source: suggestionIsCoachPick ? .coach : .bank)
                } label: {
                    Label(BilingualLabel.text("Schreiben · Write this one"), decorativeSystemImage: "square.and.pencil")
                }
                Button {
                    suggest()
                } label: {
                    Label(BilingualLabel.text("Anderer Vorschlag · Another"), decorativeSystemImage: "shuffle")
                }
            } else {
                Text("No prompts at this level.").foregroundStyle(.secondary)
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Vorschlag · Suggested")).themedSectionHeader()
        } footer: {
            if suggestionIsCoachPick, let focus = suggestion?.grammarFocus {
                Text("Picked for your \(focus.germanLabel): the coach counts it as shaky.")
                    .font(.caption2)
            } else {
                Text("A prompt at your level. When the coach has a shaky structure on file, the suggestion practises it.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    private func suggest() {
        if let current = suggestion { shown.insert(current.id) }
        if let pick = WritingPromptBank.coachPick(level: level, kind: .aufsatz, shaky: shaky, excluding: shown) {
            suggestion = pick
            suggestionIsCoachPick = true
        } else {
            suggestion = WritingPromptBank.random(level: level, kind: .aufsatz, excluding: shown)
            suggestionIsCoachPick = false
        }
    }

    // MARK: - Bank

    @ViewBuilder private var bankSection: some View {
        let topics = WritingPromptBank.topics(level: level, kind: .aufsatz)
        #if os(Android)
        // SkipUI's List draws Sections made by a ForEach as plain header rows, so on Android the
        // bank is one Section with each topic's name as a row above its prompts.
        Section {
            ForEach(BankRow.rows(topics: topics, prompts: WritingPromptBank.prompts(level: level, kind: .aufsatz))) { row in
                if let prompt = row.prompt {
                    bankButton(prompt)
                } else {
                    Text(row.topic.capitalized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .padding(.top, 6)
                }
            }
        }
        .themedListRow()
        #else
        ForEach(topics, id: \.self) { topicName in
            Section {
                ForEach(WritingPromptBank.prompts(level: level, kind: .aufsatz).filter { $0.topics.first == topicName }) { prompt in
                    bankButton(prompt)
                }
            } header: {
                Text(topicName.capitalized).themedSectionHeader()
            }
            .themedListRow()
        }
        #endif
    }

    private func bankButton(_ prompt: WritingPrompt) -> some View {
        Button {
            start(prompt: prompt, source: .bank)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(prompt.de).font(.callout).foregroundStyle(.primary)
                HStack(spacing: 6) {
                    Text(prompt.en)
                    if let focus = prompt.grammarFocus { Text("· \(focus.germanLabel)") }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// A topic's name or one of its prompts, for the bank as one flat list (Android).
    struct BankRow: Identifiable {
        var topic: String
        var prompt: WritingPrompt?
        var id: String { prompt.map { "prompt:\($0.id)" } ?? "topic:\(topic)" }

        static func rows(topics: [String], prompts: [WritingPrompt]) -> [BankRow] {
            topics.flatMap { topic in
                [BankRow(topic: topic)] + prompts.filter { $0.topics.first == topic }.map { BankRow(topic: topic, prompt: $0) }
            }
        }
    }

    // MARK: - Vom Tutor

    @ViewBuilder private var tutorSection: some View {
        Section {
            TextField(BilingualLabel.choose(both: "Thema · Topic (e.g. mein Haustier, Umzug, Prüfungsangst)",
                                            de: "Thema (z. B. mein Haustier, Umzug, Prüfungsangst)",
                                            en: "Topic (e.g. mein Haustier, Umzug, Prüfungsangst)"), text: $topic)
            Button {
                Task { await generate() }
            } label: {
                HStack {
                    Label(BilingualLabel.text("Vorschlag holen · Ask the tutor"), decorativeSystemImage: "sparkles")
                    if generating { Spacer(); ProgressView() }
                }
            }
            .disabled(!tutorAvailable || generating || topic.trimmingCharacters(in: .whitespaces).isEmpty)
            if let tutorPrompt {
                promptCard(de: tutorPrompt, en: nil, focus: nil, target: nil, scaffold: nil)
                Button {
                    start(de: tutorPrompt, en: nil, id: nil, source: .tutor, focus: nil, target: level.essayWordRange)
                } label: {
                    Label(BilingualLabel.text("Schreiben · Write this one"), decorativeSystemImage: "square.and.pencil")
                }
            }
            if let tutorNote {
                Text(tutorNote).font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Vom Tutor · From the tutor")).themedSectionHeader()
        } footer: {
            Text(tutorAvailable
                 ? "The downloaded tutor writes one prompt on your topic. It is checked to be German, short and a question or an instruction; otherwise a bank prompt stands in."
                 : "No tutor is downloaded. Download one under Settings ▸ Model & Downloads, or pick from the bank.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private func generate() async {
        generating = true
        tutorNote = nil
        defer { generating = false }
        guard let tutor = host.makeTutor() else {
            tutorNote = "No tutor is downloaded."
            return
        }
        if let why = await tutor.prepare() {
            tutorNote = why
            return
        }
        let reply = try? await tutor.reply(system: WritingTutorCheck.promptGenerationSystem(level: level),
                                           user: WritingTutorCheck.promptGenerationUser(topic: topic, kind: .aufsatz),
                                           maxTokens: WritingTutorCheck.promptMaxTokens)
        if let accepted = reply.flatMap(WritingPromptGate.accept) {
            tutorPrompt = accepted
        } else if let fallback = WritingPromptBank.random(level: level, kind: .aufsatz) {
            tutorPrompt = fallback.de
            tutorNote = "The tutor's prompt didn't pass the check, so here is one from the bank."
        } else {
            tutorNote = "The tutor's prompt didn't pass the check. Try another topic."
        }
    }

    // MARK: - Eigenes

    @ViewBuilder private var ownSection: some View {
        Section {
            TextField(BilingualLabel.text("Deine Aufgabe · Your own prompt, in German"), text: $ownPrompt, axis: .vertical)
                .lineLimit(2...4)
            Toggle("Ziel \(level.essayWordRange.lowerBound)–\(level.essayWordRange.upperBound) Wörter", isOn: $ownTarget)
            Button {
                start(de: ownPrompt.trimmingCharacters(in: .whitespacesAndNewlines), en: nil, id: nil, source: .own,
                      focus: nil, target: ownTarget ? level.essayWordRange : nil)
            } label: {
                Label(BilingualLabel.text("Schreiben · Write"), decorativeSystemImage: "square.and.pencil")
            }
            .disabled(ownPrompt.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text(verbatim: BilingualLabel.text("Eigenes Thema · Your own")).themedSectionHeader()
        } footer: {
            Text("A question from class, a letter you really have to write, anything. The target length is the level's; turn it off for free length.")
                .font(.caption2)
        }
        .themedListRow()
    }

    // MARK: - Shared

    private func promptCard(de: String, en: String?, focus: GrammarFocus?, target: WritingPrompt.Target?, scaffold: [String]?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(de).font(.body.weight(.semibold))
            if let en { Text(en).font(.caption).foregroundStyle(.secondary) }
            HStack(spacing: 10) {
                if let target { Label("\(target.min)–\(target.max) Wörter", decorativeSystemImage: "text.alignleft") }
                if let focus { Label(focus.germanLabel, decorativeSystemImage: "tag") }
            }
            .font(.caption2).foregroundStyle(.secondary)
            if let scaffold, !scaffold.isEmpty {
                Text(scaffold.joined(separator: "  ·  "))
                    .font(.caption2.italic()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func start(prompt: WritingPrompt, source: JournalPromptSource) {
        start(de: prompt.de, en: prompt.en, id: prompt.id, source: source, focus: prompt.grammarFocus,
              target: prompt.targetWords.map { $0.min...$0.max })
    }

    private func start(de: String, en: String?, id: String?, source: JournalPromptSource, focus: GrammarFocus?, target: ClosedRange<Int>?) {
        host.startEssay(de: de, en: en, promptID: id, source: source, focus: focus, target: target, level: level)
        dismiss()
    }
}
