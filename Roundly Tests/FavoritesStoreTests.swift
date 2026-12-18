import Testing
import Foundation
import SwiftData
@testable import Roundly

@Suite("Favorites store", .serialized)
@MainActor
struct FavoritesStoreTests {
    private func favorites(in container: ModelContainer) throws -> [WorkoutEntity] {
        // A fresh context only sees what was really saved.
        try ModelContext(container).fetch(FetchDescriptor<WorkoutEntity>())
    }

    @Test("A saved favorite is persisted with its values")
    func save() throws {
        let container = try FavoritesStore.makeInMemoryContainer()
        let workout = Workout(name: "Tabata", workSeconds: 20, restSeconds: 10, rounds: 8)
        try container.mainContext.saveFavorite(workout)

        let saved = try favorites(in: container)
        #expect(saved.count == 1)
        #expect(saved.first?.id == workout.id)
        #expect(saved.first?.name == "Tabata")
        #expect(saved.first?.workSeconds == 20)
    }

    @Test("Deleting removes only that favorite")
    func delete() throws {
        let container = try FavoritesStore.makeInMemoryContainer()
        let context = container.mainContext
        try context.saveFavorite(Workout(name: "Weg", workSeconds: 20, restSeconds: 10, rounds: 8))
        try context.saveFavorite(Workout(name: "Blijft", workSeconds: 40, restSeconds: 20, rounds: 5))

        let target = try #require(try context.fetch(FetchDescriptor<WorkoutEntity>()).first { $0.name == "Weg" })
        try context.deleteFavorite(target)

        #expect(try favorites(in: container).map(\.name) == ["Blijft"])
    }

    /// CloudKit refuses models with unique constraints or properties without
    /// a default. Checked here, because otherwise it only fails at launch.
    @Test("The model meets CloudKit's requirements")
    func cloudKitCompatible() throws {
        let entity = try #require(Schema([WorkoutEntity.self]).entities.first)
        #expect(entity.uniquenessConstraints.isEmpty)
        for attribute in entity.attributes {
            #expect(attribute.isOptional || attribute.defaultValue != nil, "\(attribute.name) has no default")
        }
    }

    private struct BrokenStore: Error {}

    @Test("Without iCloud the local store is used")
    func fallsBackToLocal() throws {
        let local = try FavoritesStore.makeInMemoryContainer()
        let opened = try FavoritesStore.openContainer(cloud: { throw BrokenStore() }, local: { local })
        #expect(opened === local)
        #expect(!FavoritesStore.isCloudBacked)
        #expect(!FavoritesStore.isUnavailable)
    }

    @Test("A broken store still opens the app, but refuses to save")
    func fallsBackToMemory() throws {
        let opened = try FavoritesStore.openContainer(cloud: { throw BrokenStore() }, local: { throw BrokenStore() })
        // Reset the shared flag for the other tests.
        defer { _ = try? FavoritesStore.openContainer(cloud: { opened }) }
        #expect(FavoritesStore.isUnavailable)
        #expect(throws: FavoritesUnavailableError.self) {
            try opened.mainContext.saveFavorite(.placeholder)
        }
    }
}
