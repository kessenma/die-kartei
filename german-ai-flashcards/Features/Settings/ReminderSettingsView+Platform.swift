//
//  ReminderSettingsView+Platform.swift
//  german-ai-flashcards
//
//  iOS's parts of Settings ▸ Reminders: local-notification permission, the Settings app, and
//  rescheduling through `PracticeReminderService`. The Android app has its own file of the same
//  name (notification permission, Android's notification settings, its reminder jobs).
//

import SwiftUI
import UserNotifications

extension ReminderSettingsView {
    static var notificationsOffHint: String {
        "Reminders can't be delivered until you allow notifications in \(ThisDevice.isMac ? "System Settings ▸ Notifications" : "iOS Settings")."
    }

    func openNotificationSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }

    func requestAuthorizationIfNeeded() async {
        await LocalNotificationService.requestAuthorizationIfNeeded()
    }

    @MainActor
    func refreshAuthorizationState() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        systemNotificationsDenied = settings.authorizationStatus == .denied
    }

    func refreshReminders() async {
        await PracticeReminderService.refresh(context: modelContext, modelManager: modelManager)
    }
}
