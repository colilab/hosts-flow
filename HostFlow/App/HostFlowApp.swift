import SwiftUI
import SwiftData

@main
struct HostFlowApp: App {

    private let container: ModelContainer
    private let backupService: ProfileBackupService

    @State private var profileStore: ProfileStore
    @State private var appSettings = AppSettings()
    @State private var updaterStore = UpdaterStore()

    init() {
        let container = Self.makeContainer()
        let store = ProfileStore()
        let backupService = ProfileBackupService(container: container)

        // Default first, so it keeps order 0; then the restore, before any scene writes /etc/hosts;
        // backups start last, so an emptied store never overwrites the last good copy.
        let context = container.mainContext
        store.seedIfNeeded(context: context)
        backupService.restoreIfNeeded(store: store, context: context)
        backupService.start()

        self.container = container
        self.backupService = backupService
        _profileStore = State(initialValue: store)
    }

    /// A store file of Host Flow's own: SwiftData's default `default.store` in Application Support
    /// is shared by every unsandboxed app that leaves its location unset.
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([Profile.self, HostRecord.self])
        do {
            let config = ModelConfiguration(schema: schema, url: try AppDataLocation.storeURL())
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        Window("window.main.title", id: "main") {
            ContentView()
                .modelContainer(container)
                .environment(profileStore)
                .environment(appSettings)
                .environment(updaterStore)
                .environment(\.locale, appSettings.resolvedLocale)
                .preferredColorScheme(appSettings.preferredColorScheme)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 860, height: 560)

        MenuBarExtra {
            MenuBarView()
                .modelContainer(container)
                .environment(profileStore)
                .environment(appSettings)
                .environment(updaterStore)
                .environment(\.locale, appSettings.resolvedLocale)
                .preferredColorScheme(appSettings.preferredColorScheme)
        } label: {
            MenuBarLabel()
                .modelContainer(container)
                .environment(profileStore)
                .environment(\.locale, appSettings.resolvedLocale)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .modelContainer(container)
                .environment(profileStore)
                .environment(appSettings)
                .environment(updaterStore)
                .environment(\.locale, appSettings.resolvedLocale)
                .preferredColorScheme(appSettings.preferredColorScheme)
        }
    }
}
