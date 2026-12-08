import SwiftUI

// The sections of the "New Conversation" screen, shared with the Android app (linked into
// DieKarteiAndroid/Sources/DieKartei/SharedViews). iOS's `ConversationSetupView` and Android's
// `GespraechView` both build their setup from them; the links to screens each app has its own
// version of (the phrase library, voice settings) come in as `PhraseLibraryDestination` and
// `VoiceSettingsDestination` from `ConversationSetupSections+Platform.swift` on each side.

// MARK: - Conversation type

/// Freestyle / From Decks / Scenario / Interview, with a line on what the type does.
struct ConversationTypeSection: View {
    @Binding var mode: ConversationMode

    var body: some View {
        Section {
            Picker("Type", selection: $mode) {
                ForEach(ConversationMode.setupCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .conversationTypePickerStyle()

            Label(mode.subtitle, decorativeSystemImage: mode.systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Conversation type").themedSectionHeader()
        }
    }
}

// MARK: - Scenario

/// The chosen scenario with Surprise me, the full list, its phrases, or the learner's own scene.
struct ConversationScenarioSection: View {
    @Binding var scenario: ConversationScenario
    @Binding var customScenario: String
    /// Active phrases in the library that this scenario works in.
    var phraseCount: Int
    var phraseLibrary: (ConversationScenario?) -> PhraseLibraryDestination

    var body: some View {
        Section {
            // Currently selected scenario
            HStack(spacing: 12) {
                Image(systemName: scenario.systemImage)
                    .frame(width: 28)
                    .foregroundStyle(.tint)
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(scenario.germanTitle).font(.body.weight(.medium))
                    Text(scenario == .custom && !customScenario.isEmpty ? customScenario : scenario.englishDescription)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Button {
                scenario = ConversationScenario.random()
            } label: {
                Label("Surprise me", decorativeSystemImage: "die.face.5.fill")
            }

            NavigationLink {
                ScenarioPickerView(selected: $scenario, phraseLibrary: phraseLibrary)
            } label: {
                Label("Browse all scenarios", decorativeSystemImage: "square.grid.2x2.fill")
            }

            if scenario != .custom {
                NavigationLink {
                    phraseLibrary(scenario)
                } label: {
                    HStack {
                        Label("Phrases for this scenario", decorativeSystemImage: "ear.badge.waveform")
                        Spacer()
                        if phraseCount > 0 {
                            Text("\(phraseCount)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }
            }

            if scenario == .custom {
                TextField("Describe the situation (in English or German)…", text: $customScenario, axis: .vertical)
                    .lineLimit(2...4)
            }
        } header: {
            Text("Scenario").themedSectionHeader()
        } footer: {
            Text("A random scenario is picked for you — tap Surprise me to reroll, or browse the full list. The AI stays in character and sets the scene. Add phrases you've heard in the wild and the AI will work them in.")
                .font(.caption2)
        }
    }
}

// MARK: - Level & formality

/// The chat's CEFR level, du or Sie, and the name the tutor uses.
struct ConversationLevelSection: View {
    @Binding var level: CEFRLevel
    @Binding var formality: Formality
    @Binding var learnerName: String
    var nameFocus: FocusState<Bool>.Binding

    var body: some View {
        Section {
            Picker("Level", selection: $level) {
                ForEach(CEFRLevel.allCases) { l in
                    Text(l.rawValue).tag(l)
                }
            }
            .pickerStyle(.segmented)
            Text("\(level.rawValue) · \(level.englishLabel) — controls how complex the AI's German is.")
                .font(.caption).foregroundStyle(.secondary)

            Picker("Address me as", selection: $formality) {
                ForEach(Formality.allCases) { f in
                    Text(f.englishLabel).tag(f)
                }
            }
            .pickerStyle(.segmented)

            TextField("Your name (how the AI addresses you)", text: $learnerName)
                .textContentType(.name)
                .autocorrectionDisabled()
                .focused(nameFocus)
        } header: {
            Text("Level & formality").themedSectionHeader()
        } footer: {
            Text("Write the name the way you want to hear it: „Kyle“, or „Herr Essenmacher“ for Sie-form chats. Saved for every conversation.")
                .font(.caption2)
        }
    }
}

// MARK: - Speak or type

struct ConversationInputSection: View {
    @Binding var inputMode: ChatInputMode

    var body: some View {
        Section {
            Picker("Your turns", selection: $inputMode) {
                ForEach(ChatInputMode.allCases) { mode in
                    Label(mode.rawValue, decorativeSystemImage: mode.systemImage).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text(inputMode.subtitle)
                .font(.caption).foregroundStyle(.secondary)
        } header: {
            Text("Speak or type").themedSectionHeader()
        } footer: {
            Text("Typing is the quiet option, for a plane or an open office: replies arrive as text and nothing is spoken unless you tap play. You can switch either way mid-conversation.")
                .font(.caption2)
        }
    }
}

// MARK: - Voice in the chat

/// Hands-free turns, fillers while the tutor thinks, and German words in the German voice
/// (docs/SPRECHSPIELE.md ▸ B). All off by default; Settings ▸ Conversation shows this same section
/// (same keys), and the chat's menu switches hands-free too.
struct ConversationVoiceSection: View {
    @AppStorage(ConversationVoicePrefs.handsFreeKey) var handsFree = ConversationVoicePrefs.handsFreeDefault
    @AppStorage(ConversationVoicePrefs.fillersKey) var fillers = ConversationVoicePrefs.fillersDefault
    @AppStorage(ConversationVoicePrefs.mixedVoiceKey) var mixedVoice = ConversationVoicePrefs.mixedVoiceDefault

    var body: some View {
        Section {
            Toggle(isOn: $handsFree) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hands-free turns")
                    Text("The mic opens when the tutor is done speaking. A short pause sends your turn.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $fillers) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Fillers while the tutor thinks")
                    Text("„Hmm, mal sehen …“ when an answer takes a moment.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $mixedVoice) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("German words in the German voice")
                    Text("When the tutor explains in English, the English gets an English voice.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Voice in the chat").themedSectionHeader()
        } footer: {
            Text("Hands-free works best with headphones or in a quiet room.")
                .font(.caption2)
        }
    }
}

// MARK: - Stammtisch

/// Stammtisch for a free conversation (roadmap item 8): the switch, the reply timer and its
/// seconds, background noise, and the listener phrases into the Phrasen deck (`saveListenerPhrases`,
/// each app's own deck store).
struct StammtischSection: View {
    @Binding var stammtisch: Bool
    @Binding var timer: Bool
    @Binding var seconds: Int
    @Binding var noise: Bool
    @Binding var listenerPhrasesSaved: Bool
    var saveListenerPhrases: () -> Void

    var body: some View {
        Section {
            Toggle(isOn: $stammtisch.animation()) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Stammtisch")
                    Text("Quick turns, and the topic changes every few turns").font(.caption).foregroundStyle(.secondary)
                }
            }
            if stammtisch {
                Toggle("Reply timer", isOn: $timer.animation())
                if timer {
                    Stepper("\(seconds) seconds to start answering", value: $seconds, in: 10...60, step: 5)
                }
                Toggle("Background noise under the voice", isOn: $noise)
                Button {
                    saveListenerPhrases()
                    listenerPhrasesSaved = true
                } label: {
                    Label(listenerPhrasesSaved ? "Listener phrases are in your Phrasen deck" : "Add listener phrases to my Phrasen deck (Ach so, Genau, Echt?)",
                          decorativeSystemImage: listenerPhrasesSaved ? "checkmark" : "plus.rectangle.on.rectangle")
                }
                .disabled(listenerPhrasesSaved)
            }
        } header: {
            Text("Stammtisch").themedSectionHeader()
        } footer: {
            Text(stammtisch ? "Like a table of friends: short turns, sudden new topics, and with the timer, the tutor moves on if you say nothing. One tap sends a quick reply like „Ach so!“." : "Practise keeping up with a real conversation, not a lesson.")
        }
    }
}

// MARK: - Learning aids

struct ConversationLearningAidsSection: View {
    @Binding var autoHints: Bool
    var voiceSettings: VoiceSettingsDestination

    var body: some View {
        Section {
            Toggle("Hint every turn", isOn: $autoHints)
            NavigationLink {
                voiceSettings
            } label: {
                Label("Voice", decorativeSystemImage: "waveform")
            }
        } header: {
            Text("Learning aids").themedSectionHeader()
        } footer: {
            Text("A \u{201C}you could say\u{201D} suggestion appears after every reply. Good while you're finding your feet. More aids live in Settings.")
                .font(.caption2)
        }
    }
}

// MARK: - Grammar focus picker

/// Multi-select grammar-focus rows with a German label, English subheader, and an info button.
struct GrammarFocusPickerSection: View {
    @Binding var selected: Set<GrammarFocus>
    @State var infoFocus: GrammarFocus?

    var body: some View {
        Section {
            ForEach(GrammarFocus.allCases) { focus in
                row(focus)
            }
        } header: {
            Text("Grammar focus")
        } footer: {
            Text(selected.isEmpty
                 ? "Optional. Pick one or more structures to practice and the AI will steer the conversation toward them and prioritize them when correcting you."
                 : "The AI will steer the chat toward \(selected.count) selected structure\(selected.count == 1 ? "" : "s") and focus its corrections there.")
                .font(.caption2)
        }
        .alert(
            Text(infoFocus.map { "\($0.germanLabel) — \($0.englishLabel)" } ?? ""),
            isPresented: Binding(get: { infoFocus != nil }, set: { if !$0 { infoFocus = nil } }),
            presenting: infoFocus
        ) { _ in
            Button("Got it") {}
        } message: { focus in
            Text(focus.explanation)
        }
    }

    @ViewBuilder func row(_ focus: GrammarFocus) -> some View {
        let isOn = selected.contains(focus)
        HStack(spacing: 12) {
            Button {
                toggle(focus)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                        .imageScale(.large)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(focus.germanLabel).foregroundStyle(.primary)
                        Text(focus.englishLabel)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : .noTraits)

            Spacer()

            Button {
                infoFocus = focus
            } label: {
                Image(systemName: "info.circle").foregroundStyle(.tint)
                    .spokenAs("About \(focus.englishLabel)")
            }
            .buttonStyle(.plain)
        }
    }

    func toggle(_ focus: GrammarFocus) {
        if selected.contains(focus) { selected.remove(focus) } else { selected.insert(focus) }
    }
}

// MARK: - Deck multi-select

/// Multi-select list of the user's saved decks for deck-based conversations.
struct DeckMultiSelectSection: View {
    let decks: [ChatDeckChoice]
    @Binding var selectedIDs: Set<UUID>

    var body: some View {
        Section {
            if decks.isEmpty {
                Text("You don’t have any saved decks yet. Generate a deck first, or use Freestyle / Scenario mode.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(decks) { deck in
                    Button {
                        toggle(deck.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selectedIDs.contains(deck.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedIDs.contains(deck.id) ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                                .imageScale(.large)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(deck.topic).foregroundStyle(.primary)
                                Text("\(deck.wordCount) words")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let logo = deck.logoName {
                                Image(logo).resizable().scaledToFit()  // a11y-ok: decorative, hidden below
                                    .frame(width: 20, height: 20)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedIDs.contains(deck.id) ? .isSelected : .noTraits)
                }
            }
        } header: {
            Text("Decks")
        } footer: {
            Text("The AI weaves words from the selected decks into the conversation and nudges you to use them.")
                .font(.caption2)
        }
    }

    func toggle(_ id: UUID) {
        if selectedIDs.contains(id) { selectedIDs.remove(id) } else { selectedIDs.insert(id) }
    }
}
