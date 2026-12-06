import SwiftUI

// Moved out of ConversationView.swift (unchanged but for the runtime's type) so the Android chat
// shows the same banner: it reads `any TutorStatus`, which MLXGenerationService and Android's
// TutorStore both are. Built into the Android app too.

/// The line over the chat's input while the tutor downloads or loads: spinner, what's happening,
/// bytes, and a progress bar once the download fraction is known.
struct ModelLoadingBanner: View {
    var service: any TutorStatus
    let model: MLXModel

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(service.downloadInfo ?? "Loading \(model.rawValue)…")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if let bytes = service.downloadBytesInfo {
                    Text(bytes).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            if let progress = service.downloadProgress, progress > 0 {
                ProgressView(value: progress)
            }
        }
        .tint(model.theme.accent)
        .padding(.horizontal, 24)
    }
}
