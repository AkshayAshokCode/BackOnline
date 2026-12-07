import Foundation
import Observation

/// The most recent "internet is back" moment, for the screens to show.
struct BackResult: Codable {
    let at: Date
    let waited: TimeInterval
}

/// Shown after BackOnline could not watch for a while (iPhone app closed, Mac asleep).
enum PauseNotice {
    /// The internet came back while BackOnline could not watch, so there was no alert
    case missed
}

/**
 * "Notify me when it is back": waits for the internet, alerts once, and stops. Same rules as the
 * Android app: it alerts as soon as the internet works, rings for up to [ringSeconds] (or posts one
 * notification), and gives up after 12 hours. The wait survives an app restart.
 */
@MainActor
@Observable
final class AlertController {
    static let timeout: TimeInterval = 12 * 60 * 60
    static let ringSeconds: TimeInterval = 60
    /// "Back online" stays the headline for this long after the alert fired
    static let recentlyBackWindow: TimeInterval = 30 * 60
    static let longOutage: TimeInterval = 60 * 60
    /// Time to lock the phone before the test alarm rings
    static let testDelay: TimeInterval = 10
    static let testRingSeconds: TimeInterval = 20

    private(set) var connection = ConnectionState.checking
    private(set) var armedSince: Date?
    private(set) var isRinging = false
    private(set) var lastBack: BackResult?
    private(set) var backLine = ""
    private(set) var notice: PauseNotice?
    /// "Test the alarm": when the test ring starts
    private(set) var testAt: Date?
    /// The current ring is a test, not the internet coming back
    private(set) var isTestRing = false
    /// Notifications are off for BackOnline, so it cannot alert: shown instead of arming, as on Android
    private(set) var notificationsBlocked = false

    /// Ring (default) or a normal notification
    var ringMode: Bool {
        didSet { defaults.set(ringMode, forKey: Keys.ring) }
    }

    @ObservationIgnored private let monitor = ConnectionMonitor()
    @ObservationIgnored private let ringer = Ringer()
    @ObservationIgnored private let defaults = UserDefaults.standard
    /// Wait for the home connection (Wi-Fi, Ethernet), or for any connection to work
    @ObservationIgnored private var watchHome = true
    @ObservationIgnored private var timeoutTask: Task<Void, Never>?
    @ObservationIgnored private var ringTask: Task<Void, Never>?
    @ObservationIgnored private var testTask: Task<Void, Never>?
    /// Waiting for the permission answer, so a double tap does not arm twice
    @ObservationIgnored private var isArming = false
    /**
     * BackOnline may have missed the moment (the app was closed, the Mac was asleep). The next check
     * decides: still down, keep waiting; already back, tell the user quietly instead of ringing late.
     */
    @ObservationIgnored private var checkAfterPause = false

    private enum Keys {
        static let ring = "ring"
        static let armedAt = "armedAt"
        static let watchHome = "watchHome"
        static let lastBack = "lastBack"
    }

    init() {
        ringMode = defaults.object(forKey: Keys.ring) as? Bool ?? true
        if let data = defaults.data(forKey: Keys.lastBack) {
            lastBack = try? JSONDecoder().decode(BackResult.self, from: data)
        }
        monitor.onChange = { [weak self] in self?.onConnectionChanged($0) }
        Notifier.shared.onStop = { [weak self] in self?.stopRinging() }
        monitor.start()
        Platform.attach(self)
        restoreWait()
    }

    var isArmed: Bool { armedSince != nil }
    var isTesting: Bool { testAt != nil }
    var isOnline: Bool { connection.status == .online }

    var recentlyBack: Bool {
        guard isOnline, let lastBack else { return false }
        return Date().timeIntervalSince(lastBack.at) < Self.recentlyBackWindow
    }

    // MARK: - Actions

    /// Arms only when notifications are allowed: without them the alert could not reach the user.
    func arm() {
        guard !isArmed, !isRinging, !isArming else { return }
        #if DEBUG
        // Tests: `-noPermissionPrompt YES` arms without asking
        if defaults.bool(forKey: "noPermissionPrompt") { return startArmed() }
        #endif
        isArming = true
        Task {
            let allowed = await Notifier.shared.ensurePermission()
            isArming = false
            notificationsBlocked = !allowed
            if allowed { startArmed() }
        }
    }

    /// The user may have allowed notifications in Settings meanwhile.
    func refreshNotificationPermission() {
        guard notificationsBlocked else { return }
        Task {
            if await Notifier.shared.isAllowed() { notificationsBlocked = false }
        }
    }

    private func startArmed() {
        guard !isArmed, !isRinging else { return }
        cancelTest()
        var now = Date()
        #if DEBUG
        // Store screenshots: `-fakeWaitedMinutes 42` shows "Back after 42 minutes"
        now -= defaults.double(forKey: "fakeWaitedMinutes") * 60
        #endif
        armedSince = now
        notice = nil
        // Wi-Fi down while mobile data works: the user wants the home internet back, as on Android
        watchHome = connection.mobileWorks || connection.medium == .wifi || connection.medium == .ethernet
        defaults.set(now.timeIntervalSince1970, forKey: Keys.armedAt)
        defaults.set(watchHome, forKey: Keys.watchHome)
        startWaiting()
    }

    func cancel() {
        finishWaiting()
    }

    /**
     * Rings in [testDelay] seconds, exactly as when the internet comes back, so the user can lock the
     * phone and check they hear it (volume, silent switch, lock screen).
     */
    func testAlarm() {
        guard !isArmed, !isRinging, !isTesting else { return }
        requestPermission()
        testAt = Date().addingTimeInterval(Self.testDelay)
        // Same as a real wait: on iPhone this keeps BackOnline running with the phone locked
        Platform.waitingStarted()
        testTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.testDelay))
            guard !Task.isCancelled, let self else { return }
            self.isTestRing = true
            self.backLine = String(localized: "This is how BackOnline rings when the internet is back.")
            self.startRinging(title: String(localized: "🔔 Test alarm"), body: self.backLine, seconds: Self.testRingSeconds)
            self.endTest()
        }
    }

    func cancelTest() {
        guard isTesting else { return }
        testTask?.cancel()
        endTest()
    }

    private func endTest() {
        testTask = nil
        testAt = nil
        if !isArmed { Platform.waitingEnded() }
    }

    private func requestPermission() {
        #if DEBUG
        // Tests: `-noPermissionPrompt YES` keeps the system prompt from covering the screen
        if !defaults.bool(forKey: "noPermissionPrompt") { Notifier.shared.requestPermission() }
        #else
        Notifier.shared.requestPermission()
        #endif
    }

    func stopRinging() {
        if isRinging { finishRinging(userSawIt: true) }
    }

    /// The iPhone app opened, or the Mac woke from sleep.
    func resumed(stopRing: Bool) {
        if stopRing { stopRinging() }
        // Only if BackOnline could not watch meanwhile (iPhone frozen, Mac asleep): then it may have
        // missed the moment, and must not ring late
        if isArmed && !Platform.watchedWhileAway {
            checkAfterPause = true
            Platform.waitingStarted()
        }
        Notifier.shared.removeClosedWarning()
        refreshNotificationPermission()
        monitor.refresh()
    }

    // MARK: - Waiting

    private func restoreWait() {
        let at = defaults.double(forKey: Keys.armedAt)
        guard at > 0 else { return }
        let since = Date(timeIntervalSince1970: at)
        guard Date().timeIntervalSince(since) < Self.timeout else {
            defaults.removeObject(forKey: Keys.armedAt)
            return
        }
        watchHome = defaults.bool(forKey: Keys.watchHome)
        armedSince = since
        checkAfterPause = true
        startWaiting()
    }

    private func startWaiting() {
        guard let armedSince else { return }
        monitor.waiting = true
        Platform.waitingStarted()
        timeoutTask?.cancel()
        let remaining = Self.timeout - Date().timeIntervalSince(armedSince)
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(remaining, 0)))
            guard !Task.isCancelled, let self else { return }
            Notifier.shared.postTimedOut(hours: Int(Self.timeout / 3600))
            self.finishWaiting()
        }
        monitor.refresh()
    }

    private func finishWaiting() {
        timeoutTask?.cancel()
        timeoutTask = nil
        armedSince = nil
        checkAfterPause = false
        defaults.removeObject(forKey: Keys.armedAt)
        monitor.waiting = false
        Platform.waitingEnded()
    }

    #if DEBUG
    private static var didAutoArm = false
    #endif

    private func onConnectionChanged(_ state: ConnectionState) {
        connection = state
        #if DEBUG
        // Testing: `-autoArm YES` arms on the first offline result
        if defaults.bool(forKey: "autoArm") && !Self.didAutoArm && !isArmed && !isRinging && state.status != .online && state.status != .checking {
            Self.didAutoArm = true
            arm()
        }
        // Testing: `-autoTest YES` starts "Test the alarm" on the first result
        if defaults.bool(forKey: "autoTest") && !Self.didAutoArm && state.status != .checking {
            Self.didAutoArm = true
            testAlarm()
        }
        #endif
        // A wait is decided only by a real answer, so "may have missed it" survives until then
        guard let since = armedSince, state.status != .checking else { return }
        let back = state.status == .online || (!watchHome && state.mobileWorks)
        let afterPause = checkAfterPause
        checkAfterPause = false

        guard back else { return }

        let result = BackResult(at: Date(), waited: Date().timeIntervalSince(since))
        lastBack = result
        defaults.set(try? JSONEncoder().encode(result), forKey: Keys.lastBack)
        backLine = Copy.backLines.randomElement() ?? ""

        if afterPause {
            // It came back while BackOnline could not watch: tell the user quietly, never ring late
            finishWaiting()
            notice = .missed
            return
        }
        if ringMode {
            // Ring before the wait ends: on iPhone the audio session must stay open in between
            startRinging(title: String(localized: "✓ The internet is back!"),
                         body: "\(Copy.backAfter(result.waited)). \(backLine)", seconds: Self.ringSeconds)
            finishWaiting()
        } else {
            finishWaiting()
            Notifier.shared.postBack(waited: Copy.backAfter(result.waited), line: backLine)
        }
    }

    // MARK: - Ringing

    private func startRinging(title: String, body: String, seconds: TimeInterval) {
        isRinging = true
        ringer.start()
        Notifier.shared.postRinging(title: title, body: body)
        Platform.ringStarted(self)
        ringTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            // Nobody stopped it: the user may have missed it, so the notification stays as a record
            self?.finishRinging(userSawIt: false)
        }
    }

    private func finishRinging(userSawIt: Bool) {
        ringTask?.cancel()
        ringTask = nil
        ringer.stop()
        isRinging = false
        Platform.ringEnded()
        // A missed test leaves nothing behind; a missed real alert stays as a record
        if userSawIt || isTestRing { Notifier.shared.removeRinging() }
        isTestRing = false
    }
}
