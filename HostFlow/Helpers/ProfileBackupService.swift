import AppKit
import Foundation
import SwiftData

/// Where Host Flow keeps its own data: a folder of its own in Application Support,
/// never SwiftData's generic `default.store`, which any other unsandboxed app shares.
/// Debug builds use separate files so that development never touches the real profiles.
enum AppDataLocation {

    private static let folderName = "com.colilab.hostflow"

    #if DEBUG
    private static let storeFileName = "HostFlow-Debug.store"
    private static let backupsFolderName = "Backups-Debug"
    #else
    private static let storeFileName = "HostFlow.store"
    private static let backupsFolderName = "Backups"
    #endif

    static func storeURL() throws -> URL {
        try baseDirectory().appendingPathComponent(storeFileName, isDirectory: false)
    }

    static func backupsDirectory() throws -> URL {
        let directory = try baseDirectory().appendingPathComponent(backupsFolderName, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func baseDirectory() throws -> URL {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = support.appendingPathComponent(folderName, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

/// Keeps JSON copies of the user profiles, in the export archive format, after every save,
/// and recreates the profiles from the latest readable copy when the store comes up without any.
@MainActor
final class ProfileBackupService {

    private static let maxBackups = 10
    private static let debounceInterval: Duration = .seconds(2)
    private static let filePrefix = "profiles-"
    private static let fileExtension = "json"

    private let container: ModelContainer
    private var pendingBackup: Task<Void, Never>?
    private var saveObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    init(container: ModelContainer) {
        self.container = container
    }

    /// Starts writing a copy after every save. Call it only after `restoreIfNeeded`,
    /// so that an emptied store never overwrites the last good copy.
    func start() {
        guard saveObserver == nil else { return }
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.scheduleBackup()
            }
        }
        // A copy still waiting for its debounce is written before quitting: otherwise a deletion
        // made just before ⌘Q would leave the previous profiles in the latest copy, to be restored.
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.flushPendingBackup()
            }
        }
    }

    /// Recreates the user profiles from the latest readable copy when the store has none and that copy has some.
    /// An unreadable copy is skipped for the one before it; a readable empty copy stops the search, since it
    /// records that the user deleted every profile.
    func restoreIfNeeded(store: ProfileStore, context: ModelContext) {
        guard store.userProfileCount(context: context) == 0 else { return }

        for url in backupFiles().reversed() {
            let result: ImportJSONResult
            do {
                result = try ImportJSONService.parse(data: Data(contentsOf: url))
            } catch {
                print("HostFlow: skipping unreadable backup \(url.lastPathComponent) — \(error.localizedDescription)")
                continue
            }
            guard !result.payload.profiles.isEmpty else { return }

            store.applyImport(result.payload, mode: .merge, context: context)
            print("HostFlow: restored \(result.profileCount) profiles from \(url.lastPathComponent)"
                  + (result.skippedRecordCount > 0 ? ", skipping \(result.skippedRecordCount) invalid records" : ""))
            return
        }
    }

    private func flushPendingBackup() {
        guard let pending = pendingBackup else { return }
        pending.cancel()
        pendingBackup = nil
        writeBackup()
    }

    private func scheduleBackup() {
        pendingBackup?.cancel()
        pendingBackup = Task { [weak self] in
            try? await Task.sleep(for: Self.debounceInterval)
            guard !Task.isCancelled else { return }
            self?.pendingBackup = nil
            self?.writeBackup()
        }
    }

    private func writeBackup() {
        do {
            let profiles = try container.mainContext.fetch(FetchDescriptor<Profile>())
            let data = try ExportService.exportAll(profiles: profiles)
            let files = backupFiles()
            if let last = files.last, (try? Data(contentsOf: last)) == data { return }

            let sequence = (files.last.flatMap(Self.sequence(of:)) ?? 0) + 1
            let url = try AppDataLocation.backupsDirectory()
                .appendingPathComponent(Self.fileName(sequence: sequence, date: Date()), isDirectory: false)
            try data.write(to: url, options: .atomic)
            prune()
        } catch {
            print("HostFlow: could not write profiles backup — \(error.localizedDescription)")
        }
    }

    private func prune() {
        let files = backupFiles()
        guard files.count > Self.maxBackups else { return }
        for url in files.prefix(files.count - Self.maxBackups) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// The copies, oldest first. Order comes from the sequence number that leads each name, never from
    /// the timestamp after it: a clock set back would otherwise sort a new copy before the older ones.
    private func backupFiles() -> [URL] {
        guard let directory = try? AppDataLocation.backupsDirectory(),
              let contents = try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              )
        else { return [] }
        return contents
            .filter { $0.pathExtension == Self.fileExtension }
            .compactMap { url in Self.sequence(of: url).map { (url, $0) } }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    /// `profiles-<sequence>-<yyyyMMdd-HHmmss UTC>.json`: the sequence orders, the timestamp is for people.
    private static func fileName(sequence: Int, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "\(filePrefix)\(String(format: "%06d", sequence))-\(formatter.string(from: date)).\(fileExtension)"
    }

    private static func sequence(of url: URL) -> Int? {
        let name = url.deletingPathExtension().lastPathComponent
        guard name.hasPrefix(filePrefix) else { return nil }
        let rest = name.dropFirst(filePrefix.count)
        guard let digits = rest.split(separator: "-").first else { return nil }
        return Int(digits)
    }
}
