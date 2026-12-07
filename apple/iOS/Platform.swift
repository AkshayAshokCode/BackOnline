import AVFoundation
import UIKit

/**
 * iPhone side of waiting and ringing.
 *
 * iOS freezes an app a few seconds after it leaves the screen, and has no foreground service like
 * Android. While BackOnline waits, it keeps an audio session open (background mode "audio") with a
 * silent loop, so iOS lets it keep checking with the phone locked, ready to play the alarm. The loop
 * mixes with other audio, so music keeps playing.
 */
@MainActor
enum Platform {
    static let missedText = String(localized: "BackOnline was closed, so it could not alert you. The internet is back now.")

    private static var terminateObserver: NSObjectProtocol?

    static func attach(_ controller: AlertController) {
        // Swiped away in the app switcher: iOS ends the app, so the wait stops until it is opened again
        terminateObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak controller] _ in
            MainActor.assumeIsolated {
                if controller?.isArmed == true { Notifier.shared.postClosedWarning() }
            }
        }
    }

    /// False when iOS froze BackOnline while it was away (the audio stopped), so it may have missed the moment.
    static var watchedWhileAway: Bool { KeepAlive.shared.isPlaying }

    static func waitingStarted() {
        KeepAlive.shared.start()
    }

    static func waitingEnded() {
        KeepAlive.shared.stop()
    }

    static func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    static func ringStarted(_ controller: AlertController) {
        UIApplication.shared.isIdleTimerDisabled = true
    }

    static func ringEnded() {
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// The alarm stopped: release the audio session unless the wait still needs it
    static func audioFinished() {
        if !KeepAlive.shared.isRunning {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

/// Plays silence in a loop while BackOnline waits, so iOS keeps it running with the phone locked.
@MainActor
final class KeepAlive {
    static let shared = KeepAlive()

    private(set) var isRunning = false
    private var player: AVAudioPlayer?
    private var observer: NSObjectProtocol?

    var isPlaying: Bool { player?.isPlaying == true }

    func start() {
        guard let url = Bundle.main.url(forResource: "silence", withExtension: "wav") else { return }
        guard !isRunning else { return resume() }
        isRunning = true
        let session = AVAudioSession.sharedInstance()
        // Mixes with other audio, so the user's music keeps playing
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.play()

        // A phone call takes the audio session: start again when it ends, or iOS freezes BackOnline
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: session, queue: .main
        ) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.ended.rawValue else { return }
            MainActor.assumeIsolated { KeepAlive.shared.resume() }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        player?.stop()
        player = nil
        if !Ringer.isPlaying {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Plays again after an interruption, or when the app opens and the loop had stopped.
    func resume() {
        guard isRunning, !isPlaying else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        player?.play()
    }
}
