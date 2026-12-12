import Foundation
import ServiceManagement

enum HelperInstallerError: LocalizedError {
    case bundleResourceMissing(String)
    case authorizationFailed(OSStatus)
    case scriptFailed(Int32, String)

    var errorDescription: String? {
        switch self {
        case .bundleResourceMissing(let path):
            return String(format: String(localized: "error.installer.bundle_missing"), path)
        case .authorizationFailed(let status):
            return String(format: String(localized: "error.installer.authorization_failed"), Int(status))
        case .scriptFailed(let code, let stderr):
            let trimmed = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            let suffix = trimmed.isEmpty ? "" : ": \(trimmed)"
            return String(format: String(localized: "error.installer.script_failed"), Int(code), suffix)
        }
    }
}

enum HelperStatus {
    case notInstalled
    case installed
    case error(Error)

    var isInstalled: Bool {
        if case .installed = self { return true }
        return false
    }
}

/// Why a connection to the helper failed, as `HelperInstaller.diagnose()` finds it.
enum HelperDiagnosis {
    /// The helper's files or its launchd registration are missing: it has to be installed.
    case notRegistered
    /// The installed helper differs from the one bundled with this app, e.g. after an app update.
    case outdated
    /// The installed helper is the bundled one, yet it refused the connection.
    case refused
}

@Observable
final class HelperInstaller {
    static let shared = HelperInstaller()

    private let helperLabel = "com.colilab.hostflow.helper"
    private let installedHelperPath = "/Library/PrivilegedHelperTools/com.colilab.hostflow.helper"
    private let installedPlistPath = "/Library/LaunchDaemons/com.colilab.hostflow.helper.plist"

    private(set) var status: HelperStatus = .notInstalled

    var isInstalled: Bool { status.isInstalled }

    private var bundledLaunchDaemons: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Library/LaunchDaemons", isDirectory: true)
    }

    private init() {
        refreshStatus()
    }

    /// Fast, side-effect-free check used on the hosts-write hot path
    /// (`ProfileStore`): only verifies the two privileged files exist. Does not
    /// spawn a subprocess, so it must not be relied on to detect a "ghost"
    /// launchd registration — use `refreshStatusVerified()` for that.
    func refreshStatus() {
        status = filesExist() ? .installed : .notInstalled
    }

    /// Authoritative status: the files must exist *and* the daemon must be
    /// registered with launchd. Awaits `launchctl print` off the main thread, so it is
    /// only used off the write hot path (install result, Settings, diagnosis of a failed write).
    @MainActor
    func refreshStatusVerified() async {
        let registered = await Self.isRegistered(label: helperLabel)
        status = (filesExist() && registered) ? .installed : .notInstalled
    }

    /// Tells why a connection to the helper failed: not registered, an installed helper
    /// other than the bundled one (it trusts another key or an older build), or a refusal.
    @MainActor
    func diagnose() async -> HelperDiagnosis {
        await refreshStatusVerified()
        guard isInstalled else { return .notRegistered }
        let bundled = bundledLaunchDaemons.appendingPathComponent(helperLabel).path
        let installed = installedHelperPath
        guard FileManager.default.fileExists(atPath: bundled) else { return .refused }
        let identical = await Task.detached {
            FileManager.default.contentsEqual(atPath: bundled, andPath: installed)
        }.value
        return identical ? .refused : .outdated
    }

    private func filesExist() -> Bool {
        FileManager.default.fileExists(atPath: installedPlistPath)
            && FileManager.default.fileExists(atPath: installedHelperPath)
    }

    /// Whether launchd currently has the helper's service registered in the
    /// system domain. `launchctl print system/<label>` exits 0 when the service
    /// is bootstrapped, non-zero otherwise. Does not require privileges.
    private static func isRegistered(label: String) async -> Bool {
        let result = try? await runProcess("/bin/launchctl", arguments: ["print", "system/\(label)"])
        return result?.status == 0
    }

    @MainActor
    func install() async throws {
        do {
            let launchDaemons = bundledLaunchDaemons
            let bundledHelper = launchDaemons.appendingPathComponent(helperLabel)
            let bundledPlist = launchDaemons.appendingPathComponent("\(helperLabel).plist")

            guard FileManager.default.fileExists(atPath: bundledHelper.path) else {
                throw HelperInstallerError.bundleResourceMissing(bundledHelper.path)
            }
            guard FileManager.default.fileExists(atPath: bundledPlist.path) else {
                throw HelperInstallerError.bundleResourceMissing(bundledPlist.path)
            }

            // Idempotent against a "ghost" registration left by a previous version
            // (brew uninstall removes the .app but never boots out the daemon nor
            // deletes /Library/LaunchDaemons + /Library/PrivilegedHelperTools).
            //
            //  1. bootout by LABEL — booting out by plist path is a no-op when the
            //     on-disk plist no longer matches what launchd has registered,
            //     which leaves the stale service loaded and makes the later
            //     bootstrap fail with "5: Input/output error".
            //  2. wait (bounded) until launchctl no longer reports the service, so
            //     the old helper process has exited before we overwrite its binary
            //     (overwriting a running, mapped executable yields ETXTBSY/EIO).
            //  3. copy + chown + chmod, forced so it also fixes files left with
            //     wrong ownership/permissions by an earlier failed attempt.
            //  4. bootstrap, then verify the service is actually registered — a
            //     silent bootstrap failure must surface as a script error.
            let label = helperLabel
            let script = """
            set -e
            launchctl bootout system/\(label) 2>/dev/null || true
            for _ in $(seq 1 15); do
                launchctl print system/\(label) >/dev/null 2>&1 || break
                sleep 0.2
            done
            cp "\(bundledHelper.path)" "\(installedHelperPath)"
            chown root:wheel "\(installedHelperPath)"
            chmod 755 "\(installedHelperPath)"
            cp "\(bundledPlist.path)" "\(installedPlistPath)"
            chown root:wheel "\(installedPlistPath)"
            chmod 644 "\(installedPlistPath)"
            launchctl bootstrap system "\(installedPlistPath)"
            launchctl print system/\(label) >/dev/null 2>&1 || { echo "service not registered after bootstrap" >&2; exit 1; }
            """

            try await runPrivileged(script: script)
            await refreshStatusVerified()
        } catch {
            status = .error(error)
            throw error
        }
    }

    @MainActor
    func uninstall() async throws {
        let script = """
        launchctl bootout system/\(helperLabel) 2>/dev/null || true
        rm -f "\(installedHelperPath)"
        rm -f "\(installedPlistPath)"
        """
        do {
            try await runPrivileged(script: script)
            status = .notInstalled
        } catch {
            status = .error(error)
            throw error
        }
    }

    /// Runs `script` as root through the macOS administrator dialog. The script reaches
    /// AppleScript as an `argv` item, i.e. as data: it is never spliced into AppleScript
    /// source, so it needs no escaping. No custom prompt: macOS 27 ignores `with prompt`.
    private func runPrivileged(script: String) async throws {
        let result = try await Self.runProcess("/usr/bin/osascript", arguments: [
            "-e", "on run argv",
            "-e", "do shell script (item 1 of argv) with administrator privileges",
            "-e", "end run",
            script,
        ])
        if result.status != 0 {
            throw HelperInstallerError.scriptFailed(result.status, result.stderr)
        }
    }

    /// Runs a process and awaits its exit through `terminationHandler`, so no thread
    /// (least of all the main one) is blocked while it runs — e.g. while the administrator
    /// dialog is open.
    private static func runProcess(_ path: String, arguments: [String]) async throws -> (status: Int32, stderr: String) {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            let stderr = Pipe()
            process.standardError = stderr
            process.standardOutput = FileHandle.nullDevice
            process.terminationHandler = { finished in
                let data = stderr.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: (finished.terminationStatus, String(data: data, encoding: .utf8) ?? ""))
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }
}
