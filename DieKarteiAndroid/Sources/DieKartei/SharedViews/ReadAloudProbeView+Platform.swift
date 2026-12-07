// Android's side of the shared `ReadAloudProbeView` (Settings ▸ Developer ▸ Vorlese-Probe, iOS's
// file, linked): the device lines of the report (with the way the recognizer was reached, see
// ReadAloudStepView+Platform.swift), Copy to the clipboard, Share as text.

@testable import DieKarteiCore
import Foundation
import SwiftUI

extension ReadAloudProbeView {
    func probeDevice() -> (device: String, os: String) {
        (DeviceInfo.deviceModel, DeviceInfo.osVersion)
    }

    /// How this phone reached the recognizer: Android records the reading, then recognises the file.
    func probeRecognizerLines() -> [String] {
        var lines = ["Route: \(recognizer.lastRoute ?? "not used yet") (recorded to a WAV, then recognised)"]
        if recognizer.lastWaitSeconds > 0 {
            lines.append("Last result: \(String(format: "%.1f", recognizer.lastWaitSeconds)) s after Stopp, for \(String(format: "%.1f", recognizer.lastAudioSeconds)) s of audio")
        }
        return lines
    }

    func copyReport(_ text: String) {
        UIPasteboard.general.string = text
    }

    var shareButton: some View {
        ShareLink(item: ReadAloudProbe.report(run)) {
            Label("Teilen · Share", decorativeSystemImage: "square.and.arrow.up")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
    }
}
