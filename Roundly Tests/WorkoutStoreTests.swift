import Testing
import Foundation
@testable import Roundly

@Suite("Workout store")
@MainActor
struct WorkoutStoreTests {
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let name = "WorkoutStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        body(defaults)
    }

    @Test("Starts with 30/15/8 the first time")
    func firstLaunch() {
        withDefaults { defaults in
            let workout = WorkoutStore(defaults: defaults).current
            #expect(workout.workSeconds == 30)
            #expect(workout.restSeconds == 15)
            #expect(workout.rounds == 8)
        }
    }

    @Test("Remembers the last used intervals")
    func remembersIntervals() {
        withDefaults { defaults in
            let store = WorkoutStore(defaults: defaults)
            store.current.workSeconds = 45
            store.current.restSeconds = 0
            store.current.rounds = 5
            let workout = WorkoutStore(defaults: defaults).current
            #expect(workout.workSeconds == 45)
            #expect(workout.restSeconds == 0)
            #expect(workout.rounds == 5)
        }
    }

    @Test("Keeps stored values within the allowed range")
    func clampsIntervals() {
        withDefaults { defaults in
            defaults.set(["work": 0, "rest": -5, "rounds": 1000], forKey: "lastIntervals")
            let workout = WorkoutStore(defaults: defaults).current
            #expect(workout.workSeconds == 5)
            #expect(workout.restSeconds == 0)
            #expect(workout.rounds == 99)
        }
    }
}
