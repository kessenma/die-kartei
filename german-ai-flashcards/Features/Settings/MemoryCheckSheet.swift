import SwiftUI

// Shared with Android (DieKarteiAndroid/shared_views.txt). The numbers, the consequences and what
// "Use It Anyway" remembers come from `MemoryCheckSheet+Platform.swift`, one per app: iOS measures
// the app's memory budget, Android compares the phone's RAM with the tutor's tier.

/// One line under "What that means".
struct MemoryCheckPoint: Hashable {
    let text: String
    let symbol: String
}

/// One of the sheet's two bars: an amount, and how it is written.
struct MemoryCheckFigure {
    let mb: Int
    let label: String
}

/// Shown before loading a model this device doesn't have the memory for. It states the two numbers
/// that matter and what follows from them, then lets the user decide — a big model on a small phone
/// is slow and stops early, which is a trade some people will happily make.
struct MemoryCheckSheet: View {
    let model: MLXModel
    /// The best model that does fit here, offered as the one-tap alternative.
    let alternative: MLXModel
    var onUseAnyway: () -> Void
    var onUseAlternative: (MLXModel) -> Void
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            Image(systemName: "memorychip")
                                .font(.title)
                                .foregroundStyle(.orange)
                                .accessibilityHidden(true)
                            Text(headline)
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        memoryBar
                    }
                    .padding(.vertical, 6)
                }

                Section("What that means") {
                    ForEach(consequences, id: \.self) { point in
                        Label(point.text, decorativeSystemImage: point.symbol)
                    }
                }
                .font(.subheadline)

                Section {
                    Button {
                        rememberUseAnyway()
                        onUseAnyway()
                        dismiss()
                    } label: {
                        Text("Use It Anyway")
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.orange)

                    if alternative != model {
                        Button {
                            onUseAlternative(alternative)
                            dismiss()
                        } label: {
                            Text("Use \(alternative.rawValue) Instead")
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Button(role: .cancel) {
                        dismiss()
                    } label: {
                        Text("Cancel")
                            .frame(maxWidth: .infinity)
                    }
                } footer: {
                    Text(footerText)
                        .font(.caption2)
                }
            }
            .macSheetSize()
            .navigationTitle("Memory Check")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// Two bars on a shared scale: what the model wants, and what this device has to give.
    private var memoryBar: some View {
        let needed = neededFigure
        let available = availableFigure
        let scale = Double(max(needed.mb, available.mb))
        return VStack(alignment: .leading, spacing: 8) {
            barRow(
                label: "Needs",
                value: needed.label,
                fraction: scale > 0 ? Double(needed.mb) / scale : 0,
                color: .orange
            )
            barRow(
                label: "You have",
                value: available.label,
                fraction: scale > 0 ? Double(available.mb) / scale : 0,
                color: .green
            )
        }
    }

    private func barRow(label: String, value: String, fraction: Double, color: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 62, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ThemeSystemColor.gray5)
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * fraction))
                }
            }
            .frame(height: 10)
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .trailing)
        }
    }
}
