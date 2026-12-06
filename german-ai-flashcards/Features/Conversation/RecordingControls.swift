//
//  RecordingControls.swift
//  german-ai-flashcards
//
//  The controls under a running recording (a comma, a full stop, a question mark, Restart), and
//  the press-down spring the conversation's round controls share. Moved out of
//  ConversationView.swift; used by the conversation, Sag es, and Nacherzählen.
//
//  Shared with Android (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).
//

import SwiftUI

/// Controls shown while recording: insert end punctuation, or scrap the turn and retry.
struct RecordingControls: View {
    let onPeriod: () -> Void
    let onQuestion: () -> Void
    let onComma: () -> Void
    let onRestart: () -> Void

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            PunctuationButton(symbol: ",", action: onComma)
                .staggeredIn(0)
            PunctuationButton(symbol: ".", action: onPeriod)
                .staggeredIn(1)
            PunctuationButton(symbol: "?", action: onQuestion)
                .staggeredIn(2)
            Button(action: onRestart) {
                Label("Restart", decorativeSystemImage: "arrow.counterclockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(ThemeSystemColor.secondaryBackground, in: appTheme.pillShape)
            }
            .buttonStyle(SpringPressStyle())
            .staggeredIn(3)
        }
    }
}

/// Pops a control in with a small springy scale, delayed by its position — used so the recording
/// controls ripple into place left-to-right instead of appearing as one block. Under Reduce
/// Motion the content just shows immediately.
struct StaggeredIn: ViewModifier {
    let index: Int

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.7)
            .onAppear {
                guard !reduceMotion else { shown = true; return }
                withAnimation(.spring(response: 0.32, dampingFraction: 0.65).delay(Double(index) * 0.05)) {
                    shown = true
                }
            }
            .onDisappear { shown = false }
    }
}

extension View {
    func staggeredIn(_ index: Int) -> some View { modifier(StaggeredIn(index: index)) }
}

struct PunctuationButton: View {
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(symbol)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .background(ThemeSystemColor.secondaryBackground, in: Circle())
        }
        .buttonStyle(SpringPressStyle())
        .accessibilityLabel(accessibilityName)
    }

    private var accessibilityName: String {
        switch symbol {
        case "?": "Add question mark"
        case ",": "Add comma"
        default:  "Add period"
        }
    }
}

/// A gentle press-down spring shared by the round controls, so taps feel tactile without any
/// added chrome.
struct SpringPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: configuration.isPressed)
    }
}
