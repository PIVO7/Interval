import Testing
import AVFoundation
@testable import Roundly

@Suite("Voice clips")
struct VoicePlayerTests {
    private func makeBuffer(seconds: Double, audibleSeconds: Double) throws -> AVAudioPCMBuffer {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2))
        let frames = AVAudioFrameCount(seconds * 44_100)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let channels = try #require(buffer.floatChannelData)
        for frame in 0..<Int(frames) {
            let value: Float = Double(frame) < audibleSeconds * 44_100 ? 0.5 : 0
            channels[0][frame] = value
            channels[1][frame] = value
        }
        return buffer
    }

    @Test("Silence at the end is cut off, with a short margin")
    func trimsSilence() throws {
        let buffer = try makeBuffer(seconds: 1.5, audibleSeconds: 0.3)
        VoicePlayer.trimTrailingSilence(buffer)
        #expect(abs(Double(buffer.frameLength) / 44_100 - 0.35) < 0.001)
    }

    @Test("A clip that is audible to the end keeps its length")
    func keepsFullClip() throws {
        let buffer = try makeBuffer(seconds: 1.5, audibleSeconds: 1.5)
        let length = buffer.frameLength
        VoicePlayer.trimTrailingSilence(buffer)
        #expect(buffer.frameLength == length)
    }
}
