//
//  ReadAloudProbeView.swift
//  german-ai-flashcards
//
//  Settings ▸ Developer ▸ Vorlese-Probe: the measurement behind Verstanden? (`ReadAloudProbe`,
//  docs/ON_DEVICE_AI.md ▸ 3). 40 sentences, one at a time: 30 Diktat bank sentences read as
//  written and 10 with a planted slip (a wrong ending, article or verb form, marked in orange; read
//  it exactly as shown). The system speech recognizer writes down each reading (de-DE, on the
//  device where supported, never told the sentence), and the results say how often a correctly
//  read word is missed and how often a slip is repaired into the right form.
//
//  The current run is kept (`readAloudProbe.run`), so it can be put down and picked up; „Von vorn“
//  files it under earlier runs. Copy and Share sit in a bar at the bottom (plain text plus a .txt
//  file, anchored to the button). Grades nothing; DEBUG and TestFlight only.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct ReadAloudProbeView: View {
    /// `-hoeren.debugOpen readAloudProbeResults`: a canned run, for a screenshot without a microphone.
    var cannedResults: [ReadAloudProbeResult]? = nil

    static let runKey = "readAloudProbe.run"
    static let earlierRunsKey = "readAloudProbe.earlierRuns"

    @State private var recognizer = SpeechRecognitionService()
    @State private var run = ReadAloudProbeRun(started: Date())
    @State private var earlier: [ReadAloudProbeRun] = []
    /// The reading of the current sentence, before it's saved.
    @State private var heard: String?
    @State private var startedAt: Date?
    @State private var seconds: Double = 0
    @State private var problem: String?
    @State private var showingResults = false
    @State private var confirmReset = false
    @State private var copied: UUID?
    #if canImport(UIKit)
    @State private var shareAnchor = InkProbeShareAnchor()
    #endif

    private var items: [ReadAloudProbeItem] { ReadAloudProbe.items }
    private var index: Int { run.results.count }
    private var done: Bool { index >= items.count }
    private var showsResults: Bool { (showingResults || done) && !run.results.isEmpty }

    var body: some View {
        List {
            if showsResults {
                summarySection
                environmentSection
                tableSection
            } else if !done {
                Section {
                    Text("Read each sentence aloud as written, then tap Stopp. 30 are ordinary; 10 have one mistake planted in orange: read it exactly like that, mistake included. The speech recognizer is never told the sentence. Nothing here grades you; it measures the recognizer.")
                        .font(.callout)
                    Text("Recognizer: \(recognizer.localeIdentifier) · \(recognizer.recognizesOnDevice ? "on this device" : "needs a connection (not on device)")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Vorlese-Probe · Read-aloud probe").themedSectionHeader()
                }
                .themedListRow()

                currentSection
            }
            if !earlier.isEmpty {
                earlierSection
            }
        }
        .themedListScreen()
        .navigationTitle("Vorlese-Probe")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .safeAreaInset(edge: .bottom) {
            if showsResults { actionBar }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(showingResults ? "Weiter lesen · Keep reading" : "Ergebnisse · Results") {
                        showingResults.toggle()
                    }
                    .disabled(run.results.isEmpty || done)
                    Button("Von vorn · Start over", role: .destructive) { confirmReset = true }
                        .disabled(run.results.isEmpty)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Probe options")
            }
        }
        .confirmationDialog("Start a new run?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Neuer Durchgang · New run", role: .destructive) { startOver() }
        } message: {
            Text("This run is kept under Earlier runs.")
        }
        .task(id: startedAt) {
            guard startedAt != nil else { return }
            try? await Task.sleep(for: .seconds(ReadAloudStepView.maxSeconds))
            if recognizer.isRecording { recognizer.stop(waitForFinal: 1.2) }
        }
        .onAppear(perform: load)
        .onDisappear { recognizer.cancel() }
    }

    // MARK: - Reading

    private var currentSection: some View {
        let item = items[index]
        return Section {
            VStack(alignment: .leading, spacing: 12) {
                Text(sentenceText(item))
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                if let slip = item.slip {
                    Label("Read it exactly like this, mistake included: \(slip.kind.label) („\(slip.read)“ for „\(slip.correct)“).",
                          decorativeSystemImage: "exclamationmark.bubble")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                HStack(spacing: 14) {
                    Button {
                        toggle()
                    } label: {
                        Text(recognizer.isRecording ? "Stopp · Stop" : (heard == nil ? "Aufnehmen · Record" : "Nochmal · Again"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(recognizer.isRecording ? .red : HoerenTile.tint)
                    .disabled(recognizer.finishing)

                    if heard != nil && !recognizer.isRecording {
                        Button {
                            saveAndNext()
                        } label: {
                            Text(index + 1 < items.count ? "Weiter · Next" : "Fertig · Finish")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(HoerenTile.tint)
                    }
                }
                .controlSize(.large)

                if recognizer.isRecording {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let s = Int(context.date.timeIntervalSince(startedAt ?? context.date))
                        Text("Recording · \(s) s").font(.caption.monospacedDigit()).foregroundStyle(.red)
                    }
                } else if recognizer.finishing {
                    HStack { ProgressView(); Text("Reading what it heard…").font(.caption).foregroundStyle(.secondary) }
                } else if let heard {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Gehört · Heard").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text(heard.isEmpty ? "(nothing)" : heard).font(.callout)
                    }
                }
                if let problem {
                    Text(problem).font(.caption).foregroundStyle(.orange)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Satz \(index + 1) von \(items.count)").themedSectionHeader()
        }
        .themedListRow()
    }

    /// The sentence to read, the planted slip in orange and underlined.
    private func sentenceText(_ item: ReadAloudProbeItem) -> AttributedString {
        guard let slip = item.slip else { return AttributedString(item.toRead) }
        var out = AttributedString()
        for (k, word) in item.toRead.split(separator: " ").enumerated() {
            if k > 0 { out += AttributedString(" ") }
            var piece = AttributedString(String(word))
            if k == slip.wordIndex {
                piece.foregroundColor = .orange
                piece.underlineStyle = .single
                piece.inlinePresentationIntent = .stronglyEmphasized
            }
            out += piece
        }
        return out
    }

    private func toggle() {
        if recognizer.isRecording {
            recognizer.stop(waitForFinal: 1.2)
            return
        }
        Task {
            if !recognizer.isAvailable {
                guard await recognizer.requestAuthorization() else {
                    problem = recognizer.unavailableMessage ?? "Microphone and speech recognition access are needed."
                    return
                }
            }
            problem = nil
            heard = nil
            let started = Date()
            startedAt = started
            recognizer.start { text in
                heard = text
                seconds = Date().timeIntervalSince(started)
                startedAt = nil
            }
            if !recognizer.isRecording {
                problem = recognizer.unavailableMessage ?? "Recording couldn't start."
                startedAt = nil
            }
        }
    }

    private func saveAndNext() {
        guard let heard, !done else { return }
        run.results.append(ReadAloudProbeResult(id: index, heard: heard, seconds: (seconds * 10).rounded() / 10))
        run.environment = environment()
        self.heard = nil
        save()
        if done { showingResults = true }
    }

    // MARK: - Results

    private var environmentSection: some View {
        Section {
            ForEach(run.environment, id: \.self) { line in
                Text(line).font(.caption.monospaced())
            }
        } header: {
            Text("Gerät · Device").themedSectionHeader()
        }
        .themedListRow()
    }

    private var summarySection: some View {
        let s = ReadAloudProbe.summary(run.results)
        return Section {
            numberRow("Correctly read words missed", "\(s.normalMissed) of \(s.normalWords)", ReadAloudProbe.percent(s.missRate),
                      "in \(s.normalSentences) ordinary sentences")
            numberRow("Planted slips repaired", "\(s.repaired) of \(s.slips)", ReadAloudProbe.percent(s.repairRate),
                      "heard as the correct form, so the slip wouldn't show")
            numberRow("Planted slips caught", "\(s.caught) of \(s.slips)", nil, "heard as read; other: \(s.other)")
            ForEach(ReadAloudSlipKind.allCases, id: \.self) { kind in
                if let line = s.repairedByKind[kind] {
                    HStack {
                        Text(kind.label).font(.caption)
                        Spacer()
                        Text("repaired \(line.repaired) of \(line.read)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Ergebnis · Result").themedSectionHeader()
        } footer: {
            Text("\(run.results.count) of \(items.count) sentences read.")
        }
        .themedListRow()
    }

    private func numberRow(_ title: String, _ count: String, _ rate: String?, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let rate { Text(rate).font(.title2.weight(.bold).monospacedDigit()) }
                Text(count).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var tableSection: some View {
        Section {
            ForEach(run.results.sorted { $0.id < $1.id }) { result in
                if items.indices.contains(result.id) {
                    resultRow(items[result.id], result)
                }
            }
        } header: {
            Text("Satz für Satz · Sentence by sentence").themedSectionHeader()
        }
        .themedListRow()
    }

    private func resultRow(_ item: ReadAloudProbeItem, _ result: ReadAloudProbeResult) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(item.id + 1).").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Text(sentenceText(item)).font(.callout)
            }
            Text("Gehört: " + (result.heard.isEmpty ? "(nothing)" : result.heard))
                .font(.caption)
                .foregroundStyle(.secondary)
            if item.slip != nil, let outcome = ReadAloudProbe.outcome(item, heard: result.heard) {
                Text(outcomeLabel(outcome))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(outcome == .repaired ? Color.orange : (outcome == .caught ? Color.green : Color.secondary))
            } else {
                let check = ReadAloudCheck.compare(reference: item.sentence, heard: result.heard)
                let missed = check.words.filter { !$0.understood }
                Text(missed.isEmpty ? "All \(check.total) words understood"
                                    : "Missed: " + missed.map { $0.text + ($0.heardAs.map { " (\($0))" } ?? "") }.joined(separator: ", "))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(missed.isEmpty ? Color.green : Color.red)
            }
        }
        .padding(.vertical, 2)
    }

    private func outcomeLabel(_ outcome: ReadAloudSlipOutcome) -> String {
        switch outcome {
        case .caught: "Slip caught (heard as read)"
        case .repaired: "Slip repaired (heard as the correct form)"
        case .other: "Slip heard as something else"
        }
    }

    private var earlierSection: some View {
        Section {
            ForEach(earlier) { old in
                Button {
                    copy(old)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(old.started.formatted(date: .abbreviated, time: .shortened)) · \(old.results.count) sentences")
                                .foregroundStyle(Color.primary)
                            let s = ReadAloudProbe.summary(old.results)
                            Text("missed \(ReadAloudProbe.percent(s.missRate)) · repaired \(ReadAloudProbe.percent(s.repairRate))")
                                .font(.caption).foregroundStyle(Color.secondary)
                        }
                        Spacer()
                        Image(systemName: copied == old.id ? "checkmark" : "doc.on.doc")
                    }
                }
            }
        } header: {
            Text("Frühere Durchgänge · Earlier runs").themedSectionHeader()
        } footer: {
            Text("Tap a run to copy its report.")
        }
        .themedListRow()
    }

    /// Copy and Share, pinned under the list so they are always in reach.
    private var actionBar: some View {
        HStack(spacing: 12) {
            Button {
                copy(run)
            } label: {
                Label(copied == run.id ? "Kopiert · Copied" : "Kopieren · Copy",
                      systemImage: copied == run.id ? "checkmark" : "doc.on.doc")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            #if canImport(UIKit)
            Button {
                share()
            } label: {
                Label("Teilen · Share", systemImage: "square.and.arrow.up")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .background(InkProbeShareAnchorView(anchor: shareAnchor))
            #else
            ShareLink(item: ReadAloudProbe.report(run), subject: Text("Die Kartei read-aloud probe")) {
                Label("Teilen · Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            #endif
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: - Store

    private func environment() -> [String] {
        #if canImport(UIKit)
        var model = DeviceInfo.deviceModel
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            model = "\(simulated) (simulator)"
        }
        let device = "\(UIDevice.current.model) \(model)"
        let os = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        let device = "Mac \(DeviceInfo.deviceModel)"
        let os = "macOS \(DeviceInfo.osVersionNumber)"
        #endif
        return ["App: \(DeviceInfo.appVersion)", "Device: \(device)", "OS: \(os)",
                "Recognizer: \(recognizer.localeIdentifier), on device: \(recognizer.recognizesOnDevice ? "yes" : "no"), no hints given",
                "Languages: \(Locale.preferredLanguages.prefix(3).joined(separator: ", "))"]
    }

    private func copy(_ which: ReadAloudProbeRun) {
        #if canImport(UIKit)
        UIPasteboard.general.string = ReadAloudProbe.report(which)
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ReadAloudProbe.report(which), forType: .string)
        #endif
        copied = which.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if copied == which.id { copied = nil }
        }
    }

    #if canImport(UIKit)
    private func share() {
        let day = ISO8601DateFormatter.string(from: run.started, timeZone: .current, formatOptions: [.withFullDate])
        shareAnchor.present(text: ReadAloudProbe.report(run), fileName: "Die Kartei read-aloud probe \(day).txt")
    }
    #endif

    private func startOver() {
        recognizer.cancel()
        if !run.results.isEmpty {
            earlier.insert(run, at: 0)
            earlier = Array(earlier.prefix(10))
        }
        run = ReadAloudProbeRun(started: Date())
        heard = nil
        showingResults = false
        save()
    }

    private func load() {
        if let cannedResults {
            run = ReadAloudProbeRun(started: Date(), environment: environment(), results: cannedResults)
            showingResults = true
            return
        }
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.earlierRunsKey),
           let stored = try? JSONDecoder().decode([ReadAloudProbeRun].self, from: data) {
            earlier = stored
        }
        if let data = defaults.data(forKey: Self.runKey),
           let stored = try? JSONDecoder().decode(ReadAloudProbeRun.self, from: data) {
            run = stored
            run.results = Array(stored.results.prefix(items.count))
        }
    }

    private func save() {
        guard cannedResults == nil else { return }
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode(run), forKey: Self.runKey)
        defaults.set(try? JSONEncoder().encode(earlier), forKey: Self.earlierRunsKey)
    }
}

#if DEBUG
extension ReadAloudProbeView {
    /// A made-up run for the screenshot: a few words missed, most slips repaired, two caught.
    static var cannedResults: [ReadAloudProbeResult] {
        let misheard: [String: String] = [
            "Das Auto steht vor der Tür.": "Das Auto steht vor der Tour",
            "Ich mache nächste Woche eine Geschäftsreise.": "Ich mache nächste Woche eine Geschäfts Reise",
            "In meiner Freizeit spiele ich oft Fußball.": "In meiner Freizeit spiele ich oft Fussball",
            "Zu dieser Hochzeit kommen mehr als fünfzig Gäste.": "Zu dieser Hochzeit kommen mehr als 50 Gäste",
            "Nächsten Monat ziehen wir um.": "Nächsten Monat ziehen wir",
            "Darf ich Sie kurz stören?": "Darf ich sie kurz Störer",
        ]
        return ReadAloudProbe.items.map { item in
            var heard = misheard[item.sentence] ?? item.sentence
            if item.slip != nil, item.id == 7 || item.id == 23 { heard = item.toRead }
            return ReadAloudProbeResult(id: item.id, heard: heard, seconds: 3.4)
        }
    }
}
#endif
