import Foundation
import Observation

@MainActor
@Observable
final class WorkoutStore {
    /// The intervals are kept between launches, so the app opens with the last
    /// used settings.
    var current: Workout {
        didSet { saveIntervals() }
    }
    /// Tap-to-start on a favorite. RootTabView switches to the Training tab,
    /// hands the workout to ActiveSession — then clears the flag.
    var pendingStart: Workout?

    @ObservationIgnored private let defaults: UserDefaults
    private static let intervalsKey = "lastIntervals"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: Self.intervalsKey) as? [String: Int] ?? [:]
        self.current = Workout(name: NSLocalizedString("Nieuwe training",
                                                       comment: "Default name for an unsaved workout draft"),
                               workSeconds: Self.clamp(saved["work"] ?? 30, TimerEngine.minWorkSeconds, TimerEngine.maxPhaseSeconds),
                               restSeconds: Self.clamp(saved["rest"] ?? 15, TimerEngine.minRestSeconds, TimerEngine.maxPhaseSeconds),
                               rounds: Self.clamp(saved["rounds"] ?? 8, 1, TimerEngine.maxRounds))
    }

    private static func clamp(_ value: Int, _ lower: Int, _ upper: Int) -> Int {
        min(max(value, lower), upper)
    }

    private func saveIntervals() {
        defaults.set(["work": current.workSeconds, "rest": current.restSeconds, "rounds": current.rounds],
                     forKey: Self.intervalsKey)
    }

    /// Replace the draft without any side-effects (no tab switch, no start).
    func load(_ workout: Workout) {
        current = workout
    }

    /// Replace the draft AND request immediate start.
    func startWorkout(_ workout: Workout) {
        current = workout
        pendingStart = workout
    }
}
