//
//  DiktatTableView.swift
//  german-ai-flashcards
//
//  Diktat as a table, on an iPad (docs/HOEREN.md ▸ Diktat als Tabelle; the approved design B):
//  Diktat ▸ Wörter with every word a row. The left column holds a speaker per row, the right one is
//  ruled writing space: one Pencil canvas over the whole column (ink that stays), or a text field
//  per row with the keyboard. On top: Ich tippe | Weiter von selbst (Auto, the default), Langsam in
//  study mode, and the pause. Auto plays the next word once the pen has rested for the pause, with
//  a gold ring filling round the next speaker; any stroke starts it over, ▸ at the row's end (or a
//  squeeze set to Weiter) goes on at once. Every heard row keeps its speaker (a replay, counted).
//  Rows stay open until Alle aufdecken; then the speakers turn into the words and the learner marks
//  each row ✓ or ✗ (typed rows come marked by `DiktatScorer`). Fertig ends on the shared
//  `DiktatFinishView`, with the misses and their ink above the round's numbers.
//
//  The logic is pure and shared: `DiktatTableFlow` (the wait, the reveal, the marks),
//  `DiktatTableGeometry` (which row a stroke belongs to, by its middle), `DiktatTableRound` (the
//  marks as round items). Like every Diktat it never touches a card's schedule and never calls
//  `applyDrillResult`; misses reach the coach and the Hören deck as in `DiktatView`.
//
//  iOS only: phones, the Mac and Android keep the one-word `DiktatView` (the setup only offers the
//  table where `DiktatDevice.pencilAvailable`).
//

import SwiftData
import SwiftUI
#if canImport(PencilKit) && os(iOS)
import PencilKit
import UIKit
#endif

struct DiktatTableView: View {
    let config: DiktatConfig
    /// Simulator screenshots only (`-hoeren.debugOpen diktatTable…`): "auto" four rows written and
    /// the ring running, "revealed" every row written and marked in part, "finish" the finish.
    var debugStage: String? = nil

    @Environment(\.modelContext) var modelContext
    @Environment(\.dismiss) var dismiss

    @AppStorage(DiktatPrefs.tableModeKey) var modeRaw = DiktatTableMode.auto.rawValue
    @AppStorage(DiktatPrefs.tablePauseKey) var pauseSeconds = DiktatTablePause.standard
    @AppStorage(DiktatPrefs.musicKey) var musicRaw = HoerenMusic.duck.rawValue
    @AppStorage(DiktatPrefs.voiceModeKey) var voiceModeRaw = DiktatVoiceMode.one.rawValue
    @AppStorage(DiktatPrefs.voicesKey) var voicesRaw = ""
    @AppStorage(DiktatPrefs.strictKey) var strictSpelling = false
    @AppStorage("schreibblatt.paper") var paper: SchreibblattPaperStyle = .white

    @State var sentences: [DiktatSentence]
    @State var flow: DiktatTableFlow
    /// Rows in ink (the Pencil) or typed (the keyboard), fixed for the round.
    @State var ink: Bool
    @State var player = HoerenPlayer()
    @State var board = PencilBoard()
    @State var voices: [DiktatVoiceOption] = []
    /// The voice for each row, picked when the round starts and kept for its replays.
    @State var rowVoices: [String?]
    @State var typed: [String]
    /// Rows with ink in them (`DiktatTableGeometry.rowsWithInk`).
    @State var inkRows: Set<Int> = []
    @State var slow = false
    /// The table's height on screen, and the row height fixed from it for the round.
    @State var tableHeight: CGFloat = 0
    @State var rowHeight: CGFloat?
    @State var writingWidth: CGFloat = 0
    @State var results: [HoerenItem] = []
    @State var finished = false
    @State var finishedSeconds = 0
    @State var saved = false
    @State var savedWords: Set<String> = []
    @State var startedAt = Date()
    @State var showOptions = false
    /// The learner's ink per row, cut from the canvas when the round ends (the finish screen).
    @State var inkImages: [Int: Image] = [:]
    /// A new round gets a fresh canvas.
    @State var roundID = UUID()
    /// Simulator screenshots: the ring held at this much.
    @State var debugRing: Double?
    @FocusState var focusedRow: Int?

    static let wordColumn: CGFloat = 250
    static let endColumn: CGFloat = 104

    init(config: DiktatConfig, debugStage: String? = nil) {
        self.config = config
        self.debugStage = debugStage
        let defaults = UserDefaults.standard
        let mode = DiktatTableMode(rawValue: defaults.string(forKey: DiktatPrefs.tableModeKey) ?? "") ?? .auto
        let pause = defaults.object(forKey: DiktatPrefs.tablePauseKey) as? Double ?? DiktatTablePause.standard
        let input = defaults.string(forKey: DiktatPrefs.inputKey) ?? DiktatInput.pencil.rawValue
        _sentences = State(initialValue: config.sentences)
        _flow = State(initialValue: DiktatTableFlow(count: config.sentences.count, mode: mode, pause: pause))
        _ink = State(initialValue: input == DiktatInput.pencil.rawValue)
        _rowVoices = State(initialValue: Array(repeating: nil, count: config.sentences.count))
        _typed = State(initialValue: Array(repeating: "", count: config.sentences.count))
    }

    var mode: DiktatTableMode { DiktatTableMode(rawValue: modeRaw) ?? .auto }
    var study: Bool { config.playback == .study }
    var geometry: DiktatTableGeometry? {
        rowHeight.map { DiktatTableGeometry(rowHeight: Double($0), rows: sentences.count) }
    }

    var body: some View {
        Group {
            if sentences.isEmpty {
                ContentUnavailableView("No words", systemImage: "text.cursor",
                                       description: Text("Pick another deck."))
            } else if finished {
                DiktatFinishView(results: results, seconds: finishedSeconds, isWords: true,
                                 onAgain: { newRound(config.sentences.shuffled()) }, onDone: { dismiss() },
                                 practice: AnyView(practiceCard))
            } else {
                screen
            }
        }
        .navigationTitle("Diktat · Wörter")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(finished ? "Done" : "End") {
                    saveIfNeeded()
                    dismiss()
                }
            }
            if !finished {
                ToolbarItemGroup(placement: .primaryAction) {
                    Text("Wort \(min(sentences.count, max(1, flow.played))) von \(sentences.count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Button {
                        showOptions = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .spokenAs("Options")
                    }
                }
            }
        }
        .sheet(isPresented: $showOptions, onDismiss: pickVoices) {
            DiktatOptionsSheet(voices: voices, showsWriting: false, showsMusic: DiktatDevice.musicAvailable)
        }
        .themedScreen()
        .onAppear {
            voices = DiktatDevice.voices()
            pickVoices()
            offerPages()
            if let debugStage {
                runDebug(debugStage)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { perform(flow.start(slow: slow)) }
            }
        }
        .onDisappear {
            player.stop()
            saveIfNeeded()
        }
        .onChange(of: player.isPlaying) { _, playing in
            if !playing { flow.speechEnded(now: Date()) }
        }
        .task(id: flow.deadline) {
            // Auto: once the pen has rested for the pause, the next word.
            guard let deadline = flow.deadline, debugRing == nil else { return }
            let wait = deadline.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            perform(flow.tick(now: Date(), slow: slow))
        }
        .onChange(of: modeRaw) { _, _ in flow.setMode(mode, now: Date()) }
        .onChange(of: pauseSeconds) { _, seconds in flow.setPause(seconds) }
        .onChange(of: flow.played) { _, _ in offerPages() }
        .onChange(of: flow.isRevealed) { _, _ in offerPages() }
    }

    // MARK: - The screen

    @ViewBuilder
    private var screen: some View {
        if ink {
            content
                .pencilRail(board, accent: HoerenTile.tint, canvasSettings: { pauseSettings }, tips: { tips })
                .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
                .onChange(of: board.strokeCount) { _, _ in readInk() }
        } else {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            controls
            Text(hint)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            table
            if !ink && !flow.isRevealed {
                letterStrip
            }
            bottomBar
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Picker(bi: "Weiter · Next", selection: $modeRaw) {
                ForEach(DiktatTableMode.allCases) { m in
                    Text(m.label).tag(m.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 440)
            .disabled(flow.isRevealed)

            if study {
                Toggle(isOn: $slow) {
                    Label("Langsam", decorativeSystemImage: "tortoise")
                }
                .toggleStyle(.button)
                .tint(HoerenTile.tint)
            }

            if mode == .auto && !flow.isRevealed {
                Menu {
                    ForEach(DiktatTablePause.steps, id: \.self) { s in
                        Button {
                            pauseSeconds = s
                        } label: {
                            if abs(s - flow.pause) < 0.01 {
                                Label(DiktatTablePause.label(s), systemImage: "checkmark")
                            } else {
                                Text(DiktatTablePause.label(s))
                            }
                        }
                    }
                } label: {
                    Label("Pause \(DiktatTablePause.label(flow.pause))", systemImage: "timer")
                        .font(.subheadline.weight(.medium))
                }
                .tint(HoerenTile.tint)
                .accessibilityHint("How long the pen rests before the next word plays")
            }
            Spacer(minLength: 0)
        }
    }

    private var hint: AttributedString {
        if flow.isRevealed {
            var head = AttributedString("Aufgedeckt · Revealed. ")
            head.inlinePresentationIntent = .stronglyEmphasized
            return head + AttributedString(ink
                ? "Compare each row with your writing and mark it. ä is not a, ß is not ss. The app doesn't read your handwriting."
                : "The app checked what you typed. Change a mark if you disagree; ä is not a, ß is not ss.")
        }
        let noun = " Nouns with der, die or das."
        switch (mode, ink) {
        case (.tap, true):
            return AttributedString("Tap a speaker when you're ready and write the word in its row." + noun
                                    + " Tap any speaker again to hear it again (counted).")
        case (.tap, false):
            return AttributedString("Tap a speaker when you're ready and type the word in its row." + noun
                                    + " Tap any speaker again to hear it again (counted).")
        case (.auto, true):
            return AttributedString("The next word plays when you stop writing for a moment (\(DiktatTablePause.label(flow.pause)); change it beside the switch). Not done yet? Keep writing and the ring starts over. Done sooner? Tap ▸ at the end of the row.")
        case (.auto, false):
            return AttributedString("The next word plays when you stop typing for a moment (\(DiktatTablePause.label(flow.pause))). Not done yet? Keep typing and the ring starts over. Done sooner? Press Return or tap ▸.")
        }
    }

    // MARK: - The table

    private var table: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                BiText("WORT · WORD")
                    .frame(width: Self.wordColumn, alignment: .leading)
                    .padding(.leading, 16)
                Text(ink ? String.bi("DU SCHREIBST · YOUR WRITING") : String.bi("DU TIPPST · YOU TYPE"))
                    .padding(.leading, 18)
                Spacer(minLength: 0)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(height: 34)
            .background(Color.secondary.opacity(0.07))
            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    if let rowHeight {
                        rows(rowHeight)
                    }
                }
                // While writing, the table scrolls itself to the row being played, so a hand resting
                // on the glass never moves it; after the reveal it scrolls by hand.
                .scrollDisabled(ink && !flow.isRevealed)
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: flow.played) { _, played in
                    guard played > 0 else { return }
                    withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(max(0, played - 2), anchor: .top) }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                tableHeight = h
                if rowHeight == nil, h > 0 {
                    rowHeight = CGFloat(DiktatTableGeometry.rowHeight(fitting: sentences.count, in: Double(h)))
                }
            }
        }
        .background(DiktatPencilPanel<EmptyView, EmptyView>.paper)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
    }

    private func rows(_ h: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                ForEach(sentences.indices, id: \.self) { row in
                    wordCell(row)
                        .frame(width: Self.wordColumn, height: h)
                        .background(rowTint(row))
                        .overlay(alignment: .bottom) { separator }
                        .id(row)
                }
            }
            Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1, height: h * CGFloat(sentences.count))
            writingColumn(h)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { writingWidth = $0 }
            Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1, height: h * CGFloat(sentences.count))
            VStack(spacing: 0) {
                ForEach(sentences.indices, id: \.self) { row in
                    endCell(row)
                        .frame(width: Self.endColumn, height: h)
                        .background(rowTint(row))
                        .overlay(alignment: .bottom) { separator }
                }
            }
        }
    }

    private var separator: some View {
        Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 1)
    }

    /// The row being written in gold, a row marked wrong in red.
    private func rowTint(_ row: Int) -> Color {
        if flow.revealedRows.contains(row) {
            return flow.marks[row] == false ? Color.red.opacity(0.08) : Color.clear
        }
        if !flow.isRevealed && (row == flow.current || (flow.played == 0 && row == 0)) {
            return HoerenTile.tint.opacity(0.10)
        }
        return Color.clear
    }

    @ViewBuilder
    private func writingColumn(_ h: CGFloat) -> some View {
        let total = h * CGFloat(sentences.count)
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(sentences.indices, id: \.self) { row in
                    Rectangle().fill(rowTint(row))
                        .background(pageColor)
                        .frame(height: h)
                        .overlay(alignment: .bottom) { separator }
                }
            }
            if ink {
                inkCanvas(h, total: total)
            } else {
                VStack(spacing: 0) {
                    ForEach(sentences.indices, id: \.self) { row in
                        typedCell(row).frame(height: h)
                    }
                }
            }
        }
        .frame(height: total)
    }

    private var pageColor: Color {
        Color(cgColor: paper.palette.page)
    }

    @ViewBuilder
    private func inkCanvas(_ h: CGFloat, total: CGFloat) -> some View {
        #if canImport(PencilKit) && os(iOS)
        if writingWidth > 0 {
            DiktatTableCanvas(size: CGSize(width: writingWidth, height: total), rowHeight: h, rows: sentences.count,
                              style: paper, board: board, ink: debugInk(h),
                              onPenDown: { flow.penDown() },
                              onPenUp: { flow.penUp(now: Date()) })
                .id(roundID)
                .accessibilityLabel(flow.isRevealed ? "Your writing" : "Writing table. Write each word in its row with the Apple Pencil.")
        }
        #endif
    }

    // MARK: Cells

    @ViewBuilder
    private func wordCell(_ row: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(row + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .trailing)
            if flow.revealedRows.contains(row) {
                revealedWord(row)
            } else {
                speaker(row)
                speakerLabel(row)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .padding(.trailing, 8)
    }

    private func revealedWord(_ row: Int) -> some View {
        let s = sentences[row]
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.text)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if let english = s.english, !english.isEmpty {
                    Text(english)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button {
                perform(flow.tapSpeaker(row, slow: slow))
            } label: {
                Image(systemName: "speaker.wave.2")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().strokeBorder(Color.secondary.opacity(0.35)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hear \(s.text) again, counted")
        }
    }

    private enum SpeakerLook { case next, current, heard, later }

    private func look(_ row: Int) -> SpeakerLook {
        if row == flow.next { return .next }
        if row == flow.current { return .current }
        if row < flow.played { return .heard }
        return .later
    }

    private func speaker(_ row: Int) -> some View {
        let look = look(row)
        let gold = HoerenTile.tint
        let speaking = flow.speaking == row && player.isPlaying
        let filled = look == .next && mode == .tap
        return Button {
            perform(flow.tapSpeaker(row, slow: slow))
        } label: {
            ZStack {
                Circle()
                    .fill(filled ? gold : Color.clear)
                Circle()
                    .strokeBorder(look == .heard ? Color.secondary.opacity(0.45)
                                  : gold.opacity(look == .later ? 0.4 : 0.9), lineWidth: 1.5)
                Image(systemName: speaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.system(size: look == .heard ? 14 : 17, weight: .semibold))
                    .foregroundStyle(filled ? Color.white : (look == .heard ? Color.secondary : gold.opacity(look == .later ? 0.45 : 1)))
            }
            .frame(width: look == .heard ? 38 : 46, height: look == .heard ? 38 : 46)
            .overlay {
                if look == .next && mode == .auto { ring }
            }
            .frame(width: 58, height: 58)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(look == .later || (flow.isRevealed && look == .next))
        .accessibilityLabel(look == .next ? "Play word \(row + 1)" : "Hear word \(row + 1) again, counted")
    }

    /// The gold ring round the next speaker while Auto waits.
    private var ring: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: flow.deadline == nil)) { context in
            let p = debugRing ?? flow.progress(now: context.date)
            ZStack {
                if p != nil {
                    Circle().stroke(HoerenTile.tint.opacity(0.18), lineWidth: 4)
                }
                Circle()
                    .trim(from: 0, to: p ?? 0)
                    .stroke(HoerenTile.tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 56, height: 56)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func speakerLabel(_ row: Int) -> some View {
        let gold = HoerenTile.tint
        switch look(row) {
        case .next:
            if mode == .tap || flow.played == 0 {
                caption(flow.played == 0 && mode == .auto ? "gleich geht's los" : "Tippen, wenn du bereit bist", gold)
            } else {
                TimelineView(.periodic(from: .now, by: 0.25)) { context in
                    if let left = secondsLeft(context.date) {
                        caption("gleich\nin \(left) s", gold)
                    } else {
                        caption("als Nächstes", gold.opacity(0.8))
                    }
                }
            }
        case .current:
            HStack(spacing: 4) {
                caption("gehört\nnochmal: tippen", gold)
                if study { revealButton(row) }
            }
        case .heard:
            HStack(spacing: 4) {
                caption("gehört", .secondary)
                if study { revealButton(row) }
            }
        case .later:
            EmptyView()
        }
    }

    private func secondsLeft(_ now: Date) -> Int? {
        if let debugRing { return max(1, Int((Double(flow.pause) * (1 - debugRing)).rounded(.up))) }
        guard let deadline = flow.deadline else { return nil }
        return max(1, Int(deadline.timeIntervalSince(now).rounded(.up)))
    }

    private func caption(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
    }

    /// Study mode: this row's word now, while the dictation goes on.
    private func revealButton(_ row: Int) -> some View {
        Button {
            flow.reveal(row: row)
            premark(row)
        } label: {
            Image(systemName: "eye")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Show word \(row + 1)")
    }

    @ViewBuilder
    private func endCell(_ row: Int) -> some View {
        if flow.revealedRows.contains(row) {
            HStack(spacing: 8) {
                markButton(row, right: true)
                markButton(row, right: false)
            }
        } else if row == flow.current && flow.next != nil {
            Button {
                perform(flow.goOn(slow: slow))
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(HoerenTile.tint)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(HoerenTile.tint.opacity(0.16)))
                    Text("weiter")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(HoerenTile.tint)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Next word now")
        } else {
            Color.clear
        }
    }

    private func markButton(_ row: Int, right: Bool) -> some View {
        let on = flow.marks[row] == right
        let color: Color = right ? .green : .red
        return Button {
            flow.mark(row, right: right)
        } label: {
            Image(systemName: right ? "checkmark" : "xmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(on ? Color.white : Color.secondary)
                .frame(width: 38, height: 38)
                .background(Circle().fill(on ? color : Color.clear))
                .overlay(Circle().strokeBorder(on ? Color.clear : Color.secondary.opacity(0.4), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(right ? "Right" : "Wrong")
        .accessibilityAddTraits(on ? .isSelected : .noTraits)
    }

    @ViewBuilder
    private func typedCell(_ row: Int) -> some View {
        let open = row < flow.played && !flow.isRevealed && !flow.revealedRows.contains(row)
        VStack(alignment: .leading, spacing: 2) {
            TextField(open ? "Write what you hear" : "", text: typedBinding(row))
                .font(.title2)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedRow, equals: row)
                .submitLabel(.next)
                .onSubmit { perform(flow.goOn(slow: slow)) }
                .disabled(!open)
            if flow.revealedRows.contains(row), let verdict = verdict(row) {
                Text(verdict.text)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(verdict.color)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func typedBinding(_ row: Int) -> Binding<String> {
        Binding(get: { typed.indices.contains(row) ? typed[row] : "" },
                set: { value in
                    guard typed.indices.contains(row), typed[row] != value else { return }
                    typed[row] = value
                    // Typing is writing: each key starts the wait over.
                    flow.penUp(now: Date())
                })
    }

    /// What the scorer saw in a typed row, beside the mark.
    private func verdict(_ row: Int) -> (text: String, color: Color)? {
        let text = typed[row].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return (String.bi("Nichts getippt · Nothing typed"), .secondary) }
        let result = DiktatTableRound.scored(sentences[row], typed: text, strictSpelling: strictSpelling)
        if result.count(.umlautEszett) > 0 { return ("Umlaut oder ß", .orange) }
        if !result.endingMisses.isEmpty { return (String.bi("Endung · Ending"), .orange) }
        if !result.wordMisses.isEmpty { return nil }
        if !result.typos.isEmpty { return (String.bi("Tippfehler · Typo, counted as heard"), DiktatDiffView.typoColor) }
        if result.count(.capital) > 0 { return (String.bi("Großbuchstabe · Capital, counted as heard"), .blue) }
        return nil
    }

    private var letterStrip: some View {
        HStack(spacing: 8) {
            ForEach(["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"], id: \.self) { letter in
                Button(letter) {
                    guard let row = focusedRow ?? flow.current, typed.indices.contains(row) else { return }
                    typedBinding(row).wrappedValue += letter
                }
                .font(.body.weight(.medium))
                .buttonStyle(.bordered)
            }
        }
        .tint(HoerenTile.tint)
    }

    // MARK: Bottom

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: 6) {
            if flow.isRevealed {
                HStack(spacing: 14) {
                    Button {
                        flow.markRestRight()
                    } label: {
                        Label(String.bi("Rest richtig · Mark the rest right"), decorativeSystemImage: "checkmark")
                            .font(.headline)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(HoerenTile.tint.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(HoerenTile.tint)
                    .disabled(flow.openCount == 0)
                    .opacity(flow.openCount == 0 ? 0.5 : 1)

                    Button {
                        finish()
                    } label: {
                        BiText("Fertig · Finish")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(HoerenTile.tint))
                    }
                    .buttonStyle(.plain)
                    .disabled(!flow.canFinish)
                    .opacity(flow.canFinish ? 1 : 0.45)
                }
                if flow.openCount > 0 {
                    Text(flow.openCount == 1 ? "1 row to mark." : "\(flow.openCount) rows to mark.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                let can = flow.canRevealAll(study: study)
                Button {
                    revealAll()
                } label: {
                    Label(String.bi("Alle aufdecken · Show all"), decorativeSystemImage: "eye")
                        .font(.headline)
                        .foregroundStyle(can ? Color.white : Color.secondary)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(can ? HoerenTile.tint : Color.secondary.opacity(0.15)))
                }
                .buttonStyle(.plain)
                .disabled(!can)
                Text(study ? "After the last word. In Study mode, any time." : "After the last word.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Pencil extras

    /// The pause, also under the dock's gear.
    private var pauseSettings: some View {
        VStack(alignment: .leading, spacing: 6) {
            BiText(both: "Pause vor dem nächsten Wort · Pause before the next word: \(DiktatTablePause.label(pauseSeconds))",
                   de: "Pause vor dem nächsten Wort: \(DiktatTablePause.label(pauseSeconds))",
                   en: "Pause before the next word: \(DiktatTablePause.label(pauseSeconds))")
                .font(.subheadline.weight(.medium))
            Slider(value: $pauseSeconds, in: DiktatTablePause.range, step: 0.1) {
                Text("Pause before the next word")
            } minimumValueLabel: {
                Text("0,8").font(.caption2)
            } maximumValueLabel: {
                Text("3 s").font(.caption2)
            }
            Text("Weiter von selbst plays the next word once the pen has rested this long.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: 8) {
            PencilTipRow(symbol: "speaker.wave.2", title: String.bi("Ein Wort pro Zeile · One word a row"),
                         detail: "Write each word in the row of its speaker. A stroke belongs to the row its middle is in.")
            PencilTipRow(symbol: "timer", title: String.bi("Weiter von selbst · Auto"),
                         detail: "The next word plays when the pen rests. The gold ring shows the wait; writing starts it over.")
            PencilTipRow(symbol: "applepencil.squeeze", title: String.bi("Drücken · Squeeze"),
                         detail: "On Apple Pencil Pro, set the squeeze to Weiter under the gear: it plays the next word at once.")
        }
    }

    // MARK: - Flow

    /// Plays what the flow asked for, in the row's voice.
    func perform(_ command: DiktatTableCommand) {
        guard case .play(let row) = command, sentences.indices.contains(row) else { return }
        player.voice = rowVoices.indices.contains(row) ? rowVoices[row] : nil
        player.music = DiktatDevice.musicAvailable ? (HoerenMusic(rawValue: musicRaw) ?? .duck) : nil
        player.play(sentences[row].text, slow: slow)
        if !ink, row == flow.current, !flow.isRevealed { focusedRow = row }
    }

    /// A voice per row (`DiktatVoicePlan`), for the rows not yet heard.
    func pickVoices() {
        var rng = SystemRandomNumberGenerator()
        var previous: String? = flow.current.flatMap { rowVoices.indices.contains($0) ? rowVoices[$0] : nil }
        let mode = DiktatVoiceMode(rawValue: voiceModeRaw) ?? .one
        let chosen = DiktatPrefs.voices(from: voicesRaw)
        let installed = voices.map(\.id)
        for row in flow.played..<sentences.count where rowVoices.indices.contains(row) {
            let voice = DiktatVoicePlan.voice(at: row, mode: mode, chosen: chosen, installed: installed,
                                              previous: previous, rng: &rng)
            rowVoices[row] = voice
            previous = voice
        }
    }

    /// Squeeze set to Weiter, and the dock's arrows: the rows as pages.
    private func offerPages() {
        guard ink else { return }
        board.offerPages(PencilBoard.Pages(current: flow.current.map { $0 + 1 }, count: sentences.count,
                                           canGoBack: false, canGoOn: flow.next != nil),
                         turn: { step in if step > 0 { perform(flow.goOn(slow: slow)) } })
    }

    /// Which rows have ink, from the canvas's strokes (after every change, undo and erasing too).
    private func readInk() {
        #if canImport(PencilKit) && os(iOS)
        guard let geometry, let drawing = board.currentDrawing else { return }
        inkRows = geometry.rowsWithInk(drawing.strokes.filter { $0.ink.inkType != .marker }.map {
            (minY: Double($0.renderBounds.minY), maxY: Double($0.renderBounds.maxY))
        })
        #endif
    }

    /// A row's mark before the learner looks: a typed row as the scorer sees it, a row left empty ✗.
    private func premark(_ row: Int) {
        guard flow.marks[row] == nil else { return }
        if ink {
            if !inkRows.contains(row) { flow.setMark(row, false) }
        } else {
            let text = typed[row].trimmingCharacters(in: .whitespacesAndNewlines)
            flow.setMark(row, text.isEmpty ? false
                         : DiktatTableRound.scored(sentences[row], typed: text, strictSpelling: strictSpelling).isPerfect)
        }
    }

    func revealAll() {
        guard flow.canRevealAll(study: study) else { return }
        player.stop()
        readInk()
        flow.revealAll()
        for row in flow.revealedRows { premark(row) }
        board.isLocked = true
        focusedRow = nil
        offerPages()
    }

    func finish() {
        guard flow.canFinish else { return }
        player.stop()
        results = DiktatTableRound.items(flow: flow, sentences: sentences,
                                         typed: ink ? sentences.map { _ in nil } : typed,
                                         voices: rowVoices, strictSpelling: strictSpelling)
        inkImages = cutInk()
        finishedSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        finished = true
        saveIfNeeded()
    }

    /// Another round: the deck's words again, or only the ones missed.
    func newRound(_ words: [DiktatSentence]) {
        saveIfNeeded()
        player.reset()
        sentences = words
        flow = DiktatTableFlow(count: words.count, mode: mode, pause: pauseSeconds)
        typed = Array(repeating: "", count: words.count)
        rowVoices = Array(repeating: nil, count: words.count)
        inkRows = []
        inkImages = [:]
        results = []
        saved = false
        savedWords = []
        finished = false
        finishedSeconds = 0
        startedAt = Date()
        board = PencilBoard()
        roundID = UUID()
        rowHeight = tableHeight > 0 ? CGFloat(DiktatTableGeometry.rowHeight(fitting: words.count, in: Double(tableHeight))) : nil
        pickVoices()
        offerPages()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { perform(flow.start(slow: slow)) }
    }

    private func saveIfNeeded() {
        guard !saved else { return }
        // Leaving early keeps what was answered: typed rows, and ink rows the learner marked.
        let items = finished ? results : DiktatTableRound.items(flow: flow, sentences: sentences,
                                                                typed: ink ? sentences.map { _ in nil } : typed,
                                                                voices: rowVoices, strictSpelling: strictSpelling)
            .filter { item in ink ? flow.marks[item.id] != nil : !item.typed.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !items.isEmpty else { return }
        saved = true
        let round = HoerenRound(kind: .diktat)
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = config.sourceRaw
        round.askedCount = items.count
        round.correctCount = items.filter(\.correct).count
        round.firstPassCount = items.filter(\.firstPass).count
        round.replayCount = items.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.items = items
        HoerenScoringService.save(round, in: modelContext)
    }

    // MARK: - The finish's practice card

    private var misses: [HoerenItem] { results.filter { !$0.correct } }

    private var practiceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(DiktatTableRound.summary(results))
                .font(.headline)
            if misses.isEmpty {
                Label(String.bi("Alles richtig · All right"), decorativeSystemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                BiText(both: "ZUM ÜBEN · TO PRACTISE (\(misses.count))", de: "ZUM ÜBEN (\(misses.count))", en: "TO PRACTISE (\(misses.count))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(misses) { item in
                    missRow(item)
                }
                Button {
                    let rows = Set(misses.map(\.id))
                    newRound(sentences.enumerated().filter { rows.contains($0.offset) }.map(\.element))
                } label: {
                    Label(misses.count == 1 ? String.bi("Nur dieses nochmal · Just this one again")
                                            : BilingualLabel.choose(both: "Nur diese \(misses.count) nochmal · Just these again",
                                                                     de: "Nur diese \(misses.count) nochmal", en: "Just these \(misses.count) again"),
                          decorativeSystemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(HoerenTile.tint)
            }
            Text("Diktat never moves a card's schedule. Misses go to Coach's Notes, and to the Hören deck if you add them.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private func missRow(_ item: HoerenItem) -> some View {
        let sentence = sentences.indices.contains(item.id) ? sentences[item.id] : nil
        let done = savedWords.contains(item.expected)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.expected).font(.title3.weight(.semibold))
                if let english = sentence?.english ?? item.headwordEnglish, !english.isEmpty {
                    Text(english).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let image = inkImages[item.id] {
                Text("You wrote").font(.caption2).foregroundStyle(.secondary)
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 220, maxHeight: 46)
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.white))
                    .accessibilityLabel("Your writing")
            } else if !item.typed.isEmpty {
                Text("You wrote").font(.caption2).foregroundStyle(.secondary)
                Text(item.typed).font(.title3)
            }
            Spacer(minLength: 8)
            Button {
                _ = HoerenDeckStore.save(german: item.expected, english: sentence?.english ?? item.headwordEnglish ?? "",
                                         sentence: item.expected, context: modelContext)
                savedWords.insert(item.expected)
            } label: {
                Label(done ? "Im Hören-Deck" : "Hören-Deck", decorativeSystemImage: done ? "checkmark" : "plus")
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(HoerenTile.tint)
            .disabled(done)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.1)))
    }

    /// Each row's ink as a picture, by the strokes' middles, for the finish screen.
    private func cutInk() -> [Int: Image] {
        #if canImport(PencilKit) && os(iOS)
        guard ink, let geometry, let drawing = board.currentDrawing else { return [:] }
        var out: [Int: Image] = [:]
        for row in 0..<flow.played {
            let strokes = drawing.strokes.filter {
                $0.ink.inkType != .marker
                    && geometry.row(forStrokeFrom: Double($0.renderBounds.minY), to: Double($0.renderBounds.maxY)) == row
            }
            guard !strokes.isEmpty else { continue }
            let piece = PKDrawing(strokes: strokes)
            var image: UIImage?
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                image = piece.image(from: piece.bounds.insetBy(dx: -4, dy: -4), scale: 2)
            }
            if let image { out[row] = Image(uiImage: image) }
        }
        return out
        #else
        return [:]
        #endif
    }

    // MARK: - Debug

    /// The learner's writing for the screenshots: the mockup's words, two of them wrong.
    static let debugWritten = ["der Bahnhof", "die Strasse", "die Fahrkarte", "umsteigen", "die Haltestelle",
                               "pünktlich", "die Verspatung", "abfahren", "der Ausgang", "das Gleis"]

    private func debugRows() -> Int {
        switch debugStage {
        case "auto": min(4, sentences.count)
        case "revealed", "finish": sentences.count
        default: 0
        }
    }

    #if canImport(PencilKit) && os(iOS)
    private func debugInk(_ h: CGFloat) -> PKDrawing? {
        #if DEBUG
        let rows = debugRows()
        guard rows > 0 else { return nil }
        var strokes: [PKStroke] = []
        for row in 0..<rows {
            let text = Self.debugWritten.indices.contains(row) ? Self.debugWritten[row] : sentences[row].text
            strokes += InkProbeDebugInk.drawing(text, size: h * 0.4,
                                                origin: CGPoint(x: 22, y: CGFloat(row) * h + h * 0.74)).strokes
        }
        return PKDrawing(strokes: strokes)
        #else
        return nil
        #endif
    }
    #endif

    private func runDebug(_ stage: String) {
        let rows = debugRows()
        guard rows > 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { perform(flow.start(slow: slow)) }
            return
        }
        saved = true   // a debug round is never stored
        flow.setMode(.tap, now: Date())
        for row in 0..<rows {
            _ = flow.tapSpeaker(row)
            if row % 3 == 1 { _ = flow.tapSpeaker(row) }   // a replay here and there
            typed[row] = Self.debugWritten.indices.contains(row) ? Self.debugWritten[row] : sentences[row].text
        }
        flow.speechEnded(now: Date())
        inkRows = Set(0..<rows)
        if stage == "auto" {
            flow.setMode(.auto, now: Date())
            flow.penUp(now: Date())
            debugRing = 0.62
            return
        }
        flow.revealAll()
        for row in flow.revealedRows { premark(row) }
        board.isLocked = true
        if ink {
            for row in 0..<min(7, rows) { flow.mark(row, right: row != 1 && row != 6) }
        }
        if stage == "finish" {
            flow.markRestRight()
            // The canvas needs a moment to take the ink before it can be cut.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { finish() }
        }
    }
}

#if canImport(PencilKit) && os(iOS)

// MARK: - The canvas

/// One Pencil canvas over the whole writing column, on paper with two pale rules per row. The
/// surface is the shared one (`PencilSurface`: the dock's board, the wrist guard, undo); it never
/// scrolls or zooms here (the table scrolls itself), and a watcher reports the pen going down and
/// up for Auto's wait.
struct DiktatTableCanvas: UIViewRepresentable {
    let size: CGSize
    let rowHeight: CGFloat
    let rows: Int
    let style: PencilPaperStyle
    let board: PencilBoard
    /// Ink to start with (simulator screenshots only).
    let ink: PKDrawing?
    let onPenDown: () -> Void
    let onPenUp: () -> Void

    final class Coordinator {
        var surface: PencilSurface?
        var key = ""
        let watcher = DiktatPenWatcher()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    private var key: String { "\(Int(size.width))x\(Int(size.height))-\(rowHeight)-\(style.rawValue)" }

    func makeUIView(context: Context) -> PencilSurface.Container {
        let surface = PencilSurface(paper: DiktatTablePaper(size: size, rowHeight: rowHeight, rows: rows, style: style),
                                    ink: ink, fit: .width, onSave: { _ in })
        surface.attach(board)
        surface.canvas.isScrollEnabled = false
        surface.canvas.showsVerticalScrollIndicator = false
        surface.canvas.showsHorizontalScrollIndicator = false
        let watcher = context.coordinator.watcher
        update(watcher)
        surface.canvas.addGestureRecognizer(watcher)
        context.coordinator.surface = surface
        context.coordinator.key = key
        DispatchQueue.main.async { surface.canvas.pinchGestureRecognizer?.isEnabled = false }
        return surface.container
    }

    func updateUIView(_ view: PencilSurface.Container, context: Context) {
        update(context.coordinator.watcher)
        guard let surface = context.coordinator.surface else { return }
        if context.coordinator.key != key {
            context.coordinator.key = key
            surface.replace(with: DiktatTablePaper(size: size, rowHeight: rowHeight, rows: rows, style: style))
            surface.canvas.isScrollEnabled = false
            DispatchQueue.main.async { surface.canvas.pinchGestureRecognizer?.isEnabled = false }
        }
    }

    private func update(_ watcher: DiktatPenWatcher) {
        watcher.onDown = onPenDown
        watcher.onUp = onPenUp
        let board = board
        watcher.counts = { [weak board] touch in
            touch.type == .pencil || !(board?.wristGuard ?? true)
        }
    }

    static func dismantleUIView(_ view: PencilSurface.Container, coordinator: Coordinator) {
        coordinator.surface?.detach()
        coordinator.surface?.flush()
    }
}

/// The table's paper: see-through (the rows' colours are drawn under it in SwiftUI), with two pale
/// rules per row, as in an exercise book.
final class DiktatTablePaper: PencilPaper {
    let size: CGSize
    let rowHeight: CGFloat
    let rows: Int
    let style: PencilPaperStyle

    init(size: CGSize, rowHeight: CGFloat, rows: Int, style: PencilPaperStyle) {
        self.size = size
        self.rowHeight = rowHeight
        self.rows = rows
        self.style = style
    }

    var sheetSize: CGSize { size }
    var appearance: UIUserInterfaceStyle { style.isDark ? .dark : .light }
    var gutterColor: UIColor { .clear }

    func makeLayers() -> [PencilPaperLayer] {
        [PencilPaperLayer(view: DiktatTableRulingView(size: size, rowHeight: rowHeight, rows: rows,
                                                      line: style.palette.notebookLine))]
    }
}

final class DiktatTableRulingView: PencilTiledPaperView {
    let rowHeight: CGFloat
    let rows: Int
    let line: CGColor

    init(size: CGSize, rowHeight: CGFloat, rows: Int, line: CGColor) {
        self.rowHeight = max(1, rowHeight)
        self.rows = rows
        self.line = line
        super.init(size: size, opaque: false)
    }

    nonisolated override func drawPaper(_ rect: CGRect, in ctx: CGContext) {
        ctx.setStrokeColor(line)
        ctx.setLineWidth(0.7)
        ctx.beginPath()
        for row in 0..<rows {
            let top = CGFloat(row) * rowHeight
            for fraction in [0.42, 0.76] as [CGFloat] {
                let y = top + rowHeight * fraction
                guard y >= rect.minY, y <= rect.maxY else { continue }
                ctx.move(to: CGPoint(x: rect.minX, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
        }
        ctx.strokePath()
    }
}

/// Hears the pen go down and come up on the canvas without taking part: Auto's wait holds while
/// the pen is on the glass and starts over when it lifts. A finger counts only when it writes (the
/// wrist guard off).
final class DiktatPenWatcher: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?
    var counts: ((UITouch) -> Bool)?
    private var down = false

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    convenience init() { self.init(target: nil, action: nil) }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard !down, touches.contains(where: { counts?($0) ?? false }) else { return }
        down = true
        onDown?()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        lift()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        lift()
    }

    private func lift() {
        if down {
            down = false
            onUp?()
        }
        state = .failed
    }
}
#endif
