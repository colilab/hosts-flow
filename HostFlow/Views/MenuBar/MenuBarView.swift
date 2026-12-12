import SwiftUI
import SwiftData

struct MenuBarLabel: View {
    @Environment(\.locale) private var locale

    @Query(filter: #Predicate<Profile> { $0.isActive && !$0.isReadOnly })
    private var activeProfiles: [Profile]
    @Environment(ProfileStore.self) private var store
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image("MenuBarIcon")
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(iconColor)
            .help(tooltip)
            // The label lives as long as the app: it brings up the main window, where the
            // write-error alert and the helper sheets are shown, even when the window is closed.
            // Each is watched on its own, so a new failure opens the window even while the other is set.
            .onChange(of: store.lastWriteError) { _, error in
                if error != nil { showMainWindow() }
            }
            .onChange(of: store.helperPrompt) { _, prompt in
                if prompt != nil { showMainWindow() }
            }
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }

    private var iconColor: Color {
        if store.hasWriteFailure { return .red }
        if activeProfiles.isEmpty { return .secondary }
        return Color(nsColor: .controlAccentColor)
    }

    private var tooltip: String {
        if store.hasWriteFailure {
            return AppLocalization.string("menubar.tooltip.error", locale: locale)
        }
        return AppLocalization.format(
            "menubar.tooltip.active", locale: locale,
            activeProfiles.count
        )
    }
}

struct MenuBarView: View {

    @Query(sort: \Profile.order) private var profiles: [Profile]
    @Environment(\.openWindow) private var openWindow
    @Environment(UpdaterStore.self) private var updater

    var body: some View {
        ForEach(profiles) { profile in
            if profile.isReadOnly {
                Button {
                } label: {
                    Label(profile.name, systemImage: "lock.fill")
                }
                .disabled(true)
            } else {
                MenuBarProfileMenu(profile: profile)
            }
        }

        if !profiles.isEmpty {
            Divider()
        }

        Button {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        } label: {
            Text("menubar.item.open")
        }

        SettingsLink {
            Text("menubar.item.settings")
        }

        Button {
            updater.checkForUpdates()
        } label: {
            Text("menubar.item.check_updates")
        }
        .disabled(!updater.canCheckForUpdates)

        Divider()

        Button {
            NSApp.terminate(nil)
        } label: {
            Text("menubar.item.quit")
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}

private struct MenuBarProfileMenu: View {

    @Bindable var profile: Profile
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var store

    var body: some View {
        Menu {
            Toggle("menubar.toggle.active", isOn: Binding(
                get: { profile.isActive },
                set: { newValue in
                    profile.isActive = newValue
                    try? context.save()
                    store.scheduleWrite(context: context)
                }
            ))
        } label: {
            if profile.isActive {
                Label(profile.name, systemImage: "checkmark")
            } else {
                Text(profile.name)
            }
        }
    }
}
