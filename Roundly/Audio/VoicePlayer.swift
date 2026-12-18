import AVFoundation
import os

/// `CueChannel` that plays bundled voice clips via `AVAudioEngine` +
/// pre-loaded `AVAudioPCMBuffer`s.
///
/// Clips live in `Roundly/Resources/Audio/` and are bundled by
/// XcodeGen's source glob. Each cue maps to one .m4a file via
/// `clipName(for:)`. Buffers are decompressed into memory in
/// `prepareForWorkout()` and reused for every emit during the workout.
///
/// Latency: ~5 ms host time on `playerNode.scheduleBuffer(_:options:)`
/// — vs. ~20-50 ms for the previous per-cue `AVAudioPlayer`
/// instantiation, because the AAC decode happens once at load time
/// rather than on every cue.
///
/// Owns the audio session. While the timer runs the engine stays on, which
/// also keeps the app alive on a locked phone. It stops when the workout is
/// paused or finished, so a forgotten timer doesn't drain the battery.
///
/// Audio spec: clips are expected at 44.1 kHz stereo AAC m4a, which
/// matches `AVAudioFormat(standardFormatWithSampleRate: 44100,
/// channels: 2)`. If a clip is missing or has a mismatched format,
/// the load logs a warning and the cue silently no-ops — degraded
/// behaviour rather than a crash.
@MainActor
final class VoicePlayer: CueChannel {
    private let settings: AudioSettings
    private let log = Logger(subsystem: "be.pivot-studio.roundly",
                             category: "VoicePlayer")

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()

    private let session = AudioSessionController()

    private var buffers: [BufferKey: AVAudioPCMBuffer] = [:]
    private var isTimerRunning = false
    private var isConnected = false
    private var cueEndTask: Task<Void, Never>?
    /// How long other audio stays lowered after a clip.
    private static let duckTail: TimeInterval = 0.4
    /// A countdown tick is followed by the next cue a second later. Holding on
    /// until then makes 3-2-1-GO one dip instead of four.
    private static let countdownHold: TimeInterval = 1.4

    /// `BufferKey` includes the countdown second so 3/2/1 each get
    /// their own pre-loaded buffer (different voice clips per digit).
    private enum BufferKey: Hashable {
        case countdownTick(secondsLeft: Int)
        case workStart
        case halfway
        case lastRound
        case restStart
        case finished
    }

    /// Standard Float32 stereo @ 44.1 kHz — matches the bundled AAC
    /// clips' processing format so `mainMixerNode` doesn't need to
    /// resample or rechannel anything on the hot path.
    private static let voiceFormat: AVAudioFormat = {
        AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
    }()

    var isEnabled: Bool { settings.signalTonesEnabled }

    init(settings: AudioSettings) {
        self.settings = settings
        engine.attach(playerNode)
        // Connecting or removing AirPods stops the engine. Restart it right
        // away: on a locked phone iOS would otherwise suspend the timer.
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
    }

    func prepareForWorkout() {
        // Idempotent after a pause: buffers are decoded once and reused
        // for the whole workout, so skip the (expensive) AAC re-decode
        // when they're already loaded.
        isTimerRunning = true
        guard isEnabled else { return }
        if buffers.isEmpty { loadBuffers() }
        session.activate()
        startEngine()
    }

    /// Restart the engine after the system ended an interruption. The
    /// `AVAudioEngine` is stopped by the OS during a call/Siri/alarm and
    /// does not resume on its own; without this, voice cues would go
    /// silently dead for the rest of the workout.
    func resumeAfterInterruption() {
        restartIfNeeded()
    }

    func workoutDidPause() {
        isTimerRunning = false
        cueEndTask?.cancel()
        stopAudio()
    }

    func workoutDidResume() {
        cueEndTask?.cancel()
        prepareForWorkout()
    }

    private func restartIfNeeded() {
        guard isTimerRunning, isEnabled, !engine.isRunning else { return }
        log.notice("Restarting stopped audio engine")
        session.activate()
        startEngine()
    }

    private func stopAudio() {
        if isConnected {
            playerNode.stop()
            engine.stop()
        }
        session.deactivate()
    }

    private func startEngine() {
        // `mainMixerNode` opens the audio hardware. Waiting for the first
        // workout keeps a slow audio system from blocking the app launch.
        if !isConnected {
            engine.connect(playerNode, to: engine.mainMixerNode, format: Self.voiceFormat)
            isConnected = true
        }
        guard !engine.isRunning else {
            playerNode.play()
            return
        }
        do {
            try engine.start()
            playerNode.play()
        } catch {
            log.error("Engine start failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func emit(_ cue: WorkoutCue) {
        guard let buffer = buffers[bufferKey(for: cue)] else { return }
        session.duck()
        // Self-heal: the engine can be stopped by interruption paths that
        // never deliver a recoverable `.ended` (hard session takeover, media
        // services reset). Restarting here means the worst case is one
        // missed cue, never a silently dead rest-of-workout.
        if !engine.isRunning { startEngine() }
        log.debug("Cue \(self.clipName(for: self.bufferKey(for: cue)), privacy: .public), engine running: \(self.engine.isRunning)")
        // `.interrupts` makes back-to-back cues (e.g. 3→2→1→GO)
        // replace the previous playback instead of queueing — the
        // older one would otherwise tail into the new cue.
        playerNode.scheduleBuffer(buffer,
                                  at: nil,
                                  options: [.interrupts],
                                  completionHandler: nil)
        let clipLength = Double(buffer.frameLength) / buffer.format.sampleRate
        var duckTime = clipLength + Self.duckTail
        if case .countdownTick = cue { duckTime = max(duckTime, Self.countdownHold) }
        if case .finished = cue { isTimerRunning = false }
        cueEndTask?.cancel()
        cueEndTask = Task { [weak self, duckTime] in
            try? await Task.sleep(for: .seconds(duckTime))
            guard !Task.isCancelled else { return }
            self?.cueDidEnd()
        }
    }

    private func cueDidEnd() {
        if isTimerRunning {
            session.unduck()
        } else {
            // The workout is done, or a phase was skipped while paused.
            stopAudio()
        }
    }

    func workoutDidEnd() {
        isTimerRunning = false
        cueEndTask?.cancel()
        stopAudio()
        buffers.removeAll()
    }

    // MARK: - Buffer loading

    private func bufferKey(for cue: WorkoutCue) -> BufferKey {
        switch cue {
        case .countdownTick(let n): return .countdownTick(secondsLeft: n)
        case .workStart:            return .workStart
        case .halfway:              return .halfway
        case .lastRound:            return .lastRound
        case .restStart:            return .restStart
        case .finished:             return .finished
        }
    }

    /// Maps a buffer key to the bundled m4a resource name (without
    /// extension). Future cues (`halfway`, `lastRound`) are loaded
    /// here when their `WorkoutCue` cases land.
    private func clipName(for key: BufferKey) -> String {
        switch key {
        case .countdownTick(let n) where n == 3: return "cue_three"
        case .countdownTick(let n) where n == 2: return "cue_two"
        case .countdownTick(let n) where n == 1: return "cue_one"
        case .countdownTick:                     return "cue_one"  // safety net
        case .workStart:                         return "cue_work_start"
        case .halfway:                           return "cue_halfway"
        case .lastRound:                         return "cue_last_round"
        case .restStart:                         return "cue_rest_start"
        case .finished:                          return "cue_finished"
        }
    }

    private func loadBuffers() {
        let keys: [BufferKey] = [
            .countdownTick(secondsLeft: 3),
            .countdownTick(secondsLeft: 2),
            .countdownTick(secondsLeft: 1),
            .workStart,
            .halfway,
            .lastRound,
            .restStart,
            .finished,
        ]
        for key in keys {
            if let buffer = loadBundledBuffer(named: clipName(for: key)) {
                buffers[key] = buffer
            } else {
                log.warning("Voice clip not bundled: \(self.clipName(for: key), privacy: .public)")
            }
        }
    }

    /// The clips end in up to 1.2 s of silence, which would keep music lowered
    /// for no reason. Shortens the buffer to just after the last audible frame.
    nonisolated static func trimTrailingSilence(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData else { return }
        let threshold: Float = 0.003 // about -50 dB
        var end = Int(buffer.frameLength)
        while end > 0, (0..<Int(buffer.format.channelCount)).allSatisfy({ abs(channels[$0][end - 1]) < threshold }) {
            end -= 1
        }
        guard end > 0 else { return }
        let margin = Int(buffer.format.sampleRate * 0.05)
        buffer.frameLength = min(buffer.frameLength, AVAudioFrameCount(end + margin))
    }

    private func loadBundledBuffer(named name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a") else {
            return nil
        }
        do {
            let file = try AVAudioFile(forReading: url)
            // Enforce the documented degrade-gracefully contract: a clip
            // whose format doesn't match the node's fixed connection format
            // would raise an NSException (hard crash) at scheduleBuffer.
            // Reject it at load time instead — the cue then no-ops.
            guard file.processingFormat.sampleRate == Self.voiceFormat.sampleRate,
                  file.processingFormat.channelCount == Self.voiceFormat.channelCount else {
                log.error("Rejected \(name, privacy: .public): format \(file.processingFormat, privacy: .public) ≠ 44.1 kHz stereo")
                return nil
            }
            guard let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat,
                frameCapacity: AVAudioFrameCount(file.length)
            ) else { return nil }
            try file.read(into: buffer)
            Self.trimTrailingSilence(buffer)
            return buffer
        } catch {
            log.error("Failed to load \(name, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
