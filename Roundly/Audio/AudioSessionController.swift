import AVFoundation
import os

/// Manages the shared `AVAudioSession` for the voice cues.
///
/// The session stays active for as long as a workout runs: together with the
/// `audio` background mode that keeps the timer going on a locked phone. It
/// mixes with other audio, so music plays at full volume and is only lowered
/// around a cue.
///
/// Session calls can block for half a second, so they run on a serial queue,
/// which also keeps them in order.
@MainActor
final class AudioSessionController {
    private nonisolated static let log = Logger(subsystem: "be.pivot-studio.roundly",
                                                category: "AudioSession")
    private let queue = DispatchQueue(label: "be.pivot-studio.roundly.audio-session",
                                      qos: .userInitiated)
    private var isDucking = false

    /// Active, next to other audio at full volume. Waits for the result: the
    /// audio engine may only start on an active session.
    func activate() {
        isDucking = false
        queue.sync { Self.apply([.mixWithOthers]) }
    }

    /// Lower other audio for a cue. Cheap to repeat: 3-2-1-GO is one dip.
    func duck() {
        guard !isDucking else { return }
        isDucking = true
        queue.async { Self.apply([.duckOthers]) }
    }

    /// Restore other audio by changing the options rather than deactivating:
    /// iOS would suspend the app if the session went inactive on a locked
    /// phone.
    func unduck() {
        guard isDucking else { return }
        isDucking = false
        queue.async { Self.apply([.mixWithOthers]) }
    }

    func deactivate() {
        isDucking = false
        queue.async {
            do {
                try AVAudioSession.sharedInstance()
                    .setActive(false, options: .notifyOthersOnDeactivation)
                Self.log.debug("Session inactive")
            } catch {
                Self.log.error("Deactivate failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private nonisolated static func apply(_ options: AVAudioSession.CategoryOptions) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: options)
            try session.setActive(true)
            log.debug("Other audio \(options.contains(.duckOthers) ? "lowered" : "at full volume", privacy: .public)")
        } catch {
            log.error("Activate failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
