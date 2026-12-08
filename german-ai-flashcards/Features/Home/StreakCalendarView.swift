//
//  StreakCalendarView.swift
//  german-ai-flashcards
//
//  A study-streak calendar for the top of the Home hub, with a range toggle: a finger-friendly
//  Week strip and Month grid (big, tappable day cells), plus the GitHub-style contribution heatmap
//  as a side-scrolling 3-Month and (overview-only) Year view. Every view shades a day from empty
//  (a plain "you didn't study" day) up to deep blue by how much was done, reading the same
//  `StudyDay` log the flame streak is built on — so a colored cell and a streak day are always the
//  same thing. Tapping a day opens a breakdown of what was actually practiced that date.
//
//  Both apps compile this file. The rules (ranges, shade bands, the calendar maths) are in
//  StreakCalendar.swift in the core; each app's `StreakCalendarSection` reads its own log into a
//  `StreakLog` and hands it to `StreakCalendarSectionBody`, and each has its own `DayDetailSheet`
//  loader (DayDetailSheet+Platform.swift).
//

import SwiftUI

// MARK: - Section (drop-in for the Home hub's List)

/// The streak calendar packaged as a self-contained `List` section: it owns the range toggle,
/// the Items/Time shading switch, and the day-detail sheet, so a caller only drops in
/// `StreakCalendarSection()` (each app's, which reads its log into the `StreakLog` here).
///
/// The week/month page offsets live here rather than inside the child views, because the time
/// summary underneath has to describe the range you're actually looking at.
struct StreakCalendarSectionBody: View {
    let log: StreakLog
    @State var selectedDay: CalendarDay?
    @State var weekOffset = 0
    @State var monthOffset = 0
    @AppStorage("streak.calendarRange") var range: StreakRange = .month
    @AppStorage("streak.shadeByTime") var shadeByTime = false
    @Environment(\.appTheme) var theme
    /// PROTOTYPE (UI_POLISH.md Phase 8a, `HomeLayout`): start as this week's strip only; a tap
    /// on it opens the whole calendar in place.
    var compact: Bool = false
    /// The compact strip was tapped open.
    @State var expanded = false

    var showsStrip: Bool { compact && !expanded }

    var body: some View {
        Section {
            if showsStrip {
                WeekStrip(metrics: metrics, offset: $weekOffset, onSelect: { _ in openMonth() },
                          showsPager: false)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture { openMonth() }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Shows the month")
            } else {
                Picker("Range", selection: $range) {
                    ForEach(StreakRange.allCases) { Text($0.label).tag($0) }
                }
                .segmentedOrMenuPicker()

                VStack(alignment: .leading, spacing: 12) {
                    calendar
                    StreakLegend(shadeByTime: $shadeByTime)
                }
                .padding(.vertical, 4)
                .sheet(item: $selectedDay) { day in
                    DayDetailSheet(dayStart: day.date)
                }

                StreakTimeSummary(summary: timeSummary, caption: rangeCaption)
                if compact {
                    Button("Show this week only") { expanded = false }
                        .font(.subheadline)
                }
            }
        } header: {
            header
        } footer: {
            Text(showsStrip
                 ? "This week. Tap it to see the month."
                 : range.isTappable
                 ? "Darker means a bigger study day. Tap any day to see what you practiced."
                 : "Darker means a bigger study day. A year at a glance.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// The compact strip's tap: this month's calendar (the range picker is there to change it).
    func openMonth() {
        weekOffset = 0
        monthOffset = 0
        range = .month
        expanded = true
    }

    @ViewBuilder
    private var calendar: some View {
        switch range {
        case .week:
            WeekStrip(metrics: metrics, offset: $weekOffset, onSelect: select)
        case .month:
            MonthGrid(metrics: metrics, offset: $monthOffset, onSelect: select)
        case .threeMonths:
            StreakGrid(weeks: 13, cell: 17, tappable: true, metrics: metrics, onSelect: select)
        case .year:
            StreakGrid(weeks: 53, cell: 10, tappable: false, metrics: metrics, onSelect: select)
        }
    }

    private func select(_ date: Date) { selectedDay = CalendarDay(date: date) }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            // Label language (docs/NAVIGATION.md): "Deine Serie · Your Streak" in Beide.
            Text(verbatim: BilingualLabel.text(de: "Deine Serie", en: "Your Streak"))
                .themedSectionHeader()
            Spacer()
            if streak > 0 {
                Label(BilingualLabel.choose(
                    both: "\(streak) day\(streak == 1 ? "" : "s")",
                    de: "\(streak) \(streak == 1 ? "Tag" : "Tage")",
                    en: "\(streak) day\(streak == 1 ? "" : "s")"), decorativeSystemImage: "flame.fill")
                    .themedLabel(.caption.weight(.bold), size: 13)
                    .foregroundStyle(.orange)
                    .labelStyle(.titleAndIcon)
            }
        }
        .textCase(nil)
    }

    private var streak: Int { log.streak }

    // MARK: Metrics

    /// Every signal the streak counts, summed per day into one "how much" number (`StreakLog`).
    private var metrics: DayMetrics { log.metrics(byTime: shadeByTime) }

    // MARK: Range summary

    /// The half-open span the summary describes — the page you're on for Week/Month, and the
    /// trailing window the heatmap draws for 3-Month/Year.
    private var summaryRange: (start: Date, end: Date) {
        StreakCalendarMath.summaryRange(range, weekOffset: weekOffset, monthOffset: monthOffset)
    }

    private var timeSummary: StudyTimeSummary {
        let span = summaryRange
        return log.timeSummary(from: span.start, to: span.end)
    }

    /// "this week" / "in October" / "in the last 3 months" — what the total is a total *of*.
    private var rangeCaption: String {
        let cal = studyCalendar
        let today = cal.startOfDay(for: Date())
        switch range {
        case .week:
            if weekOffset == 0 { return "this week" }
            return weekOffset == -1 ? "last week" : "that week"
        case .month:
            if monthOffset == 0 { return "this month" }
            let month = summaryRange.start
            let sameYear = cal.component(.year, from: month) == cal.component(.year, from: today)
            return "in \(Self.captionMonthFormatter.string(from: month))"
                + (sameYear ? "" : " \(cal.component(.year, from: month))")
        case .threeMonths:
            return "in the last 3 months"
        case .year:
            return "in the last year"
        }
    }

    private static let captionMonthFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("LLLL"); return f
    }()
}

// MARK: - Shade colours

/// The empty → deep-blue ramp's colours (the bands are `StreakShade.level` in the core).
extension StreakShade {
    static func color(_ level: Int) -> Color {
        switch level {
        case 0:  return ThemeSystemColor.tertiaryFill // "you didn't study" — a faint, adaptive blank
        case 1:  return Color.blue.opacity(0.28)
        case 2:  return Color.blue.opacity(0.48)
        case 3:  return Color.blue.opacity(0.70)
        default: return Color.blue.opacity(0.95)
        }
    }

    /// Legible day-number color for a labeled cell: white once the blue is dark, faded for a
    /// future day, primary otherwise.
    static func textColor(level: Int, isFuture: Bool) -> Color {
        if isFuture { return Color.secondary.opacity(0.6) }
        return level >= 3 ? .white : .primary
    }
}

// MARK: - Calendar math helpers

private let studyCalendar = Calendar.current

/// Monday (locale-independent) of the week containing `date`, so rows/strips are always Mon…Sun.
private func mondayOfWeek(containing date: Date) -> Date {
    StreakCalendarMath.mondayOfWeek(containing: date, calendar: studyCalendar)
}

// MARK: - Legend

/// The shade ramp, plus the switch that decides what the ramp measures: how many things you did,
/// or how long you spent.
struct StreakLegend: View {
    @Binding var shadeByTime: Bool

    @Environment(\.appTheme) var theme

    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        #if os(Android)
        // At big text the ramp and the switch can't share a line ("Mor e", "Item s"): the switch
        // goes under the ramp as a menu.
        if TextFit.isBig(dynamicTypeSize) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) { ramp }
                shadePicker
                    .segmentedOrMenuPicker()
            }
        } else {
            HStack(spacing: 5) {
                ramp
                Spacer(minLength: 8)
                shadePicker
                    .pickerStyle(.segmented)
                    .frame(width: 168)   // Material's segments need the room, or "Items" wraps
            }
        }
        #else
        HStack(spacing: 5) {
            ramp
            Spacer(minLength: 8)
            shadePicker
                .pickerStyle(.segmented)
                .frame(width: 116)
        }
        #endif
    }

    @ViewBuilder
    var ramp: some View {
        Text("Less")
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .fixedSize()
        ForEach(0..<5, id: \.self) { level in
            RoundedRectangle(cornerRadius: theme.innerRadius(2), style: .continuous)
                .fill(StreakShade.color(level))
                .frame(width: 11, height: 11)
        }
        Text("More")
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    var shadePicker: some View {
        Picker("Shade by", selection: $shadeByTime) {
            Text("Items").tag(false)
            Text("Time").tag(true)
        }
    }
}

// MARK: - Range time summary

/// The "how long have I actually spent" line under the calendar: the total for the range on
/// screen, with the two numbers that keep it honest — how many days were active, and the average
/// across those days.
struct StreakTimeSummary: View {
    let summary: StudyTimeSummary
    /// "this week" / "in October" — what the total covers.
    let caption: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "clock.fill")
                .font(.subheadline)
                .foregroundStyle(.blue)
                .frame(width: 34, height: 34)
                .background(Color.blue.opacity(0.12), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(summary.hasTime ? StudyTimeFormat.long(summary.totalSeconds) : "No time logged")
                    .themedLabel(.headline, size: 17)
                    .foregroundStyle(.primary)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if summary.activeDays > 0 {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(summary.activeDays) active day\(summary.activeDays == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if summary.hasTime {
                        Text("avg \(StudyTimeFormat.long(summary.averageSeconds))/day")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pager header (Week / Month)

/// The `‹ title ›` strip above the paged calendar views. Chevrons are given a wide tap target and
/// the "next" one is disabled at the present so you can't page into the future.
struct CalendarPager: View {
    let title: String
    let canGoNext: Bool
    let onPrev: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            chevron("chevron.left", spoken: "Previous", enabled: true, action: onPrev)
            Spacer()
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer()
            chevron("chevron.right", spoken: "Next", enabled: canGoNext, action: onNext)
        }
    }

    private func chevron(_ system: String, spoken: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 32)
                .contentShape(Rectangle())
                .spokenAs(spoken)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.25)
    }
}

// MARK: - Week strip (big, tappable)

struct WeekStrip: View {
    let metrics: DayMetrics
    /// Owned by the section so the time summary can describe the week you paged to.
    @Binding var offset: Int
    let onSelect: (Date) -> Void
    /// The ‹ dates › pager above the days (off for Home's compact strip, PROTOTYPE Phase 8a).
    var showsPager: Bool = true

    @Environment(\.appTheme) var theme

    private let cal = studyCalendar

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("EEE"); return f
    }()
    private static let dayNumFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("d"); return f
    }()
    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("MMMd"); return f
    }()

    var body: some View {
        VStack(spacing: 10) {
            if showsPager {
                CalendarPager(title: title, canGoNext: offset < 0,
                              onPrev: { offset -= 1 }, onNext: { offset += 1 })
            }
            HStack(spacing: 6) {
                ForEach(days, id: \.self) { date in
                    cell(date)
                }
            }
        }
    }

    private var monday: Date {
        cal.date(byAdding: .day, value: 7 * offset, to: mondayOfWeek(containing: Date())) ?? Date()
    }

    private var days: [Date] {
        (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
    }

    private var title: String {
        let end = days.last ?? monday
        return "\(Self.monthDayFormatter.string(from: monday)) – \(Self.monthDayFormatter.string(from: end))"
    }

    private func cell(_ date: Date) -> some View {
        let today = cal.startOfDay(for: Date())
        let isFuture = date > today
        let level = metrics.level(on: date)
        let seconds = metrics.secondsSpent(on: date)
        let radius = theme.innerRadius(10)   // Grundform squares the day cells off
        return VStack(spacing: 5) {
            Text(Self.weekdayFormatter.string(from: date))
                .font(.caption2)
                .foregroundStyle(.secondary)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(isFuture ? ThemeSystemColor.tertiaryFill.opacity(0.4) : StreakShade.color(level))
                .frame(height: 50)
                .overlay(
                    // The week view has room to say how long as well as which day.
                    VStack(spacing: 1) {
                        Text(Self.dayNumFormatter.string(from: date))
                            .font(.callout.weight(.semibold))
                        if seconds > 0 && !isFuture {
                            Text(StudyTimeFormat.short(seconds))
                                .font(.system(size: 9, weight: .medium))
                                .opacity(0.85)
                        }
                    }
                    .foregroundStyle(StreakShade.textColor(level: level, isFuture: isFuture))
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 2)
                )
                .overlay(todayRing(date, cornerRadius: radius))
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(date.formatted(date: .abbreviated, time: .omitted)))
        .accessibilityValue(Text(isFuture ? "Upcoming" : metrics.spokenValue(on: date)))
        // Without the pager (Home's compact strip) every day opens the month, upcoming ones too.
        .onTapGesture { if !isFuture || !showsPager { onSelect(date) } }
    }
}

// MARK: - Month grid (big, tappable)

struct MonthGrid: View {
    let metrics: DayMetrics
    /// Owned by the section so the time summary can describe the month you paged to.
    @Binding var offset: Int
    let onSelect: (Date) -> Void

    @Environment(\.appTheme) var theme

    private let cal = studyCalendar
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    private let weekdayHeaders = ["M", "T", "W", "T", "F", "S", "S"]

    private static let dayNumFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("d"); return f
    }()
    private static let monthTitleFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("LLLL yyyy"); return f
    }()

    var body: some View {
        VStack(spacing: 10) {
            CalendarPager(title: Self.monthTitleFormatter.string(from: firstOfMonth),
                          canGoNext: offset < 0,
                          onPrev: { offset -= 1 }, onNext: { offset += 1 })
            HStack(spacing: 6) {
                ForEach(weekdayHeaders.indices, id: \.self) { i in
                    Text(weekdayHeaders[i])
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            #if os(Android)
            // SkipUI draws nothing for a LazyVGrid inside a List row: plain week rows instead.
            VStack(spacing: 6) {
                ForEach(0..<((cells.count + 6) / 7), id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { column in
                            slot(row * 7 + column)
                        }
                    }
                }
            }
            #else
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(cells.indices, id: \.self) { i in
                    if let date = cells[i] {
                        cell(date)
                    } else {
                        Color.clear.frame(height: 42)
                    }
                }
            }
            #endif
        }
    }

    #if os(Android)
    /// One place in a week row: a day, or a blank before the 1st or after the last.
    @ViewBuilder
    func slot(_ i: Int) -> some View {
        if i < cells.count, let date = cells[i] {
            cell(date).frame(maxWidth: .infinity)
        } else {
            Color.clear.frame(height: 42).frame(maxWidth: .infinity)
        }
    }
    #endif

    /// Midnight on the 1st of the currently-shown month.
    private var firstOfMonth: Date {
        let start = cal.date(from: cal.dateComponents([.year, .month], from: cal.startOfDay(for: Date()))) ?? Date()
        return cal.date(byAdding: .month, value: offset, to: start) ?? start
    }

    /// Leading `nil` pads (for the weekdays before the 1st) then one entry per day of the month.
    private var cells: [Date?] {
        StreakCalendarMath.monthCells(firstOfMonth: firstOfMonth, calendar: cal)
    }

    private func cell(_ date: Date) -> some View {
        let today = cal.startOfDay(for: Date())
        let isFuture = date > today
        let level = metrics.level(on: date)
        let radius = theme.innerRadius(9)   // Grundform squares the day cells off
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(isFuture ? ThemeSystemColor.tertiaryFill.opacity(0.4) : StreakShade.color(level))
            .frame(height: 42)
            .overlay(
                Text(Self.dayNumFormatter.string(from: date))
                    .themedLabel(.subheadline, size: 15)
                    .foregroundStyle(StreakShade.textColor(level: level, isFuture: isFuture))
            )
            .overlay(todayRing(date, cornerRadius: radius))
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(date.formatted(date: .abbreviated, time: .omitted)))
            .accessibilityValue(Text(isFuture ? "Upcoming" : metrics.spokenValue(on: date)))
            .onTapGesture { if !isFuture { onSelect(date) } }
    }
}

// MARK: - Heatmap grid (3-Month / Year)

/// Identifies a tapped cell for the day-detail sheet.
struct CalendarDay: Identifiable {
    let date: Date
    var id: TimeInterval { date.timeIntervalSince1970 }
}

/// The GitHub-style contribution grid: columns are weeks (oldest left), rows are Mon…Sun. Cell
/// size, week span, and tappability are all set by the caller so it can serve both the medium
/// 3-Month view and the tiny Year overview.
/// Internal, not private: the Grammatik hub's Fortschritt pane draws a grammar-only copy of this
/// grid (`weeks: 13, tappable: false`) from its own `DayMetrics`, so both heat grids read off one
/// `StreakShade` ramp and can never drift apart. `WeekStrip` and `MonthGrid` stay private — they
/// need the section's pager binding and their tap opens `DayDetailSheet`, which shows every kind
/// of activity for a day and would be a lie on a grammar-only screen.
struct StreakGrid: View {
    let weeks: Int
    var cell: CGFloat = 14
    var tappable: Bool = true
    let metrics: DayMetrics
    let onSelect: (Date) -> Void

    @Environment(\.appTheme) var theme
    #if os(Android)
    /// Bumped a few times after the grid appears: the lazy row takes a moment before it scrolls.
    @State var scrollTick = 0
    #endif

    private let spacing: CGFloat = 3
    private let labelWidth: CGFloat = 26
    private let cal = studyCalendar

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("MMM"); return f
    }()

    var body: some View {
        // The weekday key stays pinned outside the scroll so it's always visible, even after the
        // grid auto-scrolls to today.
        HStack(alignment: .top, spacing: spacing) {
            weekdayColumn
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    #if os(Android)
                    // SkipUI's ScrollViewReader only scrolls lazy stacks (a plain HStack stays at
                    // the oldest week), so Android lays the weeks out in a LazyHStack. Compose can't
                    // ask a lazy row for its intrinsic height, so it gets a fixed one.
                    LazyHStack(alignment: .top, spacing: spacing) {
                        ForEach(columns) { col in
                            column(col).id(col.index)
                        }
                    }
                    .padding(.trailing, 2)
                    .frame(height: 11 + 7 * (cell + spacing))
                    #else
                    HStack(alignment: .top, spacing: spacing) {
                        ForEach(columns) { col in
                            column(col).id(col.index)
                        }
                    }
                    .padding(.trailing, 2)
                    #endif
                }
                .onAppear {
                    guard let last = columns.last?.index else { return }
                    DispatchQueue.main.async {
                        proxy.scrollTo(last, anchor: .trailing)
                    }
                }
                #if os(Android)
                // Keyed on the span: switching 3 Mo ↔ Year keeps this view (and its scroll) on Android.
                .task(id: weeks) {
                    for _ in 0..<3 {
                        try? await Task.sleep(nanoseconds: 150_000_000)
                        scrollTick += 1
                    }
                }
                .onChange(of: scrollTick) { _, _ in
                    guard let last = columns.last?.index else { return }
                    proxy.scrollTo(last, anchor: .trailing)
                }
                #endif
            }
        }
    }

    // MARK: Columns

    private struct WeekColumn: Identifiable {
        var id: Int { index }
        let index: Int
        /// 7 entries, Mon…Sun. `nil` = a future day (drawn blank to keep the grid rectangular).
        let days: [Date?]
        /// Set on the first column of each month, for the labels along the top.
        let monthLabel: String?
    }

    private var today: Date { cal.startOfDay(for: Date()) }

    private var columns: [WeekColumn] {
        let thisMonday = mondayOfWeek(containing: today)
        let firstMonday = cal.date(byAdding: .day, value: -7 * (weeks - 1), to: thisMonday) ?? thisMonday
        var result: [WeekColumn] = []
        var lastMonth = -1
        for w in 0..<weeks {
            guard let weekStart = cal.date(byAdding: .day, value: 7 * w, to: firstMonday) else { continue }
            var days: [Date?] = []
            for d in 0..<7 {
                let date = cal.date(byAdding: .day, value: d, to: weekStart) ?? weekStart
                days.append(date <= today ? date : nil)
            }
            let month = cal.component(.month, from: weekStart)
            let label = month == lastMonth ? nil : Self.monthFormatter.string(from: weekStart)
            lastMonth = month
            result.append(WeekColumn(index: w, days: days, monthLabel: label))
        }
        return result
    }

    private func column(_ col: WeekColumn) -> some View {
        VStack(spacing: spacing) {
            Text(col.monthLabel ?? "")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: true, vertical: false) // let the label overflow its slot
                .frame(width: cell, height: 11, alignment: .leading)
            ForEach(0..<7, id: \.self) { row in
                cellView(col.days[row])
            }
        }
    }

    /// The fixed weekday key on the left (Mon / Wed / Fri, like GitHub).
    private var weekdayColumn: some View {
        VStack(spacing: spacing) {
            Color.clear.frame(width: labelWidth, height: 11) // aligns with the month-label row
            ForEach(0..<7, id: \.self) { row in
                Text(["Mon", "", "Wed", "", "Fri", "", ""][row])
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .frame(width: labelWidth, height: cell, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func cellView(_ date: Date?) -> some View {
        if let date {
            let radius = theme.innerRadius(3)
            let square = RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(StreakShade.color(metrics.level(on: date)))
                .frame(width: cell, height: cell)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(
                            cal.isDateInToday(date)
                                ? AnyShapeStyle(.tint)
                                : AnyShapeStyle(Color.primary.opacity(0.06)),
                            lineWidth: cal.isDateInToday(date) ? 1.5 : 0.5
                        )
                )
                .accessibilityLabel(Text(date.formatted(date: .abbreviated, time: .omitted)))
                .accessibilityValue(Text(metrics.spokenValue(on: date)))

            if tappable {
                square
                    .contentShape(Rectangle())
                    .onTapGesture { onSelect(date) }
            } else {
                square
            }
        } else {
            Color.clear.frame(width: cell, height: cell)
        }
    }
}

// MARK: - Today ring (shared by the labeled views)

/// A tinted border shown only when `date` is today, sized to overlay a labeled day cell. Drawn in
/// the ambient `.tint` so it tracks the active theme's accent rather than the fixed app accent.
private func todayRing(_ date: Date, cornerRadius: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .strokeBorder(
            studyCalendar.isDateInToday(date) ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear),
            lineWidth: 2
        )
}
