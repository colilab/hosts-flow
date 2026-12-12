import SwiftUI
import SwiftData

private struct FirstRunPayload: Identifiable {
    let id = UUID()
    let hosts: ClassifiedHosts
}

struct ContentView: View {

    @Query(sort: \Profile.order) private var profiles: [Profile]
    @State private var selectedProfile: Profile?
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @State private var firstRunHosts: ClassifiedHosts?

    var body: some View {
        @Bindable var store = store
        return content
            .sheet(item: Binding(
                get: { firstRunHosts.map(FirstRunPayload.init) },
                set: { if $0 == nil { firstRunHosts = nil } }
            )) { payload in
                FirstRunOnboardingSheet(hosts: payload.hosts) { _ in
                    firstRunHosts = nil
                }
            }
            .sheet(item: $store.helperPrompt) { prompt in
                HelperOnboardingSheet(installer: settings.helperInstaller, prompt: prompt) { installed in
                    store.helperPrompt = nil
                    if installed {
                        store.writeHosts(context: context)
                    }
                }
            }
            .alert(
                "hosts.write_alert.title",
                isPresented: Binding(
                    get: { store.lastWriteError != nil },
                    set: { if !$0 { store.lastWriteError = nil } }
                ),
                presenting: store.lastWriteError
            ) { _ in
                Button("common.button.retry") {
                    store.lastWriteError = nil
                    store.writeHosts(context: context)
                }
                Button("common.button.cancel", role: .cancel) {
                    store.lastWriteError = nil
                }
            } message: { message in
                Text(message)
            }
    }

    private var content: some View {
        NavigationSplitView {
            SidebarView(selectedProfile: $selectedProfile)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 320)
        } detail: {
            Group {
                if let profile = selectedProfile {
                    ProfileDetailView(profile: profile)
                } else {
                    ContentUnavailableView(
                        "sidebar.empty.select_profile.title",
                        systemImage: "list.bullet.rectangle",
                        description: Text("sidebar.empty.select_profile.description")
                    )
                }
            }
            .navigationSplitViewColumnWidth(min: 400, ideal: 600)
        }
        .navigationSplitViewStyle(.balanced)
        .task {
            // The launch write and the watcher run in AppDelegate; only the wizard belongs to the window.
            if store.shouldShowFirstRunOnboarding(context: context) {
                firstRunHosts = store.discoverOnboardingHosts()
            }
        }
        .onAppear {
            if selectedProfile == nil {
                selectedProfile = profiles.first
            }
        }
        .onChange(of: profiles.count) { _, _ in
            if selectedProfile == nil {
                selectedProfile = profiles.first
            }
        }
    }
}
