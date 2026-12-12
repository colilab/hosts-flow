import Foundation
import SwiftUI

enum ImportJSONError: LocalizedError {
    case readFailed(String)
    case invalidFormat
    case unsupportedVersion(found: Int, max: Int)

    var errorDescription: String? {
        switch self {
        case .readFailed(let reason):
            return String(format: String(localized: "error.import.read_failed"), reason)
        case .invalidFormat:
            return String(localized: "error.import.json.invalid")
        case .unsupportedVersion(let found, let max):
            return String(format: String(localized: "error.import.json.unsupported_version"), found, max)
        }
    }
}

struct ImportJSONResult: Identifiable {
    let id = UUID()
    /// The archive as it will be imported: names cleaned, invalid records dropped.
    let payload: ExportPayload
    /// Records dropped because their IP or hostname is not valid.
    let skippedRecordCount: Int

    var profileCount: Int { payload.profiles.count }
    var recordCount: Int { payload.profiles.reduce(0) { $0 + $1.records.count } }
}

enum ImportMode: String, CaseIterable, Identifiable {
    case merge
    case replace

    var id: String { rawValue }

    var labelKey: LocalizedStringKey {
        switch self {
        case .merge:   "import.json.mode.merge"
        case .replace: "import.json.mode.replace"
        }
    }

    var descriptionKey: LocalizedStringKey {
        switch self {
        case .merge:   "import.json.mode.merge.description"
        case .replace: "import.json.mode.replace.description"
        }
    }
}

enum ImportJSONService {

    static func parseFile(at url: URL) throws -> ImportJSONResult {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ImportJSONError.readFailed(error.localizedDescription)
        }
        return try parse(data: data)
    }

    static func parse(data: Data) throws -> ImportJSONResult {
        let payload: ExportPayload
        do {
            payload = try JSONDecoder().decode(ExportPayload.self, from: data)
        } catch {
            throw ImportJSONError.invalidFormat
        }

        guard payload.version >= 1 else {
            throw ImportJSONError.invalidFormat
        }
        guard payload.version <= ExportPayload.currentVersion else {
            throw ImportJSONError.unsupportedVersion(
                found: payload.version,
                max: ExportPayload.currentVersion
            )
        }

        return try sanitize(payload)
    }

    /// The archive goes into `/etc/hosts` once a profile is activated, so nothing in it is taken as it is:
    /// IPs and hostnames pass the same validation as a record added by hand, and profile names lose the
    /// control characters (new lines included) that would add lines to the managed block; a name whose
    /// block header would read as a marker makes the archive invalid.
    private static func sanitize(_ payload: ExportPayload) throws -> ImportJSONResult {
        var skipped = 0
        let profiles = try payload.profiles.map { profile in
            let name = cleanName(profile.name)
            guard !name.isEmpty, !HostsFileManager.profileNameCollidesWithMarker(name) else {
                throw ImportJSONError.invalidFormat
            }

            let records = profile.records.compactMap { record -> RecordExport? in
                let ip = record.ip.trimmingCharacters(in: .whitespaces)
                let hostname = record.hostname.trimmingCharacters(in: .whitespaces)
                guard HostValidator.validateRecord(ip: ip, hostname: hostname) == nil else {
                    skipped += 1
                    return nil
                }
                return RecordExport(ip: ip, hostname: hostname, isEnabled: record.isEnabled)
            }
            return ProfileExport(name: name, order: profile.order, records: records)
        }
        return ImportJSONResult(
            payload: ExportPayload(version: payload.version, profiles: profiles),
            skippedRecordCount: skipped
        )
    }

    private static func cleanName(_ name: String) -> String {
        let breaking = CharacterSet.controlCharacters.union(.newlines)
        let scalars = name.unicodeScalars.map { breaking.contains($0) ? " " : Character($0) }
        return String(scalars).trimmingCharacters(in: .whitespaces)
    }
}
