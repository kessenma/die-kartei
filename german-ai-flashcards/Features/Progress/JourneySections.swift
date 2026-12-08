//
//  JourneySections.swift
//  german-ai-flashcards
//
//  „Dein Weg"'s sections, shared by both apps (linked into the Android app's SharedViews): then
//  vs now, the comeback words, the month-grouped timeline and the „Weißt du es noch?" probe.
//  Each app has its own owner (`JourneyView`) that reads its stores and draws the header — iOS
//  the live RealityKit climb, Android the Figur still. The rules are `JourneyService` (core).
//

import SwiftUI

// MARK: - Then vs now

struct JourneyThenNowSection: View {
    let start: (line: String, detail: String)
    let now: (line: String, detail: String)
    let trend: String?

    var body: some View {
        Section {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(start.line)
                        .themedLabel(.subheadline, size: 15)
                        .fontWeight(.semibold)
                    Text(start.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.right")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 18)
                    .accessibilityHidden(true)
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: BilingualLabel.text("Heute · Now"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(now.line)
                        .themedLabel(.subheadline, size: 15)
                        .fontWeight(.semibold)
                    Text(now.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            if let trend {
                Label(trend, decorativeSystemImage: "chart.line.uptrend.xyaxis")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Damals & heute · Then and Now")).themedSectionHeader()
        } footer: {
            Text("Built means proven here — a blueprint from a check never counts. The rest of this screen is every step in between.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

// MARK: - Comeback words

/// Words forgotten at least once and re-proven — detectable live but not datable (cards carry
/// no history), so they get a summary card here rather than fake timeline dates. The weekly
/// recorder dates new ones from now on.
struct JourneyComebackSection: View {
    let words: [String]

    var body: some View {
        if !words.isEmpty {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    BauhausIcon(assetName: "pyramid-icon-zurueckgeholt",
                                fallbackSystemImage: "arrow.uturn.backward.circle",
                                fallbackTint: .indigo,
                                fallbackBackground: Color.indigo.opacity(0.14),
                                size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: BilingualLabel.text("Zurückgeholt · Comeback words"))
                            .themedLabel(.subheadline, size: 15)
                            .fontWeight(.semibold)
                        Text(words.prefix(8).joined(separator: ", ")
                             + (words.count > 8 ? " … \(words.count) in all" : ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Forgotten once, proven again — the hardest kind of learned.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            .themedListRow()
        }
    }
}

// MARK: - Timeline

struct JourneyTimelineSections: View {
    let months: [JourneyMonth]

    var body: some View {
        if months.isEmpty {
            Section {
                ContentUnavailableView {
                    // The one icon on this screen that isn't a 44pt row mark, so it gets the
                    // signpost at the size an empty state deserves.
                    VStack(spacing: 10) {
                        BauhausIcon(assetName: "pyramid-icon-wegweiser",
                                    fallbackSystemImage: "signpost.right",
                                    fallbackTint: .teal,
                                    fallbackBackground: .clear,
                                    size: 64)
                        Text("Noch keine Meilensteine")
                    }
                } description: {
                    Text("Your first session lays the first stone — everything you conquer lands here.")
                }
            }
            .themedListRow()
        } else {
            #if os(Android)
            // SkipUI draws Sections made by a ForEach as single plain rows, so Android lists every
            // month in one section, each month's name as a header row.
            Section {
                ForEach(rows) { row in
                    if let event = row.event {
                        JourneyEventRow(event: event)
                    } else {
                        Text(row.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .padding(.top, 8)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .themedListRow()
            #else
            ForEach(months) { month in
                Section {
                    ForEach(month.events) { event in
                        JourneyEventRow(event: event)
                    }
                } header: {
                    Text(month.title).themedSectionHeader()
                }
                .themedListRow()
            }
            #endif
        }
    }

    #if os(Android)
    struct Row: Identifiable {
        let id: String
        let title: String
        let event: JourneyEvent?
    }

    var rows: [Row] {
        months.flatMap { month in
            [Row(id: "month-\(month.id.timeIntervalSince1970)", title: month.title, event: nil)]
                + month.events.map { Row(id: $0.id, title: $0.title, event: $0) }
        }
    }
    #endif
}

struct JourneyEventRow: View {
    let event: JourneyEvent

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            BauhausIcon(assetName: event.assetSlug.map { "pyramid-icon-\($0)" } ?? "",
                        fallbackSystemImage: event.systemImage,
                        fallbackTint: event.tint,
                        fallbackBackground: event.tint.opacity(0.14),
                        size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                Text(event.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(event.date.formatted(.dateTime.day().month()))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(event.title). \(event.subtitle). \(event.date.formatted(date: .abbreviated, time: .omitted))")
    }
}

// MARK: - „Weißt du es noch?"

struct JourneyProbeSection: View {
    let probe: JourneyProbe
    /// Nil until answered; then whether the answer was right.
    let outcome: Bool?
    let answer: (String) -> Void

    @Environment(\.appTheme) var theme

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(probe.question)
                    .themedLabel(.subheadline, size: 16)
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)

                if let outcome {
                    Label(probe.outcomeLine(right: outcome),
                          decorativeSystemImage: outcome ? "checkmark.circle.fill" : "arrow.uturn.backward.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(outcome ? .green : .orange)
                } else {
                    HStack(spacing: 10) {
                        ForEach(probe.choices, id: \.self) { choice in
                            Button {
                                answer(choice)
                            } label: {
                                Text(choice)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(ThemeSystemColor.tertiaryFill,
                                                in: RoundedRectangle(cornerRadius: theme.innerRadius(10), style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text(verbatim: BilingualLabel.text("Weißt du es noch? · Still Know It?")).themedSectionHeader()
        } footer: {
            Text(probe.footer(answered: outcome != nil))
                .font(.caption2)
        }
        .themedListRow()
    }
}
