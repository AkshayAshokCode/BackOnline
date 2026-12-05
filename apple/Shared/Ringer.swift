import AVFoundation
#if os(iOS)
import AudioToolbox
#endif

/// Plays the alarm. It starts quiet and gets louder, like an alarm clock. On iPhone it plays even on silent.
@MainActor
final class Ringer {
    static private(set) var isPlaying = false

    private var player: AVAudioPlayer?
    private var ramp: Timer?
    private var vibrate: Timer?

    func start() {
        guard let url = Bundle.main.url(forResource: "alarm", withExtension: "wav") else { return }
        #if os(iOS)
        // .playback ignores the silent switch; other audio (music) gets quieter while it rings
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.duckOthers])
        try? session.setActive(true)
        #endif
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.volume = 0.2
        player?.play()
        Self.isPlaying = true

        // Full volume after about 10 seconds
        ramp = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let player = self?.player else { return timer.invalidate() }
                player.volume = min(player.volume + 0.08, 1)
                if player.volume >= 1 { timer.invalidate() }
            }
        }
        #if os(iOS)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        vibrate = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        #endif
    }

    func stop() {
        ramp?.invalidate()
        vibrate?.invalidate()
        player?.stop()
        player = nil
        guard Self.isPlaying else { return }
        Self.isPlaying = false
        #if os(iOS)
        Platform.audioFinished()
        #endif
    }
}
