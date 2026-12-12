import AppKit
import SwiftData

/// The launch and quit work of Host Flow, which must not depend on the main window: SwiftUI
/// builds the window's views at each opening and tears them down when it closes.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var store: ProfileStore?
    private var container: ModelContainer?
    private let watcher = HostsFileWatcher()

    /// Called by `HostFlowApp.init` once the store is seeded and restored, before launch ends.
    func configure(store: ProfileStore, container: ModelContainer) {
        self.store = store
        self.container = container
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let store, let container else { return }
        let context = container.mainContext
        store.applyOnLaunch(context: context)
        watcher.start(profileStore: store, context: context)
    }

    /// Holds the quit until a scheduled or running write of /etc/hosts has ended, so that the
    /// last change reaches the file; the XPC client's timeout bounds the wait.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store, let container, store.hasWriteToFlush else { return .terminateNow }
        Task { @MainActor in
            await store.flushBeforeQuit(context: container.mainContext)
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
