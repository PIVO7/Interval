import SwiftUI
import UIKit

/// `CueChannel` that announces phase changes to VoiceOver users in their own
/// language. The bundled voice clips are English and can be switched off, so
/// they can't stand in for this.
@MainActor
final class AccessibilityAnnouncer: CueChannel {
    var isEnabled: Bool { UIAccessibility.isVoiceOverRunning }

    func prepareForWorkout() {}

    func emit(_ cue: WorkoutCue) {
        // The 3-2-1 ticks come one second apart: announcing them would cut
        // off (or pile up behind) the phase announcement that follows.
        if case .countdownTick = cue { return }
        var announcement = AttributedString(cue.spokenDescription)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    func workoutDidEnd() {}
}
