//
//  ReadAloudProbeView+Platform.swift
//  german-ai-flashcards
//
//  iOS's (and the Mac's) side of the shared `ReadAloudProbeView`: the device lines of the report,
//  Copy to the pasteboard, and Share (anchored to the button on iPhone/iPad, a ShareLink on the
//  Mac). Android's file of the same name has its own.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension ReadAloudProbeView {
    /// The device and OS lines of the report.
    func probeDevice() -> (device: String, os: String) {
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
        return (device, os)
    }

    /// More about the recognizer, where the platform has it (none on iOS).
    func probeRecognizerLines() -> [String] { [] }

    func copyReport(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    var shareButton: some View {
        ReadAloudProbeShareButton(run: run)
    }
}

/// Share: the report as text plus a .txt file, the sheet anchored to the button (iPhone/iPad);
/// a ShareLink on the Mac.
struct ReadAloudProbeShareButton: View {
    let run: ReadAloudProbeRun
    #if canImport(UIKit)
    @State private var shareAnchor = InkProbeShareAnchor()
    #endif

    var body: some View {
        #if canImport(UIKit)
        Button {
            let day = ISO8601DateFormatter.string(from: run.started, timeZone: .current, formatOptions: [.withFullDate])
            shareAnchor.present(text: ReadAloudProbe.report(run), fileName: "Die Kartei read-aloud probe \(day).txt")
        } label: {
            Label("Teilen · Share", decorativeSystemImage: "square.and.arrow.up")
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .background(InkProbeShareAnchorView(anchor: shareAnchor))
        #else
        ShareLink(item: ReadAloudProbe.report(run), subject: Text("Die Kartei read-aloud probe")) {
            Label("Teilen · Share", decorativeSystemImage: "square.and.arrow.up")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        #endif
    }
}
