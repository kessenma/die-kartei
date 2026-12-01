//
//  DayDetailSheet.swift
//  german-ai-flashcards
//
//  The streak calendar's day sheet: that day's time on task, split by activity, and what was
//  done. Both apps compile this file; each reads its own store in DayDetailSheet+Platform.swift
//  (`loadDay()`).
//

import SwiftUI
#if !os(Android)
import SwiftData
#endif

/// One thing the learner did on the tapped day, ready to render as a row.
struct DayExercise: Identifiable {
    let id = UUID()
    let time: Date
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
}

/// One activity family's share of a day's time, for the sheet's breakdown.
struct TimeSlice: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let tint: Color
    let seconds: Int
}

/// The "what did I do that day" sheet. Fetches the timestamped records that fall on `dayStart`
/// once, maps them to a unified timeline, and lists them under that day's time on task. Falls back
/// to the `StudyDay` totals for the one case that leaves no per-record trail (cross-deck "Daily
/// Review", which has no deck to hang a `QuizResult` on).
struct DayDetailSheet: View {
    let dayStart: Date

    #if !os(Android)
    @Environment(\.modelContext) var context
    #endif
    @Environment(\.dismiss) var dismiss

    @State var exercises: [DayExercise] = []
    @State var totalSeconds = 0
    @State var slices: [TimeSlice] = []
    @State var loaded = false

    @Environment(\.appTheme) var theme

    private static let titleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEE MMMd")
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            Group {
                if exercises.isEmpty && totalSeconds == 0 {
                    ContentUnavailableView(
                        "No study logged",
                        systemImage: "moon.zzz",
                        description: Text("You didn't record any learning on this day.")
                    )
                } else {
                    List {
                        if totalSeconds > 0 {
                            Section {
                                timeHeader
                                ForEach(slices) { slice in
                                    sliceRow(slice)
                                }
                            } header: {
                                Text("Time on task").themedSectionHeader()
                            }
                            .themedListRow()
                        }
                        if !exercises.isEmpty {
                            Section {
                                ForEach(exercises) { ex in
                                    row(ex)
                                }
                            } header: {
                                Text("\(exercises.count) \(exercises.count == 1 ? "activity" : "activities")")
                                    .themedSectionHeader()
                            }
                            .themedListRow()
                        }
                    }
                    .themedListScreen()
                }
            }
            .navigationTitle(Self.titleFormatter.string(from: dayStart))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let day = loadDay()
            exercises = day.exercises
            totalSeconds = day.total
            slices = day.slices
        }
    }

    /// The day's headline number, with the share bar underneath it.
    private var timeHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(StudyTimeFormat.long(totalSeconds))
                    .themedLabel(.title2.weight(.semibold), size: 22)
                Text("studied")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            // A single stacked bar: each activity's share of the day, in its own color.
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(slices) { slice in
                        Capsule()
                            .fill(slice.tint)
                            .frame(width: max(3, geo.size.width * shareOf(slice)))
                    }
                }
            }
            .frame(height: 8)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func shareOf(_ slice: TimeSlice) -> Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(slice.seconds) / Double(totalSeconds)
    }

    private func sliceRow(_ slice: TimeSlice) -> some View {
        HStack(spacing: 10) {
            Image(systemName: slice.icon)
                .font(.footnote)
                .foregroundStyle(slice.tint)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(slice.label)
                .font(.subheadline)
            Spacer(minLength: 8)
            Text(StudyTimeFormat.long(slice.seconds))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private func row(_ ex: DayExercise) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ex.icon)
                .font(.title3)
                .foregroundStyle(ex.tint)
                .frame(width: 36, height: 36)
                .background(ex.tint.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(ex.title)
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(ex.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(Self.timeFormatter.string(from: ex.time))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

extension TimeSlice {
    /// A slice from the shared breakdown (`DayDetailFacts.timeSlices`).
    init(_ fact: DayTimeSliceFact) {
        self.init(label: fact.label, icon: fact.icon, tint: fact.accent.color, seconds: fact.seconds)
    }
}

extension DayExercise {
    /// A row from the day's totals (`DayDetailFacts.totals`), at the day's last activity.
    init(_ fact: DayTotalsFact, time: Date) {
        self.init(time: time, icon: fact.icon, tint: fact.accent.color, title: fact.title, subtitle: fact.subtitle)
    }

    /// One saved round (`DayRoundRows`).
    init(_ row: DayRoundRow) {
        let tint: Color = switch row.tint {
        case .accent(let accent): accent.color
        case .topic(let topic):   topic?.color ?? .purple
        }
        self.init(time: row.time, icon: row.icon, tint: tint, title: row.title, subtitle: row.subtitle)
    }
}
