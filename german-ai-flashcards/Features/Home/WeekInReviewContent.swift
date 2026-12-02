//
//  WeekInReviewContent.swift
//  german-ai-flashcards
//
//  The "This Week" block's content, shared by both apps: the headline, the 2×2 growth grid, the
//  from–until picker and the Weekly recap row. The numbers are the core's `WeekInReviewService`;
//  each app's owner (`WeekInReviewSection`) reads its own log and chats, keeps the range state,
//  and starts the recap chat its own way.
//

import SwiftUI

struct WeekInReviewContent: View {
    let review: WeekInReview
    @Binding var rangeStart: Date
    @Binding var rangeEnd: Date
    @Binding var usesCustomRange: Bool
    @Binding var isRangeExpanded: Bool
    /// The recap row's line (`WeekInReviewService.recapSubtitle`).
    let recapSubtitle: String
    let startRecap: () -> Void

    @Environment(\.appTheme) var theme

    static var defaultEnd: Date { Calendar.current.startOfDay(for: Date()) }
    static var defaultStart: Date {
        Calendar.current.date(byAdding: .day, value: -6, to: defaultEnd) ?? defaultEnd
    }

    var body: some View {
        // Only worth showing once there's a week (or a prior week) to reflect on. A custom range the
        // learner picked themselves always shows, even if it turns out to be empty — otherwise the
        // section would vanish the moment they looked at a quiet stretch, which reads as a bug.
        if usesCustomRange || review.hasActivity || review.hadPriorActivity {
            Section {
                if let headline = review.headline {
                    Label(headline, decorativeSystemImage: "chart.line.uptrend.xyaxis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.vertical, 2)
                }

                growthGrid
                    .padding(.vertical, 4)

                rangePicker

                recapButton
            } header: {
                Text(rangeTitle)
                    .themedSectionHeader()
                    .textCase(nil)
            } footer: {
                Text("\(rangeFooterLead) The weekly recap recycles your shakiest grammar and recent words into one chat — spaced practice in a single sitting.")
                    .font(.caption2)
            }
            .themedListRow()
        }
    }

    // MARK: - Range title, footer, and picker

    /// "This Week" by default; the actual dates once the learner picks a range, so the header can
    /// never claim "week" about a window that isn't one.
    var rangeTitle: String {
        guard usesCustomRange else { return "This Week" }
        return "\(Self.rangeFormatter.string(from: rangeStart)) – \(Self.rangeFormatter.string(from: rangeEnd))"
    }

    var rangeFooterLead: String {
        let n = review.dayCount
        return usesCustomRange
            ? "These \(n) day\(n == 1 ? "" : "s") versus the \(n) before them."
            : "Your last 7 days versus the 7 before."
    }

    /// Collapsed to a one-line summary until tapped — the section's job is the growth story, and a
    /// pair of date pickers permanently open would outweigh it.
    var rangePicker: some View {
        DisclosureGroup(isExpanded: $isRangeExpanded) {
            DatePicker(
                "From",
                selection: Binding(get: { rangeStart }, set: { setStart($0) }),
                in: Date.distantPast...rangeEnd,
                displayedComponents: .date
            )
            DatePicker(
                "Until",
                selection: Binding(get: { rangeEnd }, set: { setEnd($0) }),
                in: rangeStart...Date(),
                displayedComponents: .date
            )
            if usesCustomRange {
                Button {
                    withAnimation { resetRange() }
                } label: {
                    Label("Back to this week", decorativeSystemImage: "arrow.uturn.backward")
                }
                .font(.subheadline)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .font(.title3)
                    .foregroundStyle(.teal)
                    .frame(width: 38, height: 38)
                    .background(Color.teal.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Date range")
                        .themedLabel(.subheadline, size: 15)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Text(usesCustomRange ? rangeTitle : "Last 7 days")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    /// Moving either end keeps the window valid and switches the section onto it.
    func setStart(_ date: Date) {
        rangeStart = date
        if rangeEnd < date { rangeEnd = date }
        usesCustomRange = true
    }

    func setEnd(_ date: Date) {
        rangeEnd = date
        if rangeStart > date { rangeStart = date }
        usesCustomRange = true
    }

    func resetRange() {
        rangeStart = Self.defaultStart
        rangeEnd = Self.defaultEnd
        usesCustomRange = false
        isRangeExpanded = false
    }

    static let rangeFormatter: DateFormatter = {
        let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("MMMd"); return f
    }()

    // MARK: - Growth grid

    /// Two tiles a row; one a row when two don't fit side by side (iOS: the accessibility sizes,
    /// measured; Android: font size 150 % and up, where the Grid stand-in can't be measured).
    @ViewBuilder
    var growthGrid: some View {
        #if os(Android)
        if BigText.isOn { tileColumn } else { tileGrid }
        #else
        ViewThatFits(in: .horizontal) {
            tileGrid
            tileColumn
        }
        #endif
    }

    var tileGrid: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                activeDaysTile
                reviewedTile
            }
            GridRow {
                grammarTile
                wordsTile
            }
        }
    }

    var tileColumn: some View {
        VStack(spacing: 10) {
            activeDaysTile
            reviewedTile
            grammarTile
            wordsTile
        }
    }

    // Short titles so a half-width tile never cuts them ("Cards rev…", "Gramma…"); the screen
    // reader gets the long name.
    var activeDaysTile: some View {
        WeekStatTile(title: "Active days", value: "\(review.activeDays)",
                     detail: "of \(review.dayCount)",
                     delta: review.activeDays - review.prevActiveDays,
                     systemImage: "flame.fill", accent: .orange)
    }

    var reviewedTile: some View {
        WeekStatTile(title: "Reviewed", spokenTitle: "Cards reviewed", value: "\(review.cardsReviewed)",
                     delta: review.cardsReviewed - review.prevCardsReviewed,
                     systemImage: "rectangle.stack.fill", accent: .blue)
    }

    var grammarTile: some View {
        WeekStatTile(title: "Grammar", spokenTitle: "Grammar drills", value: "\(review.grammarExercises)",
                     delta: review.grammarExercises - review.prevGrammarExercises,
                     systemImage: "checklist", accent: .purple)
    }

    var wordsTile: some View {
        WeekStatTile(title: "Words", spokenTitle: "Words retained", value: "\(review.wordsRetained)",
                     delta: review.wordsRetained - review.prevWordsRetained,
                     systemImage: "arrow.2.circlepath", accent: .green)
    }

    // MARK: - Weekly recap

    var recapButton: some View {
        Button(action: startRecap) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.indigo)
                    .frame(width: 38, height: 38)
                    .background(Color.indigo.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weekly recap")
                        .themedLabel(.subheadline, size: 15)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Text(recapSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Stat tile

/// One growth figure: a big value with a delta chip versus last week beside it, over a tinted
/// card. Kept deliberately flat and adaptive so it reads in both light and dark and inside a
/// grouped List. The title has its line to itself and wraps between words, never cut.
struct WeekStatTile: View {
    let title: String
    /// The longer name the screen reader says ("Cards reviewed"); nil says `title`.
    var spokenTitle: String? = nil
    let value: String
    var detail: String? = nil
    let delta: Int
    let systemImage: String
    let accent: Color

    @Environment(\.appTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: systemImage)
                    .font(.caption)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(spokenTitle ?? title)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .themedLabel(.title2.weight(.bold), size: 22)
                    .foregroundStyle(.primary)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                deltaChip
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        // The tint wash stays (it's what tells the four figures apart); the theme supplies the
        // geometry and, on Kritzel/Grundform, the rule around it.
        .background(accent.opacity(0.10), in: tileShape)
        .overlay(tileShape.strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth))
    }

    var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous)
    }

    /// "▲ +3" when up, "▼ 2" when down, and nothing when flat — deltas only appear when there's a
    /// change worth noticing.
    @ViewBuilder
    var deltaChip: some View {
        if delta > 0 {
            Label("+\(delta)", decorativeSystemImage: "arrow.up")
                .labelStyle(.titleAndIcon)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.green)
        } else if delta < 0 {
            Label("\(delta)", decorativeSystemImage: "arrow.down")
                .labelStyle(.titleAndIcon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}
