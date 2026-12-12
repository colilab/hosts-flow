import Foundation

struct HostsFileContent {
    let preBlock: String
    let block: String?
    let postBlock: String
}

enum HostsFileError: LocalizedError {
    case notReadable
    case malformedBlock
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .notReadable: AppLocalization.string("error.hosts.not_readable")
        case .malformedBlock: AppLocalization.string("error.hosts.malformed_block")
        case .encodingFailed: AppLocalization.string("error.hosts.encoding_failed")
        }
    }
}

final class HostsFileManager {

    static let shared = HostsFileManager()
    private init() {}

    /// True when a profile with this name would write a header line that reads as a block marker
    /// (`# --- Host Flow End ---`), which would make every later write cut the block in the wrong place.
    static func profileNameCollidesWithMarker(_ name: String) -> Bool {
        let header = "# --- \(name) ---".lowercased()
        return header == shared.blockStart.lowercased() || header == shared.blockEnd.lowercased()
    }

    private let hostsPath = "/etc/hosts"
    private let blockStart = "# --- Host Flow Start ---"
    private let blockEnd   = "# --- Host Flow End ---"
    private let warningLine1 = "# DO NOT EDIT MANUALLY — managed by Host Flow.app"
    private let warningLine2 = "# Changes inside this block will be overwritten on the next sync."

    func read() throws -> HostsFileContent {
        let raw = try readRaw()
        return try parse(raw)
    }

    /// Writes the block of the active user profiles, or removes the block when none is active.
    /// `adopted` holds the records the first-run wizard adopted, which are also removed from outside the block.
    func write(profiles: [Profile], removingAdopted adopted: Set<ParsedHostRecord> = []) async throws {
        var current = try readRaw()
        if !adopted.isEmpty {
            current = Self.removingAdopted(from: current, adopted: adopted)
        }
        let updated = replaceBlock(in: current, with: buildBlock(from: profiles))
        try await HostsXPCClient.shared.writeHosts(updated)
    }

    func formatProfile(_ profile: Profile) -> String {
        var lines = ["# \(profile.name)"]
        for record in profile.records {
            if record.isEnabled {
                lines.append("\(record.ip) \(record.hostname)")
            } else {
                lines.append("# \(record.ip) \(record.hostname)")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func hasManagedBlock() -> Bool {
        guard let raw = try? readRaw() else { return false }
        let lines = raw.components(separatedBy: "\n")
        return lines.contains(blockStart) && lines.contains(blockEnd)
    }

    func removeManagedBlock() async throws {
        let current = try readRaw()
        try await HostsXPCClient.shared.writeHosts(replaceBlock(in: current, with: nil))
    }

    private enum MarkerLayout {
        case none
        case valid(start: Int, end: Int)
        case broken
    }

    /// A block is valid only with exactly one opening and one closing marker line, in that order.
    private func markerLayout(of lines: [String]) -> MarkerLayout {
        let starts = lines.indices.filter { lines[$0] == blockStart }
        let ends = lines.indices.filter { lines[$0] == blockEnd }
        if starts.isEmpty && ends.isEmpty { return .none }
        if starts.count == 1, ends.count == 1, starts[0] < ends[0] {
            return .valid(start: starts[0], end: ends[0])
        }
        return .broken
    }

    private func readRaw() throws -> String {
        guard FileManager.default.isReadableFile(atPath: hostsPath) else {
            throw HostsFileError.notReadable
        }
        do {
            return try String(contentsOfFile: hostsPath, encoding: .utf8)
        } catch {
            throw HostsFileError.encodingFailed
        }
    }

    /// Splits the file around its block; any marker layout other than one valid pair is malformed.
    private func parse(_ content: String) throws -> HostsFileContent {
        let lines = content.components(separatedBy: "\n")
        switch markerLayout(of: lines) {
        case .none:
            return HostsFileContent(preBlock: content, block: nil, postBlock: "")
        case let .valid(start, end):
            return HostsFileContent(
                preBlock: lines[..<start].joined(separator: "\n"),
                block: lines[(start + 1)..<end].joined(separator: "\n"),
                postBlock: lines[(end + 1)...].joined(separator: "\n")
            )
        case .broken:
            throw HostsFileError.malformedBlock
        }
    }

    /// The managed block, or nil when no user profile is active and the block must be removed.
    private func buildBlock(from profiles: [Profile]) -> String? {
        let activeProfiles = profiles
            .filter { $0.isActive && !$0.isReadOnly }
            .sorted { $0.order < $1.order }
        guard !activeProfiles.isEmpty else { return nil }
        var lines = [blockStart, warningLine1, warningLine2]
        for profile in activeProfiles {
            lines.append("")
            lines.append("# --- \(profile.name) ---")
            for record in profile.records {
                if record.isEnabled {
                    lines.append("\(record.ip) \(record.hostname)")
                } else {
                    lines.append("# \(record.ip) \(record.hostname)")
                }
            }
        }
        lines.append(blockEnd)
        return lines.joined(separator: "\n")
    }

    /// Removes the adopted records from the lines outside a valid block: from each line that gives
    /// records under the wizard's rules, the hostnames whose IP, hostname and enabled state match an
    /// adopted record. A line left without hostnames goes; any other line stays as it is.
    static func removingAdopted(from content: String, adopted: Set<ParsedHostRecord>) -> String {
        let manager = shared
        let lines = content.components(separatedBy: "\n")
        // The lines of a block, valid or broken (first to last marker), are never removed here:
        // a broken block is disarmed by `replaceBlock`, which deletes nothing but the markers.
        var block: ClosedRange<Int>?
        switch manager.markerLayout(of: lines) {
        case let .valid(start, end):
            block = start...end
        case .broken:
            let markers = lines.indices.filter { lines[$0] == manager.blockStart || lines[$0] == manager.blockEnd }
            if let first = markers.first, let last = markers.last {
                block = first...last
            }
        case .none:
            break
        }
        var result: [String] = []
        for (index, rawLine) in lines.enumerated() {
            if block?.contains(index) == true || rawLine == manager.blockStart || rawLine == manager.blockEnd {
                result.append(rawLine)
                continue
            }
            guard let line = HostsFileParser.hostLine(rawLine, strictComments: true) else {
                result.append(rawLine)
                continue
            }
            let kept = line.hostnames.filter {
                !adopted.contains(ParsedHostRecord(ip: line.ip, hostname: $0, isEnabled: !line.isCommented))
            }
            if kept.isEmpty { continue }
            if kept.count == line.hostnames.count {
                result.append(rawLine)
                continue
            }
            let prefix = line.isCommented ? "# " : ""
            let suffix = line.trail.isEmpty ? "" : " \(line.trail)"
            result.append("\(prefix)\(line.ip) \(kept.joined(separator: " "))\(suffix)")
        }
        return result.joined(separator: "\n")
    }

    /// Drops every marker line and comments out the records left under a profile header
    /// (`# --- <name> ---`, up to the next blank or marker line), so the hosts of a broken block
    /// stop resolving instead of living on outside the block. No line is deleted but the markers.
    private func disarmBrokenBlock(_ lines: [String]) -> [String] {
        var result: [String] = []
        var underHeader = false
        for line in lines {
            if line == blockStart || line == blockEnd {
                underHeader = false
                continue
            }
            if line.hasPrefix("# --- ") && line.hasSuffix(" ---") {
                underHeader = true
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                underHeader = false
            } else if underHeader && !line.hasPrefix("#") {
                result.append("# " + line)
                continue
            }
            result.append(line)
        }
        return result
    }

    /// Puts `block` in place of a valid block, or removes the block when `block` is nil.
    /// With misplaced markers (reversed, orphaned, repeated) the broken block is disarmed first.
    private func replaceBlock(in content: String, with block: String?) -> String {
        var lines = content.components(separatedBy: "\n")
        let blockLines = block?.components(separatedBy: "\n")

        switch markerLayout(of: lines) {
        case let .valid(start, end):
            if let blockLines {
                lines.replaceSubrange(start...end, with: blockLines)
            } else {
                let removeFrom = start > 0 && lines[start - 1].isEmpty ? start - 1 : start
                lines.removeSubrange(removeFrom...end)
            }
            return lines.joined(separator: "\n")
        case .broken:
            lines = disarmBrokenBlock(lines)
        case .none:
            break
        }

        if let blockLines {
            lines.append("")
            lines.append(contentsOf: blockLines)
        }
        return lines.joined(separator: "\n")
    }
}
