import SwiftData

/// Where favorites live: on the device, mirrored by SwiftData to the user's
/// private iCloud database. No account or server of our own — people signed
/// in to iCloud get their favorites on every device, others keep them locally.
enum FavoritesStore {
    /// Must match the iCloud container in `project.yml`.
    static let cloudContainerID = "iCloud.be.pivot-studio.roundly"

    static func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutEntity.self,
            configurations: ModelConfiguration(cloudKitDatabase: .private(cloudContainerID))
        )
    }

    /// On-device only, for previews and tests.
    static func makeInMemoryContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutEntity.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }
}

extension ModelContext {
    /// Saves right away instead of relying on autosave, so a favorite the user
    /// was told is saved is really on disk. Undone when saving fails.
    func saveFavorite(_ workout: Workout) throws {
        insert(WorkoutEntity(from: workout))
        try saveOrRollback()
    }

    func deleteFavorite(_ entity: WorkoutEntity) throws {
        delete(entity)
        try saveOrRollback()
    }

    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
