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
        case .notReadable: "Impossibile leggere /etc/hosts."
        case .malformedBlock: "Blocco /etc/hosts malformato (marker mancante o in ordine errato)."
        case .encodingFailed: "Encoding di /etc/hosts non valido (atteso UTF-8)."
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
    func write(profiles: [Profile]) async throws {
        let current = try readRaw()
        let updated = replaceBlock(in: current, with: buildBlock(from: profiles))
        try await HostsXPCClient.shared.writeHosts(updated)
    }

    func pruneUnmanagedKeepingSystem(profiles: [Profile]) async throws {
        let current = try readRaw()
        let pruned = pruneUnmanaged(current)
        let updated = replaceBlock(in: pruned, with: buildBlock(from: profiles))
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

    private func parse(_ content: String) throws -> HostsFileContent {
        let lines = content.components(separatedBy: "\n")
        let startIdx = lines.firstIndex(of: blockStart)
        let endIdx = lines.firstIndex(of: blockEnd)

        switch (startIdx, endIdx) {
        case (nil, nil):
            return HostsFileContent(preBlock: content, block: nil, postBlock: "")

        case let (start?, end?) where start < end:
            let preLines = lines[..<start]
            let blockLines = lines[(start + 1)..<end]
            let postLines = (end + 1) < lines.count ? lines[(end + 1)...] : lines[lines.endIndex..<lines.endIndex]
            return HostsFileContent(
                preBlock: preLines.joined(separator: "\n"),
                block: blockLines.joined(separator: "\n"),
                postBlock: postLines.joined(separator: "\n")
            )

        default:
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

    private func pruneUnmanaged(_ content: String) -> String {
        var inBlock = false
        var resultLines: [String] = []
        for rawLine in content.components(separatedBy: "\n") {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed == blockStart {
                inBlock = true
                resultLines.append(rawLine)
                continue
            }
            if trimmed == blockEnd {
                inBlock = false
                resultLines.append(rawLine)
                continue
            }
            if inBlock {
                resultLines.append(rawLine)
                continue
            }
            if let sanitized = sanitizeUnmanagedLine(rawLine) {
                resultLines.append(sanitized)
            }
        }
        return resultLines.joined(separator: "\n")
    }

    private func sanitizeUnmanagedLine(_ rawLine: String) -> String? {
        let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return rawLine }

        let isCommented = trimmed.hasPrefix("#")
        let payload = isCommented
            ? String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            : trimmed

        let body: String
        let trail: String
        if let hashIdx = payload.firstIndex(of: "#") {
            body = String(payload[..<hashIdx]).trimmingCharacters(in: .whitespaces)
            trail = String(payload[hashIdx...])
        } else {
            body = payload
            trail = ""
        }

        guard !body.isEmpty else { return rawLine }

        let tokens = body.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard tokens.count >= 2, HostValidator.isValidIP(tokens[0]) else {
            return rawLine
        }

        let ip = tokens[0]
        let hostnames = Array(tokens.dropFirst())
        let kept = hostnames.filter { SystemHostEntries.isSystem(ip: ip, hostname: $0) }

        if kept.isEmpty {
            return nil
        }
        if kept.count == hostnames.count {
            return rawLine
        }

        let prefix = isCommented ? "# " : ""
        let suffix = trail.isEmpty ? "" : " \(trail)"
        return "\(prefix)\(ip) \(kept.joined(separator: " "))\(suffix)"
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
