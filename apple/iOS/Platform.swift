import AVFoundation
import UIKit

/**
 * iPhone side of waiting and ringing.
 *
 * iOS freezes an app a few seconds after it leaves the screen, and has no foreground service like
 * Android. So there are two builds:
 * - App Store build: watches while BackOnline is open on the screen, and keeps the screen on.
 * - Personal build (PERSONAL flag, installed from Xcode, never submitted): keeps a silent audio
 *   session open so iOS lets it run while the phone is locked.
 */
@MainActor
enum Platform {
    #if PERSONAL
    static let closedMeansPaused = false
    #else
    static let closedMeansPaused = true
    #endif

    static let missedText = String(localized: "BackOnline was closed, so it could not alert you. The internet is back now.")

    static func attach(_ controller: AlertController) {}

    static func waitingStarted() {
        #if PERSONAL
        KeepAlive.shared.start()
        #else
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
    }

    static func waitingEnded() {
        #if PERSONAL
        KeepAlive.shared.stop()
        #endif
        if !Ringer.isPlaying { UIApplication.shared.isIdleTimerDisabled = false }
    }

    static func ringStarted(_ controller: AlertController) {
        UIApplication.shared.isIdleTimerDisabled = true
    }

    static func ringEnded() {
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// The alarm stopped: release the audio session unless the silent keep-alive still needs it
    static func audioFinished() {
        if !KeepAlive.shared.isRunning {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

/// Personal build only: plays silence in a loop so iOS keeps BackOnline running while the phone is locked.
@MainActor
final class KeepAlive {
    static let shared = KeepAlive()

    private(set) var isRunning = false
    private var player: AVAudioPlayer?
    private var observer: NSObjectProtocol?

    func start() {
        guard !isRunning, let url = Bundle.main.url(forResource: "silence", withExtension: "wav") else { return }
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

    private func resume() {
        guard isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        player?.play()
    }
}
