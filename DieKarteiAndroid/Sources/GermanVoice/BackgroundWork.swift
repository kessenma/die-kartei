#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PersistableBundle
import android.os.PowerManager
#endif

/// Keeps the app's own work running when the learner leaves the app or the screen locks: the
/// Android side of iOS's background URLSession and continued-processing tasks
/// (docs/android-parity/platform-capabilities.md). The work itself stays in Swift and in this
/// process; this only tells Android that it's wanted, and shows it in a notification.
///
/// - A **transfer** (a model download the learner started): a user-initiated data transfer job
///   on Android 14+, a `dataSync` foreground service below that.
/// - **Tutor work** (a story or a batch the learner started): a `specialUse` foreground service
///   that holds a partial wake lock, so the model keeps running with the screen off.
///
/// Call `begin…` while the app is on screen (Android only allows it then), `update…` as the work
/// goes, and `end…` exactly once. Main thread only.
public final class BackgroundWork {
    public static let shared = BackgroundWork()

    public static let downloadsChannel = "downloads"
    public static let tutorChannel = "tutor"
    public static let remindersChannel = "reminders"
    public static let noticesChannel = "notices"

    #if SKIP
    /// id → what's running for it.
    var sessions: [String: WorkSession] = [:]
    var nextJobID = 7100
    var channelsMade = false
    #endif

    public init() {
    }

    /// The permission to ask for before the first notification, or nil when none is needed
    /// (Android 12 and older, or already granted). Ask it when a feature needs it, never at launch.
    public var notificationPermission: String? {
        #if SKIP
        guard Build.VERSION.SDK_INT >= 33 else { return nil }
        let context = ProcessInfo.processInfo.androidContext
        if context.checkSelfPermission("android.permission.POST_NOTIFICATIONS") == PackageManager.PERMISSION_GRANTED {
            return nil
        }
        return "android.permission.POST_NOTIFICATIONS"
        #else
        return nil
        #endif
    }

    /// Whether the system took a user-initiated job for transfers (Android 14+), rather than the
    /// foreground-service fallback.
    public var usesTransferJobs: Bool {
        #if SKIP
        return Build.VERSION.SDK_INT >= 34 && !forceServiceFallback
        #else
        return false
        #endif
    }

    /// Testing only: run transfers through the pre-Android-14 foreground service on any phone.
    public var forceServiceFallback = false

    /// Ids of the work Android is holding for us right now.
    public var activeIDs: [String] {
        #if SKIP
        return Array(sessions.keys)
        #else
        return []
        #endif
    }

    // MARK: - Transfers

    /// Start holding a transfer the learner started (`bytes`: the expected size, 0 if unknown).
    /// False when Android refused it; the work can still run, but only while the app is open.
    public func beginTransfer(_ id: String, title: String, bytes: Int64) -> Bool {
        #if SKIP
        guard sessions[id] == nil else { return true }
        makeChannels()
        let context = ProcessInfo.processInfo.androidContext
        let session = WorkSession(id: id, title: title, kind: WorkKind.transfer)
        session.total = bytes
        if usesTransferJobs {
            nextJobID += 1
            session.jobID = nextJobID
            let extras = PersistableBundle()
            extras.putString("id", id)
            let builder = JobInfo.Builder(session.jobID, ComponentName(context, java.lang.Class.forName("german.voice.TransferJob")))
            builder.setUserInitiated(true)
            builder.setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            builder.setEstimatedNetworkBytes(bytes > Int64(0) ? bytes : Int64(-1), Int64(0))   // -1: NETWORK_BYTES_UNKNOWN
            builder.setExtras(extras)
            let scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as! JobScheduler
            do {
                guard scheduler.schedule(builder.build()) == JobScheduler.RESULT_SUCCESS else { return false }
            } catch {
                return false   // not visible right now, or the permission is missing
            }
            sessions[id] = session
            return true
        }
        sessions[id] = session
        return startService(session, serviceClass: "german.voice.TransferService")
        #else
        return false
        #endif
    }

    /// Progress for the notification (and, for a job, the system's transfer accounting).
    public func updateTransfer(_ id: String, done: Int64, total: Int64) {
        #if SKIP
        guard let session = sessions[id] else { return }
        let percent = total > Int64(0) ? Int(done * Int64(100) / total) : -1
        guard percent != session.percent else { return }   // at most once per percent
        session.done = done
        session.total = total
        session.percent = percent
        refresh(session)
        if let job = session.job, let params = session.params, Build.VERSION.SDK_INT >= 34 {
            job.updateTransferredNetworkBytes(params, done, Int64(0))
        }
        #endif
    }

    /// The transfer is over (finished, failed or cancelled): Android can let go.
    public func endTransfer(_ id: String) {
        #if SKIP
        end(id)
        #endif
    }

    // MARK: - Tutor work

    /// Start holding tutor work the learner started (a story, a batch): a foreground service with
    /// a notification and a partial wake lock. False when Android refused it.
    public func beginTutorWork(_ id: String, title: String) -> Bool {
        #if SKIP
        guard sessions[id] == nil else { return true }
        makeChannels()
        let session = WorkSession(id: id, title: title, kind: WorkKind.tutor)
        sessions[id] = session
        return startService(session, serviceClass: "german.voice.TutorWorkService")
        #else
        return false
        #endif
    }

    /// A line under the title ("Schreibe Absatz 2 von 4").
    public func updateTutorWork(_ id: String, text: String) {
        #if SKIP
        guard let session = sessions[id], session.detail != text else { return }
        session.detail = text
        refresh(session)
        #endif
    }

    public func endTutorWork(_ id: String) {
        #if SKIP
        end(id)
        #endif
    }

    // MARK: - Reminders

    /// Job (and notification) ids for the practice reminders: `reminderBase + slot`.
    public static let reminderBase = 7300
    public static let noticeBase = 7400

    /// Posts a practice reminder after `delayMillis` (iOS: a pending local notification). An
    /// ordinary job with a minimum latency, so Android picks the moment (no exact alarm; a few
    /// minutes late is fine) and it survives a restart of the phone (`setPersisted`). One per
    /// `slot`: scheduling a slot again replaces it. If the job runs outside `earliestHour..<latestHour`
    /// (the phone held it back overnight), it moves itself to the next morning instead of buzzing.
    public func scheduleReminder(_ slot: Int, title: String, body: String, delayMillis: Int64,
                                 earliestHour: Int, latestHour: Int) -> Bool {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        let extras = PersistableBundle()
        extras.putInt("slot", slot)
        extras.putString("title", title)
        extras.putString("body", body)
        extras.putInt("earliest", earliestHour)
        extras.putInt("latest", latestHour)
        let builder = JobInfo.Builder(BackgroundWork.reminderBase + slot, ComponentName(context, java.lang.Class.forName("german.voice.ReminderJob")))
        builder.setMinimumLatency(delayMillis > Int64(0) ? delayMillis : Int64(0))
        builder.setPersisted(true)
        builder.setExtras(extras)
        let scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as! JobScheduler
        do {
            return scheduler.schedule(builder.build()) == JobScheduler.RESULT_SUCCESS
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    /// Posts a one-off notice now (iOS: `LocalNotificationService.post`), e.g. „Your story is
    /// ready“. `slot` keeps one notice per kind (posting a slot again replaces it). Silent while the
    /// app is in front, as iOS delivers it then (into the shade, no banner); without the
    /// permission it does nothing. Tapping it opens the app.
    public func postNotice(_ slot: Int, title: String, body: String) {
        #if SKIP
        makeChannels()
        let context = ProcessInfo.processInfo.androidContext
        let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
        guard manager.areNotificationsEnabled() else { return }
        let state = android.app.ActivityManager.RunningAppProcessInfo()
        android.app.ActivityManager.getMyMemoryState(state)
        let inFront = state.importance <= android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
        // In front: the quiet channel, so it lands in the shade without a sound or banner.
        let builder = Notification.Builder(context, inFront ? BackgroundWork.tutorChannel : BackgroundWork.noticesChannel)
        builder.setSmallIcon(android.R.drawable.ic_dialog_info)
        builder.setContentTitle(title)
        builder.setContentText(body)
        builder.setStyle(Notification.BigTextStyle().bigText(body))
        builder.setAutoCancel(true)
        if let launch = context.packageManager.getLaunchIntentForPackage(context.packageName) {
            builder.setContentIntent(PendingIntent.getActivity(context, BackgroundWork.noticeBase + slot, launch, PendingIntent.FLAG_IMMUTABLE))
        }
        manager.notify(BackgroundWork.noticeBase + slot, builder.build())
        #endif
    }

    /// Drops a slot's pending reminder (unknown slots are ignored).
    public func cancelReminder(_ slot: Int) {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        let scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as! JobScheduler
        scheduler.cancel(BackgroundWork.reminderBase + slot)
        #endif
    }

    /// Whether a slot has a reminder waiting (for the debug check and tests).
    public func hasPendingReminder(_ slot: Int) -> Bool {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        let scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as! JobScheduler
        return scheduler.getPendingJob(BackgroundWork.reminderBase + slot) != nil
        #else
        return false
        #endif
    }

    /// Whether a reminder would show: the app's notifications and the Reminders channel are on
    /// (on Android 13+ that needs the permission too).
    public var remindersCanNotify: Bool {
        #if SKIP
        makeChannels()
        let context = ProcessInfo.processInfo.androidContext
        let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
        guard manager.areNotificationsEnabled() else { return false }
        if let channel = manager.getNotificationChannel(BackgroundWork.remindersChannel) {
            return channel.importance != NotificationManager.IMPORTANCE_NONE
        }
        return true
        #else
        return false
        #endif
    }

    /// Opens Android's notification settings for this app. False if no screen took it.
    public func openNotificationSettings() -> Bool {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        let intent = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
        intent.putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, context.packageName)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        do {
            context.startActivity(intent)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    #if SKIP
    // MARK: - Android plumbing

    func makeChannels() {
        guard !channelsMade else { return }
        channelsMade = true
        let context = ProcessInfo.processInfo.androidContext
        let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
        manager.createNotificationChannel(NotificationChannel(BackgroundWork.downloadsChannel, "Downloads", NotificationManager.IMPORTANCE_LOW))
        manager.createNotificationChannel(NotificationChannel(BackgroundWork.tutorChannel, "Tutor at work", NotificationManager.IMPORTANCE_LOW))
        manager.createNotificationChannel(NotificationChannel(BackgroundWork.remindersChannel, "Reminders", NotificationManager.IMPORTANCE_DEFAULT))
        manager.createNotificationChannel(NotificationChannel(BackgroundWork.noticesChannel, "Finished work", NotificationManager.IMPORTANCE_DEFAULT))
    }

    func startService(_ session: WorkSession, serviceClass: String) -> Bool {
        let context = ProcessInfo.processInfo.androidContext
        let intent = Intent(context, java.lang.Class.forName(serviceClass))
        intent.putExtra("id", session.id)
        do {
            context.startForegroundService(intent)
            return true
        } catch {
            sessions[session.id] = nil   // ForegroundServiceStartNotAllowedException and friends
            return false
        }
    }

    func notification(_ session: WorkSession) -> Notification {
        let context = ProcessInfo.processInfo.androidContext
        let channel = session.kind == WorkKind.transfer ? BackgroundWork.downloadsChannel : BackgroundWork.tutorChannel
        let builder = Notification.Builder(context, channel)
        builder.setSmallIcon(session.kind == WorkKind.transfer ? android.R.drawable.stat_sys_download : android.R.drawable.ic_popup_sync)
        builder.setContentTitle(session.title)
        builder.setOngoing(true)
        builder.setOnlyAlertOnce(true)
        if session.kind == WorkKind.transfer {
            if session.percent >= 0 {
                builder.setProgress(100, session.percent, false)
                builder.setContentText("\(session.percent) %")
            } else {
                builder.setProgress(0, 0, true)
            }
        } else if !session.detail.isEmpty {
            builder.setContentText(session.detail)
        }
        if let launch = context.packageManager.getLaunchIntentForPackage(context.packageName) {
            builder.setContentIntent(PendingIntent.getActivity(context, 0, launch, PendingIntent.FLAG_IMMUTABLE))
        }
        return builder.build()
    }

    func refresh(_ session: WorkSession) {
        let note = notification(session)
        if let job = session.job, let params = session.params {
            job.setNotification(params, session.notificationID, note, JobService.JOB_END_NOTIFICATION_POLICY_REMOVE)
        } else if session.service != nil {
            let context = ProcessInfo.processInfo.androidContext
            let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
            manager.notify(session.notificationID, note)
        }
    }

    func end(_ id: String) {
        guard let session = sessions[id] else { return }
        sessions[id] = nil
        if let job = session.job, let params = session.params {
            job.jobFinished(params, false)
        } else if session.jobID != 0 {
            let context = ProcessInfo.processInfo.androidContext
            let scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as! JobScheduler
            scheduler.cancel(session.jobID)   // scheduled, never started
        }
        if let service = session.service {
            service.release(session)
        }
    }

    /// TransferJob.onStartJob: true when the job belongs to a live session.
    func jobStarted(_ job: JobService, params: JobParameters) -> Bool {
        guard let id = params.extras.getString("id"), let session = sessions[id] else { return false }
        session.job = job
        session.params = params
        refresh(session)   // a user-initiated job must post its notification right away
        return true
    }

    /// TransferJob.onStopJob: Android ended it early (most often: the network went away). True
    /// asks Android to run it again when the network is back. Without that the app, locked and
    /// in the background, gets no network even after the connection returns, and the Swift side's
    /// own retries can't get through until the learner opens it. (A job can't be scheduled anew
    /// from the background; a rescheduled one runs.)
    func jobStopped(_ params: JobParameters) -> Bool {
        guard let id = params.extras.getString("id"), let session = sessions[id] else { return false }
        session.job = nil
        session.params = nil
        return true
    }

    /// ReminderJob.onStartJob: post the reminder, or move it to the next morning when the phone
    /// ran the job outside the day window.
    func reminderDue(_ extras: PersistableBundle) {
        let slot = extras.getInt("slot")
        let title = extras.getString("title") ?? ""
        let body = extras.getString("body") ?? ""
        let earliest = extras.getInt("earliest")
        let latest = extras.getInt("latest")
        let now = java.util.Calendar.getInstance()
        let hour = now.get(java.util.Calendar.HOUR_OF_DAY)
        if earliest < latest && (hour < earliest || hour >= latest) {
            let next = java.util.Calendar.getInstance()
            if hour >= latest {
                next.add(java.util.Calendar.DAY_OF_MONTH, 1)
            }
            next.set(java.util.Calendar.HOUR_OF_DAY, earliest)
            next.set(java.util.Calendar.MINUTE, 0)
            next.set(java.util.Calendar.SECOND, 0)
            _ = scheduleReminder(slot, title: title, body: body, delayMillis: next.timeInMillis - now.timeInMillis,
                                 earliestHour: earliest, latestHour: latest)
            return
        }
        makeChannels()
        let context = ProcessInfo.processInfo.androidContext
        let builder = Notification.Builder(context, BackgroundWork.remindersChannel)
        builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
        builder.setContentTitle(title)
        builder.setContentText(body)
        builder.setStyle(Notification.BigTextStyle().bigText(body))
        builder.setAutoCancel(true)
        if let launch = context.packageManager.getLaunchIntentForPackage(context.packageName) {
            builder.setContentIntent(PendingIntent.getActivity(context, BackgroundWork.reminderBase + slot, launch, PendingIntent.FLAG_IMMUTABLE))
        }
        let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
        manager.notify(BackgroundWork.reminderBase + slot, builder.build())
    }

    /// WorkService.onStartCommand: the service's first notification has to be posted now.
    func serviceStarted(_ service: WorkService, id: String?) -> Bool {
        guard let id = id, let session = sessions[id] else { return false }
        session.service = service
        service.hold(session, note: notification(session))
        return true
    }
    #endif
}

#if SKIP
enum WorkKind {
    case transfer
    case tutor
}

final class WorkSession {
    let id: String
    let title: String
    let kind: WorkKind
    var detail = ""
    var done: Int64 = Int64(0)
    var total: Int64 = Int64(0)
    var percent = -2
    var jobID = 0
    var job: JobService? = nil
    var params: JobParameters? = nil
    var service: WorkService? = nil
    let notificationID: Int

    static var counter = 7200

    init(id: String, title: String, kind: WorkKind) {
        self.id = id
        self.title = title
        self.kind = kind
        WorkSession.counter += 1
        self.notificationID = WorkSession.counter
    }
}

/// The user-initiated data transfer job (Android 14+). Declared in AndroidManifest.xml with
/// `BIND_JOB_SERVICE`; runs while a `BackgroundWork` transfer is open.
final class TransferJob: JobService {
    override init() {
        super.init()
    }

    override func onStartJob(params: JobParameters?) -> Bool {
        guard let params = params else { return false }
        return BackgroundWork.shared.jobStarted(self, params: params)
    }

    override func onStopJob(params: JobParameters?) -> Bool {
        guard let params = params else { return false }
        return BackgroundWork.shared.jobStopped(params)
    }
}

/// A practice reminder coming due (`BackgroundWork.scheduleReminder`). Declared in
/// AndroidManifest.xml with `BIND_JOB_SERVICE`; posts and finishes at once.
final class ReminderJob: JobService {
    override init() {
        super.init()
    }

    override func onStartJob(params: JobParameters?) -> Bool {
        guard let params = params else { return false }
        BackgroundWork.shared.reminderDue(params.extras)
        return false
    }

    override func onStopJob(params: JobParameters?) -> Bool {
        return false
    }
}

/// A foreground service for `BackgroundWork`: one per kind (`TransferService` for the
/// pre-Android-14 transfer fallback, `TutorWorkService` for tutor work). It stays in the
/// foreground while any of its sessions is open, with a partial wake lock.
class WorkService: Service {
    var held: [String] = []
    var wakeLock: PowerManager.WakeLock? = nil

    override init() {
        super.init()
    }

    func foregroundType() -> Int { return 0 }

    override func onBind(intent: Intent?) -> IBinder? { return nil }

    override func onStartCommand(intent: Intent?, flags: Int, startId: Int) -> Int {
        if !BackgroundWork.shared.serviceStarted(self, id: intent?.getStringExtra("id")) {
            // Restarted with nothing to hold (the process came back without its session).
            if held.isEmpty { stopSelf() }
        }
        return Service.START_NOT_STICKY
    }

    func hold(_ session: WorkSession, note: Notification) {
        if Build.VERSION.SDK_INT >= 29 {
            startForeground(session.notificationID, note, foregroundType())
        } else {
            startForeground(session.notificationID, note)
        }
        held.append(session.id)
        if wakeLock == nil {
            let power = getSystemService(Context.POWER_SERVICE) as! PowerManager
            let lock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "diekartei:work")
            lock.acquire(Int64(6 * 60 * 60 * 1000))   // a ceiling; released when the work ends
            wakeLock = lock
        }
    }

    func release(_ session: WorkSession) {
        held.removeAll { $0 == session.id }
        let context = ProcessInfo.processInfo.androidContext
        let manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as! NotificationManager
        manager.cancel(session.notificationID)
        guard held.isEmpty else { return }
        if let lock = wakeLock, lock.isHeld { lock.release() }
        wakeLock = nil
        stopForeground(Service.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override func onDestroy() {
        if let lock = wakeLock, lock.isHeld { lock.release() }
        wakeLock = nil
        super.onDestroy()
    }
}

final class TransferService: WorkService {
    override func foregroundType() -> Int { return ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC }
}

final class TutorWorkService: WorkService {
    override func foregroundType() -> Int {
        return Build.VERSION.SDK_INT >= 34 ? ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE : ServiceInfo.FOREGROUND_SERVICE_TYPE_MANIFEST
    }
}
#endif
#endif
