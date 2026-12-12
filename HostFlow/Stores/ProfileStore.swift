import Foundation
import SwiftData
import Observation

/// The sheet that asks to install the helper before Host Flow can write /etc/hosts.
enum HelperPrompt: Identifiable {
    /// The helper's files are missing or its service is not registered.
    case install
    /// The installed helper differs from the bundled one and refuses this app.
    case update

    var id: Self { self }
}

@Observable
final class ProfileStore {

    private(set) var isWritingHosts = false
    private(set) var lastWriteAt: Date?
    var lastWriteError: String?
    var helperPrompt: HelperPrompt? {
        didSet { if helperPrompt == nil { writeFailedOnHelper = false } }
    }
    /// A write failed on the helper connection and its diagnosis raised `helperPrompt`, which is
    /// still pending: the failure has no `lastWriteError`, yet it is a failed write all the same.
    private(set) var writeFailedOnHelper = false

    /// Whether the last write of /etc/hosts failed and the failure was not dismissed yet.
    var hasWriteFailure: Bool { lastWriteError != nil || writeFailedOnHelper }

    @ObservationIgnored
    private var writeDebouncer: Task<Void, Never>?
    /// The writes of /etc/hosts still running, kept so that quitting can wait for all of them.
    @ObservationIgnored
    private var writesInFlight: [UUID: Task<Void, Never>] = [:]
    /// Set once the app is quitting: a write that fails then raises neither a sheet nor the alert.
    @ObservationIgnored
    private var isQuitting = false

    private static let debounceInterval: Duration = .milliseconds(500)
    private static let onboardingCompletedKey = "hostflow.onboarding.firstRun.completed"
    private static let onboardingPendingRemovalKey = "hostflow.onboarding.firstRun.pendingRemoval"

    func toggleProfile(_ profile: Profile, context: ModelContext) {
        profile.isActive.toggle()
        try? context.save()
        scheduleWrite(context: context)
    }

    @discardableResult
    func addProfile(name: String, context: ModelContext) -> Profile {
        let existing = (try? context.fetch(FetchDescriptor<Profile>())) ?? []
        let nextOrder = (existing.map(\.order).max() ?? -1) + 1
        let profile = Profile(name: name, order: nextOrder)
        context.insert(profile)
        try? context.save()
        return profile
    }

    func reorder(_ profiles: [Profile], context: ModelContext) {
        for (index, profile) in profiles.enumerated() {
            profile.order = index
        }
        try? context.save()
        scheduleWrite(context: context)
    }

    func deleteProfile(_ profile: Profile, context: ModelContext) {
        context.delete(profile)
        try? context.save()
        scheduleWrite(context: context)
    }

    @discardableResult
    func duplicate(_ profile: Profile, context: ModelContext) -> Profile {
        let existing = (try? context.fetch(FetchDescriptor<Profile>())) ?? []
        let nextOrder = (existing.map(\.order).max() ?? -1) + 1
        let name = uniqueDuplicateName(base: profile.name, among: existing.map(\.name))
        let copy = Profile(name: name, order: nextOrder, isReadOnly: false)
        context.insert(copy)
        for source in profile.records {
            let record = HostRecord(ip: source.ip, hostname: source.hostname, profile: copy)
            record.isEnabled = source.isEnabled
            context.insert(record)
        }
        try? context.save()
        return copy
    }

    private func uniqueDuplicateName(base: String, among existing: [String]) -> String {
        let lowered = Set(existing.map { $0.lowercased() })
        var candidate = String(format: String(localized: "profile.duplicate.suffix"), base)
        if !lowered.contains(candidate.lowercased()) { return candidate }
        var i = 2
        while true {
            candidate = String(format: String(localized: "profile.duplicate.suffix_numbered"), base, i)
            if !lowered.contains(candidate.lowercased()) { return candidate }
            i += 1
        }
    }

    func canEdit(_ profile: Profile) -> Bool {
        profile.isEditable
    }

    func moveRecords(_ records: [HostRecord], to destination: Profile, context: ModelContext) {
        guard !destination.isReadOnly else { return }
        var moved = false
        for record in records {
            guard record.profile?.id != destination.id else { continue }
            if let source = record.profile, source.isReadOnly { continue }
            record.profile = destination
            moved = true
        }
        guard moved else { return }
        try? context.save()
        scheduleWrite(context: context)
    }

    func userProfileCount(context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == false })
        return (try? context.fetchCount(descriptor)) ?? 0
    }

    func applyImport(_ payload: ExportPayload, mode: ImportMode, context: ModelContext) {
        // Imported profiles arrive inactive, so only a Replace that deletes an active profile changes the block.
        var deletedActiveProfile = false
        if mode == .replace {
            let descriptor = FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == false })
            for profile in (try? context.fetch(descriptor)) ?? [] {
                deletedActiveProfile = deletedActiveProfile || profile.isActive
                context.delete(profile)
            }
        }

        let existing = (try? context.fetch(FetchDescriptor<Profile>())) ?? []
        var taken = Set(existing.map { $0.name.lowercased() })
        let baseOrder = (existing.map(\.order).max() ?? -1) + 1

        for (idx, source) in payload.profiles.enumerated() {
            let finalName = uniqueImportName(source.name, taken: &taken)
            let profile = Profile(name: finalName, order: baseOrder + idx, isReadOnly: false)
            context.insert(profile)
            for record in source.records {
                let imported = HostRecord(ip: record.ip, hostname: record.hostname, profile: profile)
                imported.isEnabled = record.isEnabled
                context.insert(imported)
            }
        }
        try? context.save()
        if deletedActiveProfile {
            scheduleWrite(context: context)
        }
    }

    private func uniqueImportName(_ name: String, taken: inout Set<String>) -> String {
        if !taken.contains(name.lowercased()) {
            taken.insert(name.lowercased())
            return name
        }
        let candidate = String(format: String(localized: "profile.import.suffix"), name)
        if !taken.contains(candidate.lowercased()) {
            taken.insert(candidate.lowercased())
            return candidate
        }
        var i = 2
        while true {
            let next = String(format: String(localized: "profile.import.suffix_numbered"), name, i)
            if !taken.contains(next.lowercased()) {
                taken.insert(next.lowercased())
                return next
            }
            i += 1
        }
    }

    func shouldShowFirstRunOnboarding(context: ModelContext) -> Bool {
        if UserDefaults.standard.bool(forKey: Self.onboardingCompletedKey) { return false }
        if userProfileCount(context: context) > 0 { return false }
        return !(discoverOnboardingHosts()?.custom.isEmpty ?? true)
    }

    /// The records outside the managed block as the wizard reads them, or nil when /etc/hosts
    /// cannot be read or its markers are malformed.
    func discoverOnboardingHosts() -> ClassifiedHosts? {
        try? HostsFileParser.parseSystemHostsClassified()
    }

    func completeOnboardingImporting(customs: [ParsedHostRecord], profileName: String, context: ModelContext) {
        let trimmed = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmed.isEmpty
            ? String(localized: "onboarding.first_run.profile.imported.default_name")
            : trimmed

        let profile = addProfile(name: resolvedName, context: context)
        profile.isActive = true
        for record in customs {
            let host = HostRecord(ip: record.ip, hostname: record.hostname, profile: profile)
            host.isEnabled = record.isEnabled
            context.insert(host)
        }

        let defaultDescriptor = FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == true })
        if let defaultProfile = (try? context.fetch(defaultDescriptor))?.first {
            for record in defaultProfile.records where !SystemHostEntries.isSystem(ip: record.ip, hostname: record.hostname) {
                context.delete(record)
            }
        }

        try? context.save()

        markFirstRunOnboardingCompleted()
        // The adopted lines leave the outside of the block with the first write that succeeds,
        // even if the helper is missing now or this write fails.
        pendingOnboardingRemoval = Set(customs)
        writeHosts(context: context)
    }

    func markFirstRunOnboardingCompleted() {
        UserDefaults.standard.set(true, forKey: Self.onboardingCompletedKey)
    }

    /// Records adopted by the first-run wizard still to be removed from outside the block, kept
    /// across launches until a write of /etc/hosts succeeds.
    private var pendingOnboardingRemoval: Set<ParsedHostRecord> {
        get {
            guard let data = UserDefaults.standard.data(forKey: Self.onboardingPendingRemovalKey),
                  let records = try? JSONDecoder().decode([ParsedHostRecord].self, from: data)
            else { return [] }
            return Set(records)
        }
        set {
            if newValue.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.onboardingPendingRemovalKey)
            } else if let data = try? JSONEncoder().encode(Array(newValue)) {
                UserDefaults.standard.set(data, forKey: Self.onboardingPendingRemovalKey)
            }
        }
    }

    /// Writes the block, removing the pending adopted records too, and clears them once the write succeeds.
    private func startWrite(profiles: [Profile]) {
        let adopted = pendingOnboardingRemoval
        performWrite { [weak self] in
            try await HostsFileManager.shared.write(profiles: profiles, removingAdopted: adopted)
            if !adopted.isEmpty {
                self?.pendingOnboardingRemoval = []
            }
        }
    }

    /// Runs a write of /etc/hosts, keeping `isWritingHosts` on until every write and its diagnosis end.
    /// A connection the helper refuses or drops is diagnosed: a missing registration or an
    /// outdated helper raises the matching sheet, anything else the write-error alert.
    private func performWrite(_ write: @escaping @MainActor () async throws -> Void) {
        let id = UUID()
        isWritingHosts = true
        lastWriteError = nil
        writeFailedOnHelper = false
        writesInFlight[id] = Task { @MainActor [weak self] in
            defer { self?.endWrite(id) }
            do {
                try await write()
                self?.lastWriteAt = Date()
            } catch {
                guard self?.isQuitting == false else { return }
                await self?.reportWriteFailure(error)
            }
        }
    }

    private func endWrite(_ id: UUID) {
        writesInFlight[id] = nil
        isWritingHosts = !writesInFlight.isEmpty
    }

    /// Shows a failed write: a connection the helper refuses or drops is diagnosed first.
    @MainActor
    private func reportWriteFailure(_ error: Error) async {
        switch error {
        case HostFlowClientError.connectionFailed:
            let diagnosis = await HelperInstaller.shared.diagnose()
            // The quit may have started while the diagnosis ran.
            guard !isQuitting else { return }
            switch diagnosis {
            case .notRegistered:
                helperPrompt = .install
                writeFailedOnHelper = true
            case .outdated:
                helperPrompt = .update
                writeFailedOnHelper = true
            case .refused: lastWriteError = HostFlowClientError.refused.localizedDescription
            }
        default:
            lastWriteError = error.localizedDescription
        }
    }

    func seedIfNeeded(context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Profile>())) ?? 0
        guard count == 0 else { return }

        let profile = Profile(name: String(localized: "profile.seed.default.name"), order: 0, isReadOnly: true)
        profile.isActive = true
        context.insert(profile)

        let systemEntries: [ParsedHostRecord]
        do {
            systemEntries = try HostsFileParser.parseSystemHosts().filter(SystemHostEntries.isSystem)
        } catch {
            print("HostFlow: seed could not read /etc/hosts — \(error.localizedDescription). Creating empty Default.")
            systemEntries = []
        }

        for entry in systemEntries {
            let record = HostRecord(ip: entry.ip, hostname: entry.hostname, profile: profile)
            record.isEnabled = entry.isEnabled
            context.insert(record)
        }

        try? context.save()
    }

    func syncDefaultFromFile(context: ModelContext) {
        let parsed: [ParsedHostRecord]
        do {
            let content = try HostsFileManager.shared.read()
            parsed = HostsFileParser.parseUnmanaged(content).filter(SystemHostEntries.isSystem)
        } catch {
            print("HostFlow: watcher could not read /etc/hosts — \(error.localizedDescription)")
            return
        }

        let descriptor = FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == true })
        guard let defaultProfile = (try? context.fetch(descriptor))?.first else { return }

        struct Key: Hashable { let ip: String; let hostname: String }
        var existing: [Key: HostRecord] = [:]
        for record in defaultProfile.records {
            existing[Key(ip: record.ip, hostname: record.hostname)] = record
        }

        var seen = Set<Key>()
        var changed = false
        for entry in parsed {
            let key = Key(ip: entry.ip, hostname: entry.hostname)
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            if let record = existing[key] {
                if record.isEnabled != entry.isEnabled {
                    record.isEnabled = entry.isEnabled
                    changed = true
                }
            } else {
                let record = HostRecord(ip: entry.ip, hostname: entry.hostname, profile: defaultProfile)
                record.isEnabled = entry.isEnabled
                context.insert(record)
                changed = true
            }
        }

        for (key, record) in existing where !seen.contains(key) {
            context.delete(record)
            changed = true
        }

        if changed {
            try? context.save()
        }
    }

    func scheduleWrite(context: ModelContext) {
        writeDebouncer?.cancel()
        writeDebouncer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.debounceInterval)
            guard !Task.isCancelled else { return }
            self?.writeDebouncer = nil
            self?.writeHostsImmediate(context: context)
        }
    }

    func writeHosts(context: ModelContext) {
        writeDebouncer?.cancel()
        writeDebouncer = nil
        writeHostsImmediate(context: context)
    }

    /// Whether quitting now would drop a scheduled write or cut one in progress.
    var hasWriteToFlush: Bool { writeDebouncer != nil || !writesInFlight.isEmpty }

    /// Starts the scheduled write at once and waits for every write in progress, again until none
    /// is left, so that a change made while the quit waits is written too. The app is quitting:
    /// a missing helper skips the write, and a failure shows nothing.
    @MainActor
    func flushBeforeQuit(context: ModelContext) async {
        isQuitting = true
        while hasWriteToFlush {
            if writeDebouncer != nil {
                writeDebouncer?.cancel()
                writeDebouncer = nil
                HelperInstaller.shared.refreshStatus()
                if HelperInstaller.shared.isInstalled,
                   let profiles = try? context.fetch(FetchDescriptor<Profile>()) {
                    startWrite(profiles: profiles)
                }
            }
            for write in Array(writesInFlight.values) {
                await write.value
            }
        }
    }

    func resetManagedBlock(context: ModelContext) {
        writeDebouncer?.cancel()
        writeDebouncer = nil

        let userProfiles = (try? context.fetch(
            FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == false })
        )) ?? []
        for profile in userProfiles {
            context.delete(profile)
        }

        let defaultProfile = (try? context.fetch(
            FetchDescriptor<Profile>(predicate: #Predicate { $0.isReadOnly == true })
        ))?.first
        defaultProfile?.isActive = true

        try? context.save()
        // The adopted records lived in the profiles just deleted, so their lines stay outside the block.
        pendingOnboardingRemoval = []

        HelperInstaller.shared.refreshStatus()
        if !HelperInstaller.shared.isInstalled {
            helperPrompt = .install
            return
        }

        performWrite {
            try await HostsFileManager.shared.removeManagedBlock()
        }
    }

    func applyOnLaunch(context: ModelContext) {
        HelperInstaller.shared.refreshStatus()
        guard HelperInstaller.shared.isInstalled else { return }
        let descriptor = FetchDescriptor<Profile>()
        guard let profiles = try? context.fetch(descriptor) else { return }
        startWrite(profiles: profiles)
    }

    private func writeHostsImmediate(context: ModelContext) {
        HelperInstaller.shared.refreshStatus()
        if !HelperInstaller.shared.isInstalled {
            if !isQuitting { helperPrompt = .install }
            return
        }
        let descriptor = FetchDescriptor<Profile>()
        guard let profiles = try? context.fetch(descriptor) else { return }
        startWrite(profiles: profiles)
    }
}
