import SwiftUI
import SwiftData

@main
struct RoundlyApp: App {
    @State private var workoutStore = WorkoutStore()
    // No default here — built once in init() and shared with the cue stack,
    // so there's no throwaway instance.
    @State private var audioSettings: AudioSettings
    @State private var appearance = AppearanceSettings()
    @State private var store = StoreManager()
    @State private var cueOrchestrator: CueOrchestrator
    @State private var activeSession = ActiveSession()

    let modelContainer: ModelContainer

    init() {
        // Cue stack is constructed once and shared across workouts.
        // Lifecycle (prepareForWorkout / workoutDidEnd) is per-workout
        // and driven by `TimerEngine`.
        let settings = AudioSettings()
        _audioSettings = State(initialValue: settings)
        _cueOrchestrator = State(initialValue: .makeDefault(settings: settings))
        // Only fails if even an empty in-memory store can't be created, which
        // would be a mistake in the model itself.
        do {
            modelContainer = try FavoritesStore.openContainer()
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        Self.applyRoundedNavigationTitles()
    }

    /// SwiftUI has no modifier for navigation-bar title fonts, so the rounded
    /// design comes in via the UIKit appearance proxy. Only the fonts are set —
    /// the bar background stays untouched so the system look keeps working.
    private static func applyRoundedNavigationTitles() {
        func roundedFont(style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
            // The size at the default text setting: `scaledFont` below applies
            // Dynamic Type, so an already-scaled size would be scaled twice.
            let size = UIFont.preferredFont(
                forTextStyle: style,
                compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
            ).pointSize
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
        }
        let navigationBar = UINavigationBar.appearance()
        navigationBar.largeTitleTextAttributes = [.font: roundedFont(style: .largeTitle, weight: .bold)]
        navigationBar.titleTextAttributes = [.font: roundedFont(style: .headline, weight: .semibold)]
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(workoutStore)
                .environment(audioSettings)
                .environment(appearance)
                .environment(cueOrchestrator)
                .environment(store)
                .environment(activeSession)
                .tint(AppTheme.coralText)
                .preferredColorScheme(appearance.mode.colorScheme)
                .task {
                    // Load the Pro product and reconcile entitlements at launch.
                    await store.start()
                }
        }
        .modelContainer(modelContainer)
    }
}
