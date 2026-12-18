import Foundation
import SwiftData

/// A saved favorite. Mirrored to the user's private iCloud database, which
/// sets the rules here: every property needs a default value and nothing can
/// be marked unique.
@Model
final class WorkoutEntity {
    var id: UUID = UUID()
    var name: String = ""
    var workSeconds: Int = 30
    var restSeconds: Int = 15
    var rounds: Int = 8
    var createdAt: Date = Date.distantPast

    init(from workout: Workout) {
        id = workout.id
        name = workout.name
        workSeconds = workout.workSeconds
        restSeconds = workout.restSeconds
        rounds = workout.rounds
        createdAt = workout.createdAt
    }

    func toWorkout() -> Workout {
        Workout(
            id: id,
            name: name,
            workSeconds: workSeconds,
            restSeconds: restSeconds,
            rounds: rounds,
            createdAt: createdAt
        )
    }

    var summary: String {
        toWorkout().summary
    }
}
