import Foundation
@testable import DieKarteiCore
import GermanVoice
import Observation
import SwiftUI

/// Settings ▸ About ▸ Background check (linked in debug builds only; the type itself sits
/// outside `#if DEBUG`, since a view inside one rendered blank under Skip): does `BackgroundWork` keep the app's
/// network and CPU going with the screen locked? It asks a small Hugging Face URL every 5 seconds
/// for 3 minutes while Android holds the chosen kind of work, and counts the answers. Run it once
/// with "Nothing" (the screen lock should cut it off) and once with a hold.
@MainActor
@Observable
final class BackgroundCheck {
    static let shared = BackgroundCheck()

    enum Hold: String, CaseIterable {
        case nothing = "Nothing"
        case transfer = "Transfer"
        case service = "Transfer, pre-14 service"
        case tutor = "Tutor service"
    }

    static let rounds = 36
    static let id = "background-check"

    var running = false
    var round = 0
    var ok = 0
    var failed = 0
    var held = ""
    var log: [String] = []
    private var task: Task<Void, Never>?

    func start(_ hold: Hold) async {
        guard !running else { return }
        if hold != .nothing, let permission = BackgroundWork.shared.notificationPermission {
            #if os(Android)
            _ = await UIApplication.shared.requestPermission(permission)
            #endif
        }
        round = 0
        ok = 0
        failed = 0
        log = []
        let work = BackgroundWork.shared
        work.forceServiceFallback = hold == .service
        switch hold {
        case .nothing: held = "nothing held"
        case .transfer, .service:
            let took = work.beginTransfer(Self.id, title: "Background check", bytes: Int64(Self.rounds))
            held = took ? (work.usesTransferJobs ? "user-initiated job" : "dataSync service") : "refused"
        case .tutor:
            held = work.beginTutorWork(Self.id, title: "Background check") ? "specialUse service" : "refused"
        }
        running = true
        task = Task { await self.run(hold) }
    }

    func stop() {
        task?.cancel()
    }

    private func run(_ hold: Hold) async {
        let url = URL(string: "https://huggingface.co/api/models/kessenma/gemma4-e2b-german-tutor-gguf")!
        let clock = DateFormatter()
        clock.dateFormat = "HH:mm:ss"
        for n in 1...Self.rounds {
            if Task.isCancelled { break }
            round = n
            var request = URLRequest(url: url)
            request.timeoutInterval = 8
            let line: String
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                ok += 1
                line = "\(clock.string(from: Date())) ok \((response as? HTTPURLResponse)?.statusCode ?? 0)"
            } catch {
                failed += 1
                line = "\(clock.string(from: Date())) failed: \(error.localizedDescription)"
            }
            log.insert(line, at: 0)
            switch hold {
            case .nothing: break
            case .transfer, .service:
                BackgroundWork.shared.updateTransfer(Self.id, done: Int64(n), total: Int64(Self.rounds))
            case .tutor:
                BackgroundWork.shared.updateTutorWork(Self.id, text: "Round \(n) of \(Self.rounds)")
            }
            try? await Task.sleep(nanoseconds: 5_000_000_000)
        }
        BackgroundWork.shared.endTransfer(Self.id)
        BackgroundWork.shared.endTutorWork(Self.id)
        BackgroundWork.shared.forceServiceFallback = false
        running = false
    }
}

struct BackgroundCheckView: View {
    @State var check = BackgroundCheck.shared
    /// A String tag, as the other pickers use (a custom enum tag rendered a blank screen).
    @State var holdRaw = BackgroundCheck.Hold.transfer.rawValue
    @State var reminderNote = ""
    /// The phone size the tutor advice pretends (debug builds), as a String tag.
    @State var pretendRAM = DeviceCapability.debugRAMGB.map { "\($0) GB" } ?? "Real"

    var body: some View {
        List {
            Section {
                Picker("Hold", selection: $holdRaw) {
                    ForEach(BackgroundCheck.Hold.allCases.map(\.rawValue), id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                if check.running {
                    Button("Stop") { check.stop() }
                } else {
                    Button("Start (3 min)") { Task { await check.start(BackgroundCheck.Hold(rawValue: holdRaw) ?? .transfer) } }
                }
            } footer: {
                Text("Start, then lock the screen. Every 5 s the app asks Hugging Face for a small file; the counts show what got through.")
            }
            Section("Result") {
                Text("Held: \(check.held.isEmpty ? "–" : check.held)")
                Text("Round \(check.round) of \(BackgroundCheck.rounds) · ok \(check.ok) · failed \(check.failed)")
                ForEach(check.log, id: \.self) { line in
                    Text(line).font(.caption)
                }
            }
            Section {
                Button("Practice reminder in a minute") {
                    // As if the last practice was a day ago less a minute: the 1-day checkpoint
                    // comes due in a minute (Android may run it a little later).
                    let planned = PracticeReminders.refresh(lastActivity: Date().addingTimeInterval(60 - ReminderCheckpoint.day.interval))
                    reminderNote = planned.isEmpty
                        ? "Nothing planned: turn on Settings ▸ Reminders with 1 day."
                        : planned.map { "\($0.checkpoint.title): \($0.fireDate.formatted(date: .omitted, time: .shortened))" }.joined(separator: ", ")
                }
                if !reminderNote.isEmpty {
                    Text(reminderNote).font(.caption)
                }
            } header: {
                Text("Reminders")
            } footer: {
                Text("Needs Settings ▸ Reminders on with „1 day“. Leaving and opening the app plans from the real last practice again.")
            }
            Section {
                Picker("Pretend this phone has", selection: $pretendRAM) {
                    ForEach(["Real", "4 GB", "6 GB", "8 GB", "12 GB"], id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .onChange(of: pretendRAM) { _, name in
                    UserDefaults.standard.set(Int(name.prefix { $0.isNumber }) ?? 0, forKey: DeviceCapability.debugRAMKey)
                }
            } header: {
                Text("Memory")
            } footer: {
                Text("For the tutor advice in Model & Downloads and onboarding: a smaller phone shows the \u{201C}May struggle\u{201D} tags and the memory check. Real: \(TutorAdvice.marketedGB(physicalBytes: UInt64(max(0, DeviceFacts.shared.totalMemoryBytes)))) GB.")
            }
        }
        .navigationTitle("Background check")
    }
}
