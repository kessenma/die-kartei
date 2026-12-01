import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
import GermanVoice
import SwiftUI

// The story parts iOS runs outside the reader: the „story ready“ notice, the batch queue (stories
// only here) and the Reading progress screen.

/// iOS's `StoryNotificationService` / `BatchNotificationService`: the same words
/// (`GenerationNoticeText`, core), posted through `BackgroundWork`.
enum GenerationNotices {
    static func post(_ notice: GenerationNoticeText) {
        let slot: Int
        switch notice.id {
        case "story-ready": slot = 1
        case "story-failed": slot = 2
        default: slot = 3
        }
        BackgroundWork.shared.postNotice(slot, title: notice.title, body: notice.body)
    }
}

// MARK: - Queue

/// One story waiting in the batch queue (iOS's `BatchJob` of kind `.story`). Local to this phone,
/// as iOS keeps its queue off sync.
struct StoryQueueJob: Codable, Identifiable, Equatable {
    enum Status: String, Codable { case queued, running, done, failed }

    var id = UUID()
    var createdAt = Date()
    var topic: String
    var levelRaw: String
    var genreRaw: String
    var questionCount: Int
    var questionKindsRaw: [String]
    var status: Status = .queued
    var errorMessage: String?
    var completedAt: Date?
    var resultStoryID: UUID?

    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }
    var genre: StoryGenre { StoryGenre(rawValue: genreRaw) ?? .alltag }
    var questionKinds: [StoryQuestion.Kind] {
        let kinds = questionKindsRaw.compactMap { StoryQuestion.Kind(rawValue: $0) }
        return kinds.isEmpty ? [.multipleChoice] : kinds
    }

    /// „A2 · Alltag · 5 questions“.
    var detail: String {
        "\(level.rawValue) · \(genre.rawValue) · \(questionCount) question\(questionCount == 1 ? "" : "s")"
    }
}

/// The batch queue, as iOS's `BatchQueueService` runs its story jobs: queued stories are written
/// one after another by the phone's tutor (`StoryWriter`, as New Story), top to bottom. Pause
/// finishes the current story and holds the rest; Stop drops the half-written story and keeps its
/// job queued. One notice at the end of a run (iOS's „Your batch queue is finished“). The run holds
/// the tutor's foreground service, so it goes on with the screen off.
@MainActor
@Observable
final class StoryQueue {
    static let shared = StoryQueue()
    static let workID = "story-queue"

    enum RunState { case idle, running, pausing, stopping }

    private(set) var jobs: [StoryQueueJob] = []
    private(set) var runState: RunState = .idle
    private(set) var writer: StoryWriter?
    private(set) var finishedThisRun = 0
    private(set) var totalThisRun = 0

    init() {
        load()
        // A run the app was closed during: its job goes back to the queue.
        if jobs.contains(where: { $0.status == .running }) {
            for index in jobs.indices where jobs[index].status == .running {
                jobs[index].status = .queued
            }
            persist()
        }
    }

    var queued: [StoryQueueJob] { jobs.filter { $0.status == .queued } }
    var running: StoryQueueJob? { jobs.first { $0.status == .running } }
    var finished: [StoryQueueJob] {
        jobs.filter { $0.status == .done || $0.status == .failed }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
    var isRunning: Bool { runState != .idle }

    // MARK: Editing

    func add(topic: String, level: CEFRLevel, genre: StoryGenre, questionCount: Int,
             kinds: [StoryQuestion.Kind]) {
        jobs.append(StoryQueueJob(topic: topic, levelRaw: level.rawValue, genreRaw: genre.rawValue,
                                  questionCount: questionCount, questionKindsRaw: kinds.map(\.rawValue)))
        persist()
    }

    func remove(_ id: UUID) {
        jobs.removeAll { $0.id == id && $0.status != .running }
        persist()
    }

    func clearFinished() {
        jobs.removeAll { $0.status == .done || $0.status == .failed }
        persist()
    }

    // MARK: Running

    func start() {
        guard runState == .idle, !queued.isEmpty, let model = TutorStore.shared.available else { return }
        runState = .running
        finishedThisRun = 0
        totalThisRun = queued.count
        let work = BackgroundWork.shared
        _ = work.beginTutorWork(Self.workID, title: "Running your batch queue")
        Task {
            await TutorStore.shared.askForNotificationsOnce()
            let pump = Task {
                while !Task.isCancelled {
                    work.updateTutorWork(Self.workID, text: self.writer?.statusText ?? "")
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
            let outcome = await runQueue(model: model)
            pump.cancel()
            work.endTutorWork(Self.workID)
            if let notice = GenerationNoticeText.batchFinished(done: outcome.done, failed: outcome.failed) {
                GenerationNotices.post(notice)
            }
        }
    }

    func requestPause() {
        if runState == .running { runState = .pausing }
    }

    func stop() {
        guard runState != .idle else { return }
        runState = .stopping
        writer?.stop()
    }

    private func runQueue(model: MLXModel) async -> (done: Int, failed: Int) {
        var done = 0
        var failed = 0
        defer {
            runState = .idle
            writer = nil
        }
        while runState == .running, let job = queued.first {
            totalThisRun = finishedThisRun + queued.count
            update(job.id) { $0.status = .running; $0.errorMessage = nil }
            let outcome = await write(job, model: model)
            switch outcome {
            case .done(let storyID):
                update(job.id) { $0.status = .done; $0.completedAt = Date(); $0.resultStoryID = storyID }
                done += 1
                finishedThisRun += 1
            case .failed(let message):
                update(job.id) { $0.status = .failed; $0.completedAt = Date(); $0.errorMessage = message }
                failed += 1
                finishedThisRun += 1
            case .stopped:
                update(job.id) { $0.status = .queued }
            }
        }
        return (done, failed)
    }

    enum Outcome { case done(UUID), failed(String), stopped }

    private func write(_ job: StoryQueueJob, model: MLXModel) async -> Outcome {
        let library = StoryLibrary.shared
        let draft = StoryRecordDraft(StudyStoryRecord(topic: job.topic, level: job.level, genre: job.genre))
        let run = StoryWriter(tutor: TutorStore.shared, model: model) { library.saveWritten(draft.record) }
        writer = run
        let written = await run.writeText(for: draft, questionCount: job.questionCount, kinds: job.questionKinds)
        if written {
            run.finish()
            if LearnerSettings.shared.storyTranslationEnabled, !run.stopRequested {
                _ = await run.translateIfNeeded(for: draft)
            }
            return .done(draft.id)
        }
        if run.stopRequested { return .stopped }
        if case .failed(let message) = run.phase { return .failed(message) }
        return .failed("The story didn’t finish.")
    }

    private func update(_ id: UUID, _ change: (inout StoryQueueJob) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        change(&jobs[index])
        persist()
    }

    // MARK: Storage (files/Queue/stories.json)

    private var fileURL: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return base.appendingPathComponent("Queue", isDirectory: true).appendingPathComponent("stories.json")
    }

    private func load() {
        guard let url = fileURL, let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([StoryQueueJob].self, from: data) else { return }
        jobs = decoded
    }

    private func persist() {
        guard let url = fileURL, let data = try? JSONEncoder().encode(jobs) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url)
    }
}

/// Short Stories ▸ Batch Queue, as iOS's `BatchQueueView` with only its story jobs: what's running
/// (progress, Pause, Stop), Up Next, Run, and the finished stories (tap to read). Stories are
/// added from New Story („Add to Batch Queue instead“).
struct StoryQueueView: View {
    @State var queue = StoryQueue.shared
    @State var tutors = TutorStore.shared

    var body: some View {
        List {
            if queue.jobs.isEmpty {
                introSection.themedListRow()
            }
            if queue.isRunning {
                runningSection.themedListRow()
            }
            if !queue.queued.isEmpty {
                upNextSection.themedListRow()
            }
            addSection.themedListRow()
            if !queue.queued.isEmpty, !queue.isRunning {
                runSection.themedListRow()
            }
            if !queue.finished.isEmpty {
                finishedSection.themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Batch Queue")
        .navigationBarTitleDisplayMode(.inline)
    }

    var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Write several stories back to back", decorativeSystemImage: "moon.stars.fill")
                    .font(.headline)
                Text("Queue up short stories, then start the whole batch with one tap. Handy before bed: everything is waiting in your Library the next morning.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    var runningSection: some View {
        Section {
            if let job = queue.running {
                row(job)
            }
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: queue.writer?.progress ?? 0)
                Text(queue.writer?.statusText ?? "Starting…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            HStack {
                Button {
                    queue.requestPause()
                } label: {
                    Label(queue.runState == .pausing ? "Pausing after this job…" : "Pause",
                          decorativeSystemImage: "pause.fill")
                }
                .buttonStyle(.bordered)
                .disabled(queue.runState != .running)
                Spacer()
                Button(role: .destructive) {
                    queue.stop()
                } label: {
                    Label("Stop", decorativeSystemImage: "stop.fill")
                }
                .buttonStyle(.bordered)
                .disabled(queue.runState == .stopping)
            }
        } header: {
            Text("Job \(min(queue.finishedThisRun + 1, max(queue.totalThisRun, 1))) of \(max(queue.totalThisRun, 1))")
                .themedSectionHeader()
        } footer: {
            Text("Pause finishes the current job and holds the rest. Stop abandons the current job; it stays queued for next time.")
        }
    }

    var upNextSection: some View {
        Section {
            ForEach(queue.queued) { job in
                HStack {
                    row(job)
                    Spacer(minLength: 8)
                    if !queue.isRunning {
                        Button {
                            queue.remove(job.id)
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.red)
                                .spokenAs("Remove \(job.topic)")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            Text("Up Next").themedSectionHeader()
        } footer: {
            if queue.queued.count > 1 {
                Text("Jobs run top to bottom.")
            }
        }
    }

    var addSection: some View {
        Section {
            NavigationLink {
                StorySetupView()
            } label: {
                Label("Add a Story", decorativeSystemImage: "book.pages")
            }
        } footer: {
            Text("New Story ▸ Add to Batch Queue instead. Stories in the queue are written by \(tutors.available?.displayName ?? "the German Tutor") with your story settings.")
        }
    }

    var runSection: some View {
        Section {
            Button {
                queue.start()
            } label: {
                Label("Run \(queue.queued.count) Job\(queue.queued.count == 1 ? "" : "s")",
                      decorativeSystemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(tutors.available == nil)
            .listRowBackground(Color.clear)
        } footer: {
            if tutors.available == nil {
                Text("Stories need a German Tutor on this \(ThisDevice.name). Download one in Settings ▸ Model & Downloads.")
            } else {
                Text("You can leave the app or lock the screen; a notification says when the batch is done.")
            }
        }
    }

    var finishedSection: some View {
        Section {
            ForEach(queue.finished) { job in
                if let storyID = job.resultStoryID, job.status == .done {
                    NavigationLink {
                        StoryDetailView(storyID: storyID)
                    } label: {
                        row(job)
                    }
                } else {
                    row(job)
                }
            }
        } header: {
            HStack {
                Text("Finished").themedSectionHeader()
                Spacer()
                if !queue.isRunning {
                    Button("Clear") { queue.clearFinished() }
                        .font(.caption.weight(.semibold))
                }
            }
        }
    }

    func row(_ job: StoryQueueJob) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon(job))
                .foregroundStyle(tint(job))
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(job.topic)
                    .font(.subheadline)
                    .lineLimit(2)
                Text(job.errorMessage ?? job.detail)
                    .font(.caption)
                    .foregroundStyle(job.status == .failed ? Color.red : Color.secondary)
                    .lineLimit(3)
            }
        }
        .padding(.vertical, 2)
    }

    func icon(_ job: StoryQueueJob) -> String {
        switch job.status {
        case .queued: return "book.pages"
        case .running: return "hourglass"
        case .done: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    func tint(_ job: StoryQueueJob) -> Color {
        switch job.status {
        case .done: return .green
        case .failed: return .red
        default: return .pink
        }
    }
}

// MARK: - Progress

/// Short Stories ▸ Reading progress (iOS: Settings ▸ Stories ▸ Reading progress): iOS's screen
/// (`StoryProgressContent`, linked) over this phone's reading and quiz records.
struct StoryProgressView: View {
    @State var library = StoryLibrary.shared

    var body: some View {
        StoryProgressContent(
            sessions: library.readings.sorted { $0.date > $1.date },
            attempts: library.attempts.sorted { $0.date > $1.date }
        )
        .navigationTitle("Reading Progress")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { library.reload() }
    }
}
