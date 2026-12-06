import SwiftUI

// The New Story form's sections, moved out of StorySetupView unchanged so Android's New Story
// screen shows the same form (it links this file). Each owner keeps the settings and the run;
// these only draw and edit what they're handed.

/// What should the story be about: the topic field, Surprise me, Browse 100 ideas.
struct StoryTopicSection: View {
    @Binding var topic: String
    var topicFocused: FocusState<Bool>.Binding
    var onBrowse: () -> Void

    var body: some View {
        Section {
            TextField("e.g. a trip to Berlin, at the doctor's...", text: $topic)
                .focused(topicFocused)
                .onSubmit { topicFocused.wrappedValue = false }

            Button {
                if let pick = StoryStarters.random(excluding: topic.trimmingCharacters(in: .whitespaces)) {
                    topic = pick.en
                    topicFocused.wrappedValue = false
                }
            } label: {
                Label("Surprise me", decorativeSystemImage: "die.face.5.fill")
            }

            Button {
                topicFocused.wrappedValue = false
                onBrowse()
            } label: {
                Label("Browse 100 ideas", decorativeSystemImage: "square.grid.2x2.fill")
            }
        } header: {
            Text("What should the story be about?").themedSectionHeader()
        }
    }
}

/// Style, level and Leicht lesen.
struct StoryStyleLevelSection: View {
    var genre: StoryGenre
    @Binding var level: CEFRLevel
    /// Leicht lesen (roadmap item 7): one level below the learner's, at their level's length.
    @Binding var easyReading: Bool
    /// The learner's own level (the app-wide anchor this story's level starts from).
    var germanLevel: CEFRLevel
    var onStyle: () -> Void

    var body: some View {
        Section {
            Button {
                onStyle()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: genre.systemImage)
                        .foregroundStyle(genre.styleAccent)
                        .frame(width: 26)
                        .font(.title3)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Style").font(.caption).foregroundStyle(.secondary)
                        Text(genre.label).foregroundStyle(.primary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                Text("Level")
                Picker("Level", selection: $level) {
                    ForEach(CEFRLevel.allCases) { level in
                        Text(level.rawValue).tag(level)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(easyReading)
            }
            .padding(.vertical, 4)

            Toggle(isOn: $easyReading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Leicht lesen · Easy reading")
                    Text("A level below yours, longer, with few new words")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .onChange(of: easyReading) { _, on in
                level = on ? germanLevel.oneBelow : germanLevel
            }
        } header: {
            Text("Story").themedSectionHeader()
        } footer: {
            Text(Self.levelFooter(level: level, easyReading: easyReading, germanLevel: germanLevel))
        }
    }

    /// Length guidance, plus — only when the learner has moved this story off their own level — a
    /// note that the change is local. Saying it unconditionally would nag on every visit.
    static func levelFooter(level: CEFRLevel, easyReading: Bool, germanLevel: CEFRLevel) -> String {
        if easyReading {
            let range = level.oneAbove.storyWordRange
            return "Leicht lesen: \(level.rawValue) language at about \(range.lowerBound)–\(range.upperBound) words, few new words. Plenty of easy text is how reading gets fast. Write now only; the queue makes regular stories."
        }
        let base = "\(level.rawValue) · \(level.englishLabel) — about \(level.storyWordRange.lowerBound)–\(level.storyWordRange.upperBound) words."
        guard level != germanLevel else { return base }
        return base + " Just for this story — your level stays \(germanLevel.rawValue)."
    }
}

/// How many questions, and which kinds.
struct StoryQuestionSetupSection: View {
    @Binding var count: Int
    @Binding var kinds: [StoryQuestion.Kind]

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Number of questions")
                Picker("Number of questions", selection: $count) {
                    ForEach([4, 6, 8, 10], id: \.self) { n in
                        Text("\(n)").tag(n)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 4)

            ForEach(StoryQuestion.Kind.allCases) { kind in
                Toggle(isOn: Binding(
                    get: { kinds.contains(kind) },
                    set: { setKind(kind, isOn: $0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kind.label)
                        Text(kind.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Questions").themedSectionHeader()
        } footer: {
            Text("Pick one or more question types; the questions are split across them.")
        }
    }

    func setKind(_ kind: StoryQuestion.Kind, isOn: Bool) {
        var set = Set(kinds)
        if isOn {
            set.insert(kind)
        } else if set.count > 1 {
            set.remove(kind)
        }
        kinds = Array(set)
    }
}

/// Translate into English afterwards.
struct StoryTranslationSetupSection: View {
    @Binding var isOn: Bool

    var body: some View {
        Section {
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Translate into English")
                    Text("Written afterwards, while you read the German.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Translation").themedSectionHeader()
        } footer: {
            if isOn {
                Text("The story opens as soon as it's written; the English is added in the background and appears under Englisch when it's ready. Leave this off and the translation is written the first time you ask for it.")
            } else {
                Text("You can always tap Englisch on the story screen to translate it then.")
            }
        }
    }
}

/// Nach der Geschichte: the Nacherzählen switch (`StoryRetell.settingKey`). `settingsHasIt` is
/// false where Settings has no Stories pane (Android); `pictures` false where stories have none.
struct StoryRetellSetupSection: View {
    @Binding var isOn: Bool
    var pictures = true
    var settingsHasIt = true

    var body: some View {
        Section {
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nacherzählen · Retell")
                    Text(pictures
                         ? "After the story: tell it again in a few German sentences, with its pictures as cues."
                         : "After the story: tell it again in a few German sentences, with its words as cues.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Nach der Geschichte · After the story").themedSectionHeader()
        } footer: {
            Text(isOn
                 ? "Your sentences are checked by the tutor like an Aufsatz; you tick the story's key points yourself."
                 : settingsHasIt
                    ? "Off: the story screen doesn't offer it. Settings ▸ Stories has the same switch."
                    : "Off: the story screen doesn't offer it.")
        }
    }
}

/// Write My Story, with whatever the owner puts under it.
struct StoryWriteSection<Footer: View>: View {
    var isDisabled: Bool
    var theme: ModelTheme
    var onWrite: () -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        Section {
            Button(action: onWrite) {
                Label("Write My Story", decorativeSystemImage: "sparkles")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(.white)
            }
            .disabled(isDisabled)
            .listRowBackground(theme.linear.opacity(isDisabled ? 0.4 : 1))
        } footer: {
            footer
        }
    }
}
