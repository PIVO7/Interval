import Foundation
import SwiftData
import os

/// Where favorites live: on the device, mirrored by SwiftData to the user's
/// private iCloud database. No account or server of our own — people signed
/// in to iCloud get their favorites on every device, others keep them locally.
enum FavoritesStore {
    /// Must match the iCloud container in `project.yml`.
    static let cloudContainerID = "iCloud.be.pivot-studio.roundly"

    /// True when the stored favorites couldn't be opened. Nothing can be saved
    /// then; the stored data itself is left untouched for the next launch.
    @MainActor private(set) static var isUnavailable = false

    /// True when the store in use is the one that syncs through iCloud.
    @MainActor private(set) static var isCloudBacked = false

    /// Never lets a storage problem stand in the way of the timer: without
    /// iCloud it opens the same favorites on the device only, and if those
    /// can't be opened either, the app runs without favorites.
    @MainActor
    static func openContainer(
        cloud: () throws -> ModelContainer = makeContainer,
        local: () throws -> ModelContainer = makeLocalContainer
    ) throws -> ModelContainer {
        let log = Logger(subsystem: "be.pivot-studio.roundly", category: "Favorites")
        isUnavailable = false
        isCloudBacked = false
        do {
            let container = try cloud()
            isCloudBacked = true
            return container
        } catch {
            log.error("iCloud store failed, trying local: \(error.localizedDescription, privacy: .public)")
        }
        do {
            return try local()
        } catch {
            log.error("Local store failed: \(error.localizedDescription, privacy: .public)")
            isUnavailable = true
            return try makeInMemoryContainer()
        }
    }

    static func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutEntity.self,
            configurations: ModelConfiguration(cloudKitDatabase: .private(cloudContainerID))
        )
    }

    /// The same store file as `makeContainer()`, without iCloud.
    static func makeLocalContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutEntity.self,
            configurations: ModelConfiguration(cloudKitDatabase: .none)
        )
    }

    /// In memory: for previews, tests and as the last resort above.
    static func makeInMemoryContainer() throws -> ModelContainer {
        try ModelContainer(
            for: WorkoutEntity.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }
}

struct FavoritesUnavailableError: LocalizedError {
    var errorDescription: String? {
        String(localized: "Je favorieten zijn nu niet beschikbaar. Start Roundly opnieuw en probeer het nog eens.")
    }
}

extension ModelContext {
    /// Saves right away instead of relying on autosave, so a favorite the user
    /// was told is saved is really on disk. Undone when saving fails.
    @MainActor
    func saveFavorite(_ workout: Workout) throws {
        guard !FavoritesStore.isUnavailable else { throw FavoritesUnavailableError() }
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
