@testable import DieKarteiCore
import GermanVoice
import SwiftUI

// Android's parts of Settings ▸ Reminders (iOS has its own file of this name): the notification
// permission (asked when reminders go on), Android's notification settings for the app, and the
// reminder jobs (`PracticeReminders`).

extension ReminderSettingsView {
    static let notificationsOffHint = "Reminders can't be delivered until you allow notifications for Die Kartei in the system settings."

    func openNotificationSettings() {
        _ = BackgroundWork.shared.openNotificationSettings()
    }

    func requestAuthorizationIfNeeded() async {
        guard let permission = BackgroundWork.shared.notificationPermission else { return }
        #if os(Android)
        _ = await UIApplication.shared.requestPermission(permission)
        #endif
    }

    @MainActor
    func refreshAuthorizationState() async {
        systemNotificationsDenied = !BackgroundWork.shared.remindersCanNotify
    }

    @MainActor
    func refreshReminders() async {
        PracticeReminders.refresh()
    }
}
