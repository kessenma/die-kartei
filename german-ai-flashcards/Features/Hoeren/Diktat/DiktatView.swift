//
//  DiktatView.swift
//  german-ai-flashcards
//
//  Diktat: hear a sentence, write it, see it word by word (docs/HOEREN.md ▸ Diktat). Misses are
//  split into "ending only" (the stem was heard) and "word", because in German the meaning sits
//  at the ends of words (FSI lesson 8). DLI-STRAT 1c is the instruction on screen: write what you
//  understand, then fill the gaps from the grammar.
//
//  A deck round (Diktat ▸ Wörter, `DiktatWordSource`) dictates single cards the same way. After the
//  reveal an optional second try ("Nochmal schreiben") is written with the answer in view and kept
//  as `HoerenItem.corrected`; the first attempt stays the score. The word the sentence was picked
//  for is set in bold (`DiktatHighlight`). A typo (one letter off in a long word) counts as heard
//  unless spelling is strict (`DiktatScorer`, `DiktatPrefs.strictKey`).
//
//  Options (`DiktatOptionsSections`): on an iPad the answer is written with the Pencil (Scribble,
//  or ink that stays and is checked by the learner) or typed; voices per word; what other apps'
//  music does. The iPad's writing area is a panel the learner moves and resizes, drawn by iOS's
//  `DiktatView+Pencil.swift`; this file only leaves room for it (`DiktatDevice.pencilAvailable`
//  is false on phones, the Mac and Android). A finished round ends on `DiktatFinishView`.
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). How
//  a finished round and a saved word are stored, the dictionary behind „Save to the Hören deck“,
//  the voices and the iPad's Pencil are each app's `DiktatView+Platform.swift`.
//

#if !os(Android)
import SwiftData
#endif
import SwiftUI

struct DiktatView: View {
    let config: DiktatConfig
    /// Simulator screenshots only (`-hoeren.debugOpen diktat…`): typed and checked on appear, and the
    /// second try typed and compared. Never set by the app.
    var debugAnswer: String? = nil
    var debugSecond: String? = nil
    /// Simulator screenshots only: "options" opens the options, "finish" answers every item with
    /// `debugAnswer` and shows the finish screen, "ink" marks the first word missed in ink.
    var debugStage: String? = nil

    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @Environment(\.dismiss) var dismiss

    @AppStorage(DiktatPrefs.inputKey) var inputRaw = DiktatInput.pencil.rawValue
    @AppStorage(DiktatPrefs.inkKey) var inkRaw = DiktatInk.fade.rawValue
    @AppStorage(DiktatPrefs.musicKey) var musicRaw = HoerenMusic.duck.rawValue
    @AppStorage(DiktatPrefs.voiceModeKey) var voiceModeRaw = DiktatVoiceMode.one.rawValue
    @AppStorage(DiktatPrefs.voicesKey) var voicesRaw = ""
    @AppStorage(DiktatPrefs.strictKey) var strictSpelling = false
    /// Where the iPad's writing panel sits (`DiktatPadFrame.raw`; "" is the standard place).
    @AppStorage(DiktatPrefs.padKey) var padRaw = ""
    /// Verstanden?: read each revealed sentence aloud (off by default).
    @AppStorage(DiktatPrefs.readAloudKey) var readAloudSetting = false

    @State var sentences: [DiktatSentence]
    @State var player = HoerenPlayer()
    @State var index = 0
    @State var typed = ""
    @State var result: DiktatResult?
    @State var results: [HoerenItem] = []
    @State var startedAt = Date()
    /// The round's length, fixed when it ends (the finish screen shows it).
    @State var finishedSeconds = 0
    @State var saved = false
    @State var slow = false
    @State var savedWords: Set<String> = []
    /// The second try after the reveal, and its result (practice only, never the score).
    @State var secondTyped = ""
    @State var secondResult: DiktatResult?
    /// The second try was written in ink and the learner said it's done (nothing to compare).
    @State var secondInkDone = false
    /// Ink that stays: the learner is marking the words they missed (indices into the sentence).
    @State var inkChecking = false
    @State var inkMissed: Set<Int> = []
    /// The iPad's two Pencil pads (first answer, second try), each with its own undo. New per item.
    @State var pads = DiktatPads()
    /// The device's German voices, and the one reading the current item (nil: the app's).
    @State var voices: [DiktatVoiceOption] = []
    @State var itemVoice: String?
    @State var showOptions = false
    /// The drill's size, for the iPad's writing panel.
    @State var containerSize = CGSize.zero
    /// Bumped by Verstanden? to bring its card into view (a result under the fold).
    @State var readAloudScroll = 0
    @FocusState var fieldFocused: Bool
    @FocusState var secondFocused: Bool

    init(config: DiktatConfig, debugAnswer: String? = nil, debugSecond: String? = nil, debugStage: String? = nil) {
        self.config = config
        self.debugAnswer = debugAnswer
        self.debugSecond = debugSecond
        self.debugStage = debugStage
        _sentences = State(initialValue: config.sentences)
    }

    var sentence: DiktatSentence? { sentences.indices.contains(index) ? sentences[index] : nil }
    var finished: Bool { index >= sentences.count }
    /// Single cards from a deck rather than sentences.
    var isWords: Bool { DiktatWordSource.isDeckRound(config.sourceRaw) }
    /// Written with the Pencil on an iPad (in the movable panel).
    var usesPencil: Bool { DiktatDevice.pencilAvailable && inputRaw == DiktatInput.pencil.rawValue }
    /// Ink that stays (checked by the learner) rather than Scribble.
    var inkStays: Bool { usesPencil && inkRaw == DiktatInk.stays.rawValue }
    /// Verstanden? after the reveal: on, a device that can record (`DiktatDevice`), sentences only
    /// (not Diktat ▸ Wörter), never in the Hör-Check. The debug stages force it on.
    var readAloudOn: Bool {
        guard DiktatDevice.readAloudAvailable, !isWords, !config.sourceRaw.hasPrefix(HoerenCheck.tag + ":") else { return false }
        return readAloudSetting || (debugStage?.hasPrefix("readAloud") ?? false)
    }
    /// The second try is open: revealed, not perfect, not yet written.
    var secondTryOpen: Bool {
        guard let result else { return false }
        return !result.isPerfect && secondResult == nil && !secondInkDone
    }

    var body: some View {
        Group {
            if sentences.isEmpty {
                ContentUnavailableView("No sentences", systemImage: "text.cursor",
                                       description: Text("Pick another level or source."))
            } else if finished {
                DiktatFinishView(results: results, seconds: finishedSeconds, isWords: isWords,
                                 onAgain: restart, onDone: { dismiss() })
            } else if let sentence {
                drill(sentence)
            }
        }
        .navigationTitle(HoerenRoundKind.diktat.germanLabel)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(finished ? "Done" : "End") {
                    saveIfNeeded()
                    dismiss()
                }
            }
            if !finished {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showOptions = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .spokenAs("Options")
                    }
                }
            }
        }
        .sheet(isPresented: $showOptions) {
            DiktatOptionsSheet(voices: voices, showsWriting: DiktatDevice.pencilAvailable,
                               showsMusic: DiktatDevice.musicAvailable,
                               showsReadAloud: DiktatDevice.readAloudAvailable && !isWords)
        }
        .themedScreen()
        .onAppear {
            voices = DiktatDevice.voices()
            pickVoice()
            if let debugAnswer, let sentence {
                runDebug(debugAnswer, sentence)
            } else {
                playCurrent(after: 0.5)
            }
        }
        .task {
            // Android's speech engine lists its voices once it is up (iOS has them at once).
            var tries = 0
            while voices.isEmpty && tries < 8 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                voices = DiktatDevice.voices()
                tries += 1
            }
        }
        .onDisappear {
            player.stop()
            saveIfNeeded()
        }
    }

    // MARK: - Drill

    private func drill(_ sentence: DiktatSentence) -> some View {
        let insets = pencilInsets(in: containerSize)
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        ProgressView(value: Double(index), total: Double(max(1, sentences.count)))
                            .tint(HoerenTile.tint)
                        Text(isWords ? "Wort \(index + 1) von \(sentences.count)" : "Satz \(index + 1) von \(sentences.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    controls(sentence)

                    if DiktatDevice.pencilAvailable && result == nil && !inkChecking {
                        DiktatInputToggle()
                            .readableWidth(320)
                    }

                    if let result {
                        resultCard(result, sentence: sentence)
                        if !result.isPerfect {
                            secondTryCard(sentence)
                        }
                        if readAloudOn {
                            // Jetzt du: its own Überspringen / Nochmal / Weiter (each app's platform file).
                            readAloudStep(sentence)
                                .id("readAloud")
                        } else {
                            nextButton
                        }
                    } else if inkChecking {
                        selfCheckCard(sentence)
                    } else if usesPencil {
                        Text(isWords ? "Write the word in the writing area. A noun gets its article: der, die or das."
                                     : "Write what you hear in the writing area. Where you miss a word, let the grammar fill the gap.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        writingField(sentence)
                    }
                }
                .padding(20)
                .padding(.top, CGFloat(insets.top))
                .padding(.bottom, CGFloat(insets.bottom))
                .readableWidth(640)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: readAloudScroll) {
                withAnimation { proxy.scrollTo("readAloud", anchor: .top) }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { containerSize = $0 }
        .overlay {
            if usesPencil && (result == nil || secondTryOpen) {
                pencilPanel(sentence, in: containerSize)
            }
        }
    }

    private func controls(_ sentence: DiktatSentence) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 18) {
                Button {
                    if player.isPlaying { player.stop() } else { play(sentence) }
                } label: {
                    Image(systemName: player.isPlaying ? "stop.fill" : (player.plays == 0 ? "play.fill" : "arrow.counterclockwise"))
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 76, height: 76)
                        .background(HoerenTile.tint, in: Circle())
                        .spokenAs(player.isPlaying ? "Stop" : "Play")
                }
                .buttonStyle(.plain)

                if config.playback == .study {
                    Toggle(isOn: $slow) {
                        Label("Langsam", decorativeSystemImage: "tortoise")
                    }
                    .toggleStyle(.button)
                    .tint(HoerenTile.tint)
                }
            }
            Text(player.plays <= 1 ? (config.playback == .singlePass ? "Heard once. A replay is allowed, and counted." : "Replay and slow down as often as you need.")
                                   : "Played \(player.plays)×")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let name = voiceName(itemVoice) {
                Text("Stimme: \(name)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func writingField(_ sentence: DiktatSentence) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            answerField($typed, prompt: "Write what you hear", focus: $fieldFocused)

            letterStrip { typed.append($0) }

            Text(isWords ? "Write the word as you hear it. A noun gets its article: der, die or das."
                         : "Write every word you catch. Where you miss one, let the grammar fill the gap: which ending does the case need?")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                check(sentence)
            } label: {
                Text("Prüfen · Check").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(HoerenTile.tint)
            .disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || player.plays == 0)
        }
    }

    /// The answer field; the second try uses the same one, so both are the same size.
    private func answerField(_ text: Binding<String>, prompt: String, focus: FocusState<Bool>.Binding) -> some View {
        TextField(prompt, text: text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(.title3)
            .lineLimit(isWords ? 1...3 : 2...6)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused(focus)
            .padding(14)
            .themedCard()
    }

    private func resultCard(_ result: DiktatResult, sentence: DiktatSentence) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(result.rightCount) of \(result.referenceCount) words")
                    .font(.headline)
                Spacer()
                if result.isPerfect {
                    // A typo counts as heard, but it isn't spelled perfectly.
                    Label(result.typos.isEmpty ? "Perfekt" : "Gehört · Heard", decorativeSystemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
            }

            DiktatDiffView(result: result,
                           bold: isWords ? [] : DiktatHighlight.tokenIDs(target: sentence.target ?? DiktatHighlight.target(fromHeadword: sentence.headword), in: result))

            if isWords, let english = sentence.english, !english.isEmpty {
                Text(english)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            DiktatLegend(result: result)

            saveButtons(result, sentence: sentence)
        }
        .padding(16)
        .themedCard()
        .tint(HoerenTile.tint)
    }

    private var nextButton: some View {
        Button {
            next()
        } label: {
            Text(index + 1 < sentences.count ? "Weiter · Next" : "Fertig · Finish")
                .font(.headline).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(HoerenTile.tint)
    }

    /// The ä ö ü ß strip: the field has autocorrect off, and a German keyboard isn't a given.
    func letterStrip(_ add: @escaping (String) -> Void) -> some View {
        HStack(spacing: 8) {
            ForEach(["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"], id: \.self) { letter in
                Button(letter) { add(letter) }
                    .font(.body.weight(.medium))
                    .buttonStyle(.bordered)
            }
        }
        .tint(HoerenTile.tint)
    }

    /// The sentence to copy from, in the second try's own card, so it's in view while writing.
    private func answerLine(_ sentence: DiktatSentence) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Die Antwort · The answer")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(sentence.text)
                .font(.title3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Nochmal schreiben: write it again with the answer in view, in a card of its own under the
    /// result, as large as the first answer. Optional; the first try stays the score, this one is
    /// kept beside it (`HoerenItem.corrected`). On an iPad with the Pencil it is written in the
    /// writing panel (its own pad or field, its own undo) and only the outcome shows here.
    private func secondTryCard(_ sentence: DiktatSentence) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Nochmal schreiben · Write it again", decorativeSystemImage: "square.and.pencil")
                .font(.headline)
            if let second = secondResult {
                DiktatDiffView(result: second)
                Label(second.isPerfect ? "Jetzt richtig · Right this time"
                                       : "\(second.rightCount) of \(second.referenceCount) words this time",
                      decorativeSystemImage: second.isPerfect ? "checkmark.circle.fill" : "arrow.uturn.left.circle")
                    .font(.caption)
                    .foregroundStyle(second.isPerfect ? Color.green : Color.secondary)
            } else if secondInkDone {
                Label("Written again in ink. Your score stays the first try.", decorativeSystemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if usesPencil {
                Text("Write it once more in the writing area, with the answer above it. Your score stays the first try.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                answerLine(sentence)
                Text("Copy it once, to fix it in your hand. Your score stays the first try.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                answerField($secondTyped, prompt: "Write it once more", focus: $secondFocused)
                letterStrip { secondTyped.append($0) }
                Button {
                    checkSecond(sentence)
                } label: {
                    Text("Vergleichen · Compare").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(HoerenTile.tint)
                .disabled(secondTyped.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    /// Ink that stays: the sentence word by word; the learner taps the ones they didn't get.
    private func selfCheckCard(_ sentence: DiktatSentence) -> some View {
        let words = DiktatScorer.words(sentence.text)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Vergleichen · Check it yourself")
                .font(.headline)
            Text("Here is what was said. Tap every word you didn't write, or wrote wrong.")
                .font(.callout)
                .foregroundStyle(.secondary)
            WrapLayout(spacing: 8) {
                ForEach(Array(words.enumerated()), id: \.offset) { i, word in
                    let missed = inkMissed.contains(i)
                    Button {
                        if missed { inkMissed.remove(i) } else { inkMissed.insert(i) }
                    } label: {
                        Text(word.leading + word.core + word.trailing)
                            .font(.title3)
                            .strikethrough(missed)
                            .foregroundStyle(missed ? Color.red : Color.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8)
                                .fill(missed ? Color.red.opacity(0.12) : Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(missed ? .isSelected : .noTraits)
                    .accessibilityHint("Marks this word as missed")
                }
            }
            if isWords, let english = sentence.english, !english.isEmpty {
                Text(english).font(.callout).foregroundStyle(.secondary)
            }
            Button {
                finishInkCheck(sentence)
            } label: {
                Text(inkMissed.isEmpty ? "Alles richtig · All right" : "Fertig · Done (\(inkMissed.count) missed)")
                    .font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(HoerenTile.tint)
        }
        .padding(16)
        .themedCard()
    }

    /// The sentence's headword when it was missed; otherwise up to three missed words, with the
    /// dictionary's English.
    @ViewBuilder
    private func saveButtons(_ result: DiktatResult, sentence: DiktatSentence) -> some View {
        let candidates = saveCandidates(result, sentence: sentence)
        if !candidates.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(candidates, id: \.german) { word in
                    let done = savedWords.contains(word.german)
                    Button {
                        saveToHoerenDeck(german: word.german, english: word.english, sentence: sentence.text)
                        savedWords.insert(word.german)
                    } label: {
                        Label(done ? "„\(word.german)“ is in the Hören deck" : "Save „\(word.german)“ to the Hören deck",
                              decorativeSystemImage: done ? "checkmark" : "plus.rectangle.on.rectangle")
                            .font(.callout)
                    }
                    .disabled(done)
                }
            }
        }
    }

    private func saveCandidates(_ result: DiktatResult, sentence: DiktatSentence) -> [(german: String, english: String)] {
        let missed = result.tokens.filter { $0.reference != nil && !$0.cls.countsRight }
        guard !missed.isEmpty else { return [] }
        if let head = sentence.headword {
            return [(german: head, english: sentence.headwordEnglish ?? "")]
        }
        // Content words only: nouns first, then longer words, and only ones the dictionary knows.
        // "ist" or "und" in the Hören deck would be noise.
        let words = missed.filter { $0.cls == .word }.compactMap(\.reference)
            .filter { $0.count >= 4 && !DiktatScorer.isDeterminer($0) }
            .sorted { ($0.first?.isUppercase == true ? 0 : 1) < ($1.first?.isUppercase == true ? 0 : 1) }
        return words.prefix(3).compactMap { word in
            guard let found = dictionaryEntry(word) else { return nil }
            let german = found.article.map { "\($0) \(word)" } ?? word
            return (german: german, english: found.english)
        }
    }

    func voiceName(_ id: String?) -> String? {
        guard let id else { return nil }
        return voices.first { $0.id == id }?.name
    }

    // MARK: - Flow

    /// Plays the item in its voice, with the music rule (iOS).
    func play(_ sentence: DiktatSentence, onNaturalEnd: (() -> Void)? = nil) {
        player.voice = itemVoice
        player.music = DiktatDevice.musicAvailable ? (HoerenMusic(rawValue: musicRaw) ?? .duck) : nil
        player.play(sentence.text, slow: slow, onNaturalEnd: onNaturalEnd)
    }

    /// The voice for the current item, from the options (`DiktatVoicePlan`).
    func pickVoice() {
        var rng = SystemRandomNumberGenerator()
        itemVoice = DiktatVoicePlan.voice(at: index, mode: DiktatVoiceMode(rawValue: voiceModeRaw) ?? .one,
                                          chosen: DiktatPrefs.voices(from: voicesRaw),
                                          installed: voices.map(\.id), previous: itemVoice, rng: &rng)
    }

    private func playCurrent(after delay: Double) {
        guard let sentence else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard self.sentence?.text == sentence.text, result == nil, player.plays == 0 else { return }
            // With the Pencil the keyboard would cover the writing area: no focus then.
            play(sentence) { if !usesPencil { fieldFocused = true } }
        }
    }

    /// A fresh item record for the current sentence.
    private func record(for sentence: DiktatSentence) -> HoerenItem {
        var record = HoerenItem(id: index, expected: sentence.text, spoken: sentence.text)
        record.replays = player.replays
        record.slow = player.slowUsed
        record.sentenceSourceRaw = sentence.source.rawValue
        record.headword = sentence.headword
        record.headwordEnglish = sentence.headwordEnglish
        record.voice = itemVoice
        return record
    }

    func check(_ sentence: DiktatSentence) {
        guard result == nil else { return }
        player.stop()
        let scored = DiktatScorer.score(reference: sentence.text, typed: typed, focusByWord: sentence.focuses,
                                        firstWordCaseFree: !isWords, strictSpelling: strictSpelling)
        var item = record(for: sentence)
        item.typed = typed
        item.correct = scored.isPerfect
        item.diktat = scored
        results.append(item)
        result = scored
        fieldFocused = false
        // The first answer is done: its typing must not be undone from the second try's field.
        clearTextUndo()
    }

    /// Ink that stays: show the sentence to compare with; the pad is locked as it was.
    func beginInkCheck() {
        guard result == nil, !inkChecking else { return }
        player.stop()
        inkMissed = []
        inkChecking = true
        lockFirstPad()
    }

    func finishInkCheck(_ sentence: DiktatSentence) {
        guard result == nil else { return }
        let scored = DiktatScorer.selfChecked(reference: sentence.text, missed: inkMissed)
        var item = record(for: sentence)
        item.correct = scored.isPerfect
        item.diktat = scored
        item.selfChecked = true
        results.append(item)
        result = scored
        inkChecking = false
    }

    func checkSecond(_ sentence: DiktatSentence) {
        guard secondResult == nil, let last = results.indices.last, results[last].id == index else { return }
        let text = secondTyped.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        results[last].corrected = text
        secondResult = DiktatScorer.score(reference: sentence.text, typed: text, focusByWord: sentence.focuses,
                                          firstWordCaseFree: !isWords, strictSpelling: strictSpelling)
        secondFocused = false
        clearTextUndo()
    }

    /// The second try written in ink: kept as written, nothing compared.
    func finishSecondInk() {
        guard !secondInkDone, let last = results.indices.last, results[last].id == index else { return }
        results[last].secondInk = true
        secondInkDone = true
    }

    private func clearItem() {
        result = nil
        typed = ""
        secondTyped = ""
        secondResult = nil
        secondInkDone = false
        inkChecking = false
        inkMissed = []
        pads = DiktatPads()
        clearTextUndo()
    }

    /// The last item's Verstanden? counts (practice only: not the score, the schedule or the coach).
    func noteReadAloud(_ record: ReadAloudRecord) {
        guard let last = results.indices.last, results[last].id == index else { return }
        results[last].readAloud = record
    }

    func next() {
        clearItem()
        player.reset()
        index += 1
        if finished {
            finishedSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
            saveIfNeeded()
        } else {
            pickVoice()
            playCurrent(after: 0.3)
        }
    }

    private func restart() {
        saveIfNeeded()
        var rng = SystemRandomNumberGenerator()
        if config.sourceRaw.hasPrefix("course:") || isWords {
            sentences = config.sentences.shuffled(using: &rng)
        } else {
            let kinds = Set(config.sourceRaw.split(separator: ",").compactMap { DiktatSourceKind(rawValue: String($0)) })
            sentences = DiktatSentenceBank.round(level: config.level, sources: kinds, count: config.sentences.count, rng: &rng)
        }
        results = []
        clearItem()
        saved = false
        savedWords = []
        startedAt = Date()
        finishedSeconds = 0
        player.reset()
        index = 0
        pickVoice()
        playCurrent(after: 0.4)
    }

    private func saveIfNeeded() {
        guard !saved, !results.isEmpty else { return }
        saved = true
        saveRound()
    }

    /// Simulator screenshots: the states a launch argument asks for.
    private func runDebug(_ answer: String, _ sentence: DiktatSentence) {
        if debugStage == "finish" || debugStage == "finishReadAloud" {
            for (i, s) in sentences.enumerated() {
                index = i
                // The first as answered, the second with a typo, the rest right.
                typed = i == 0 ? answer : (i == 1 ? s.text.replacingOccurrences(of: "ss", with: "s") : s.text)
                check(s)
                if i == 0, let debugSecond {
                    secondTyped = debugSecond
                    checkSecond(s)
                }
                result = nil
            }
            results = results.enumerated().map { i, item in
                var copy = item
                copy.replays = i % 2
                if debugStage == "finishReadAloud" {
                    // Verstanden? on two of the sentences.
                    let words = item.diktat?.referenceCount ?? 0
                    if i < 2 { copy.readAloud = ReadAloudRecord(words: words, understood: max(0, words - (i == 0 ? 2 : 0)), tries: i + 1) }
                }
                return copy
            }
            index = sentences.count
            finishedSeconds = 197
            saved = true   // a debug round is never stored
            return
        }
        if debugStage == "ink" {
            inkMissed = [0]
            inkChecking = true
            return
        }
        typed = answer
        check(sentence)
        if let debugSecond {
            secondTyped = debugSecond
            checkSecond(sentence)
        }
        if debugStage == "options" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showOptions = true }
        }
    }
}

// MARK: - Word by word

/// The sentence as the learner should have written it, each word marked by what happened to it.
struct DiktatDiffView: View {
    let result: DiktatResult
    /// Reference tokens set in bold: the word the sentence was picked for (`DiktatHighlight`).
    var bold: Set<Int> = []

    /// A typo's colour (one letter off, counted as heard).
    static let typoColor = Color.purple

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(result.tokens) { token in
                tokenView(token)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func tokenView(_ token: DiktatToken) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(display(token))
                .font(.title3)
            if let under = underline(token) {
                Text(under)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .strikethrough(token.cls != .capital && token.cls != .typo)
            }
        }
    }

    private func display(_ token: DiktatToken) -> AttributedString {
        guard let reference = token.reference else {
            var extra = AttributedString(token.typed ?? "")
            extra.foregroundColor = .secondary
            extra.strikethroughStyle = .single
            return extra
        }
        var out = AttributedString(token.leading)
        switch token.cls {
        case .right:
            var w = AttributedString(reference)
            if bold.contains(token.id) { w.inlinePresentationIntent = .stronglyEmphasized }
            out += w
        case .capital:
            var w = AttributedString(reference)
            w.foregroundColor = .blue
            if bold.contains(token.id) { w.inlinePresentationIntent = .stronglyEmphasized }
            out += w
        case .typo:
            // The word in the typo colour, the letters that were off in bold and underlined.
            let span = DiktatScorer.typoSpans(reference: reference, typed: token.typed ?? "")?.reference
            out += Self.marked(reference, span: span, color: Self.typoColor, boldRest: bold.contains(token.id))
        case .umlautEszett:
            var w = AttributedString(reference)
            w.foregroundColor = .orange
            w.inlinePresentationIntent = .stronglyEmphasized
            out += w
        case .ending:
            let typed = token.typed ?? ""
            let shared = zip(reference.lowercased(), typed.lowercased()).prefix { $0 == $1 }.count
            let stem = String(reference.prefix(shared))
            var ending = AttributedString(String(reference.dropFirst(shared)))
            ending.foregroundColor = .orange
            ending.inlinePresentationIntent = .stronglyEmphasized
            ending.underlineStyle = .single
            out += AttributedString(stem) + ending
        case .word, .extra:
            var w = AttributedString(reference)
            w.foregroundColor = .red
            w.inlinePresentationIntent = .stronglyEmphasized
            out += w
        }
        out += AttributedString(token.trailing)
        return out
    }

    /// `word` in `color`, with the characters in `span` bold and underlined.
    static func marked(_ word: String, span: Range<Int>?, color: Color, boldRest: Bool = false) -> AttributedString {
        let chars = Array(word)
        guard let span, span.lowerBound <= chars.count else {
            var w = AttributedString(word)
            w.foregroundColor = color
            return w
        }
        let upper = min(span.upperBound, chars.count)
        var head = AttributedString(String(chars[0..<span.lowerBound]))
        var mid = AttributedString(String(chars[span.lowerBound..<upper]))
        var tail = AttributedString(String(chars[upper...]))
        head.foregroundColor = color
        tail.foregroundColor = color
        if boldRest {
            head.inlinePresentationIntent = .stronglyEmphasized
            tail.inlinePresentationIntent = .stronglyEmphasized
        }
        mid.foregroundColor = color
        mid.inlinePresentationIntent = .stronglyEmphasized
        mid.underlineStyle = .single
        return head + mid + tail
    }

    /// What the learner wrote, under a word they got wrong.
    private func underline(_ token: DiktatToken) -> AttributedString? {
        guard let reference = token.reference else { return nil }
        switch token.cls {
        case .right: return nil
        case .capital: return AttributedString("capital")
        case .typo:
            let typed = token.typed ?? ""
            let span = DiktatScorer.typoSpans(reference: reference, typed: typed)?.typed
            return Self.marked(typed, span: span?.isEmpty == false ? span : nil, color: Self.typoColor)
        case .word: return AttributedString(token.typed ?? "—")
        default: return token.typed.map { AttributedString($0) }
        }
    }
}

/// The counts under a sentence, one line per kind of miss that happened.
struct DiktatLegend: View {
    let result: DiktatResult

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            let endings = result.endingMisses
            if !endings.isEmpty {
                let tags = Set(endings.compactMap(\.focus)).map(\.germanLabel).sorted()
                line(.orange, "Ending only: \(endings.count)" + (tags.isEmpty ? "" : " (\(tags.joined(separator: ", ")))"),
                     "You heard the word; the ending carries the grammar.")
            }
            if result.count(.umlautEszett) > 0 {
                line(.orange, "Umlaut or ß: \(result.count(.umlautEszett))", "schon and schön are different words.")
            }
            if result.wordMisses.count > 0 {
                line(.red, "Word: \(result.wordMisses.count)", nil)
            }
            if result.count(.typo) > 0 {
                line(DiktatDiffView.typoColor, "Tippfehler · Typo: \(result.count(.typo))", "One letter off. Counted as heard.")
            }
            if result.count(.capital) > 0 {
                line(.blue, "Capital letter: \(result.count(.capital))", "Counted as heard; nouns take a capital.")
            }
            if result.count(.extra) > 0 {
                line(.secondary, "Extra: \(result.count(.extra))", "Not counted against you.")
            }
        }
        .font(.caption)
    }

    private func line(_ color: Color, _ title: String, _ detail: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).fontWeight(.semibold)
            if let detail { Text(detail).foregroundStyle(.secondary) }
        }
    }
}

// MARK: - The finish

/// The end of a Diktat round: die Figur cheering and the confetti of the Schreibblatt's finish
/// (`SchreibblattJubelScene`, `BauhausConfetti`), the round's numbers (`DiktatRoundStats`), the
/// endings missed, every item word by word, and another round.
struct DiktatFinishView: View {
    let results: [HoerenItem]
    let seconds: Int
    var isWords = false
    let onAgain: () -> Void
    let onDone: () -> Void
    /// iOS's table round (`DiktatTableView`): the misses with the learner's ink, „+ Hören-Deck“ and
    /// „Nur diese nochmal“, under the numbers. Nil elsewhere (and always on Android).
    var practice: AnyView? = nil

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var replay = 0
    @State var cheered = false

    var stats: DiktatRoundStats { DiktatRoundStats(items: results, seconds: seconds) }

    private var endingsByFocus: [(GrammarFocus?, Int)] {
        let endings = results.compactMap(\.diktat).flatMap(\.endingMisses)
        let grouped = Dictionary(grouping: endings, by: { $0.focus }).mapValues(\.count)
        return grouped.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    var body: some View {
        let stats = stats
        ZStack {
            ScrollView {
                VStack(spacing: 18) {
                    SchreibblattJubelScene(restartToken: replay)
                        .frame(height: 230)
                        .readableWidth(460)
                        .contentShape(Rectangle())
                        .onTapGesture { replay += 1 }
                        .accessibilityLabel("Die Figur cheers beside a gold trophy")

                    VStack(spacing: 6) {
                        Text("Diktat geschafft")
                            .font(.largeTitle.weight(.bold))
                            .multilineTextAlignment(.center)
                        Text(stats.words == 0 ? "–" : "\(stats.wordsHeard) of \(stats.words) words heard · \(percent(stats.wordsHeard, stats.words))")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    statGrid(stats)
                        .readableWidth(560)

                    if let practice {
                        practice.readableWidth(640)
                    }

                    if !endingsByFocus.isEmpty {
                        endingsCard.readableWidth(560)
                    }

                    itemsCard.readableWidth(640)

                    VStack(spacing: 10) {
                        Button {
                            onAgain()
                        } label: {
                            Label("Noch eine Runde · Another round", decorativeSystemImage: "arrow.clockwise")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HoerenTile.tint)
                        Button {
                            onDone()
                        } label: {
                            Text("Fertig · Done").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(HoerenTile.tint)
                    }
                    .readableWidth(420)
                    .padding(.top, 6)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }

            if !reduceMotion {
                BauhausConfetti(restartToken: replay)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(.success, trigger: cheered)
        .onAppear { cheered = true }
    }

    private func percent(_ part: Int, _ whole: Int) -> String {
        whole == 0 ? "–" : "\(Int((Double(part) / Double(whole) * 100).rounded()))%"
    }

    /// One number on the finish screen.
    struct Tile: Identifiable {
        let symbol: String
        let value: String
        let german: String
        let english: String
        var id: String { german }
    }

    /// The numbers, two to a row.
    private func statGrid(_ stats: DiktatRoundStats) -> some View {
        var tiles: [Tile] = [
            Tile(symbol: "pencil.line", value: "\(stats.wordsWritten)", german: "Wörter geschrieben", english: "Words written"),
            Tile(symbol: "ear", value: "\(stats.wordsHeard) / \(stats.words)", german: "Wörter gehört", english: "Words heard"),
            Tile(symbol: "checkmark.seal", value: "\(stats.rightFirstTry) / \(stats.items)", german: "Gleich richtig",
                 english: isWords ? "Words right first try" : "Sentences right first try"),
            Tile(symbol: "arrow.counterclockwise", value: "\(stats.replays)", german: "Wiederholt", english: "Replays"),
            Tile(symbol: "character.cursor.ibeam", value: "\(stats.typos)", german: "Tippfehler", english: "Typos, counted as heard"),
            Tile(symbol: "square.and.pencil", value: "\(stats.secondTries)", german: "Nochmal geschrieben", english: "Second tries"),
            Tile(symbol: "timer", value: stats.timeLabel, german: "Zeit", english: "Time"),
        ]
        if stats.readAloud > 0 {
            // Verstanden?: its own number, never part of the Diktat's.
            tiles.append(Tile(symbol: "mic", value: "\(stats.readAloud)", german: "Laut gelesen",
                              english: "Read aloud · \(percent(stats.readAloudUnderstood, stats.readAloudWords)) of words understood"))
        }
        let rows: [[Tile]] = stride(from: 0, to: tiles.count, by: 2).map { Array(tiles[$0..<min($0 + 2, tiles.count)]) }
        return VStack(spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 10) {
                    ForEach(row) { tile in
                        statTile(tile)
                    }
                    // An odd last tile keeps its half: an invisible twin beside it (a spacer of no
                    // height squeezed the tile on Android).
                    if row.count == 1, let only = row.first {
                        statTile(only).opacity(0).accessibilityHidden(true)
                    }
                }
                #if !os(Android)
                .fixedSize(horizontal: false, vertical: true)
                #endif
            }
        }
    }

    private func statTile(_ tile: Tile) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: tile.symbol)
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 36, height: 36)
                .background(HoerenTile.tint.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(tile.value)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(tile.german)
                    .font(.caption.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(tile.english)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        #if os(Android)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        #else
        // Both tiles of a row as tall as the taller one (the row is fixed to its content).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #endif
        .themedCard()
        .accessibilityElement(children: .combine)
    }

    private var endingsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Endungen · Endings you missed").font(.headline)
            ForEach(endingsByFocus, id: \.0?.rawValue) { focus, count in
                HStack {
                    Text(focus?.germanLabel ?? "Other endings")
                    Spacer()
                    Text("×\(count)").foregroundStyle(.secondary).monospacedDigit()
                }
            }
            Text("The stem was heard and the ending wasn't. Endings tied to a case go to Coach's Notes as fill-in cards; they never change your level.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private var itemsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isWords ? "Alle Wörter · All words" : "Alle Sätze · All sentences").font(.headline)
            ForEach(results) { item in
                VStack(alignment: .leading, spacing: 4) {
                    if let d = item.diktat {
                        DiktatDiffView(result: d,
                                       bold: item.sentenceSourceRaw == DiktatSourceKind.deck.rawValue ? []
                                           : DiktatHighlight.tokenIDs(target: DiktatHighlight.target(fromHeadword: item.headword), in: d))
                    }
                    if let corrected = item.corrected {
                        Text("Nochmal: \(corrected)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if item.secondInk == true {
                        Text("Nochmal: in ink")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if item.id != results.last?.id { Divider() }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }
}
