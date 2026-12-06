import SwiftUI
#if !os(Android)
import SwiftData
#endif

/// Opt-in "come back and practice" reminders. A master switch (off by default) plus an escalating
/// ladder of inactivity checkpoints — each enabled one fires a single local notification measured
/// from the learner's last practice, and practicing resets the whole ladder. The gaps grow, so the
/// reminders get less frequent the longer someone's been away rather than nagging every day.
///
/// Both apps compile this file: the settings come through `ReminderHost` and the rules are in
/// PracticeReminderPlan.swift. Asking for permission, reading it, opening the system settings and
/// rescheduling are per platform (`ReminderSettingsView+Platform.swift` on each side).
struct ReminderSettingsView: View {
    /// iOS: `MLXModelManager`; Android: `LearnerSettings`.
    var modelManager: any ReminderHost
    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @Environment(\.openURL) var openURL

    /// Notifications were explicitly turned off for the app — scheduling silently no-ops, so we say so.
    @State var systemNotificationsDenied = false

    var body: some View {
        Form {
            Section {
                Toggle("Practice reminders", isOn: Binding(
                    get: { modelManager.practiceRemindersEnabled },
                    set: { modelManager.practiceRemindersEnabled = $0 }
                ))
            } footer: {
                Text("A gentle nudge to keep your German going. Off by default, and every reminder resets the moment you practice.")
                    .font(.caption2)
            }
            .themedListRow()

            if modelManager.practiceRemindersEnabled {
                if systemNotificationsDenied {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Notifications are turned off for this app")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text(Self.notificationsOffHint)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .accessibilityHidden(true)
                        }
                        Button {
                            openNotificationSettings()
                        } label: {
                            Label("Open Settings", decorativeSystemImage: "arrow.up.right.square")
                        }
                    }
                    .themedListRow()
                }

                Section {
                    ForEach(ReminderCheckpoint.allCases) { checkpoint in
                        Toggle(checkpoint.title, isOn: checkpointBinding(checkpoint))
                    }
                } header: {
                    Text("Remind me if I haven't practiced in…").themedSectionHeader()
                } footer: {
                    Text(checkpointsFooter)
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Practice Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refreshAuthorizationState() }
        // Any change to the switch or the checkpoint set re-derives the scheduled ladder.
        .onChange(of: modelManager.practiceRemindersEnabled) { _, enabled in
            Task {
                if enabled { await requestAuthorizationIfNeeded() }
                await refreshAuthorizationState()
                await refreshReminders()
            }
        }
        .onChange(of: modelManager.practiceReminderCheckpointsRaw) { _, _ in
            Task { await refreshReminders() }
        }
    }

    /// A per-checkpoint on/off binding backed by the manager's checkpoint set.
    private func checkpointBinding(_ checkpoint: ReminderCheckpoint) -> Binding<Bool> {
        Binding(
            get: { modelManager.practiceReminderCheckpoints.contains(checkpoint) },
            set: { isOn in
                var set = modelManager.practiceReminderCheckpoints
                if isOn { set.insert(checkpoint) } else { set.remove(checkpoint) }
                modelManager.practiceReminderCheckpoints = set
            }
        )
    }

    private var checkpointsFooter: String {
        guard !modelManager.practiceReminderCheckpoints.isEmpty else {
            return "Pick at least one interval so there's something to remind you about."
        }
        return "Each interval sends one reminder, timed from your last practice. Turn on several for a gentle escalating nudge that spaces out the longer you're away."
    }
}
