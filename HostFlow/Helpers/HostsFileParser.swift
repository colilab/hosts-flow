import Foundation

struct ParsedHostRecord: Hashable, Codable {
    let ip: String
    let hostname: String
    let isEnabled: Bool
}

struct ClassifiedHosts {
    let system: [ParsedHostRecord]
    let custom: [ParsedHostRecord]
}

/// A hosts line that starts with a valid IP followed by at least one word, split into its parts.
struct HostLine {
    let isCommented: Bool
    let ip: String
    /// Every word after the IP, valid hostnames or not, in file order.
    let hostnames: [String]
    /// The text from the `#` that follows the hostnames, or empty.
    let trail: String
}

enum HostsFileParser {

    static func parseSystemHosts() throws -> [ParsedHostRecord] {
        let content = try HostsFileManager.shared.read()
        return parseUnmanaged(content)
    }

    /// The records outside the managed block as the first-run wizard reads them:
    /// a commented line that reads as prose gives no record.
    static func parseSystemHostsClassified() throws -> ClassifiedHosts {
        let content = try HostsFileManager.shared.read()
        let records = parseUnmanaged(content, strictComments: true)
        var system: [ParsedHostRecord] = []
        var custom: [ParsedHostRecord] = []
        for record in records {
            if SystemHostEntries.isSystem(record) {
                system.append(record)
            } else {
                custom.append(record)
            }
        }
        return ClassifiedHosts(system: system, custom: custom)
    }

    static func parseUnmanaged(_ content: HostsFileContent, strictComments: Bool = false) -> [ParsedHostRecord] {
        let unmanaged = [content.preBlock, content.postBlock]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        return parse(unmanaged, strictComments: strictComments)
    }

    /// With `strictComments`, a commented line gives records only when every word after the IP is a
    /// valid hostname with a dot or a system hostname, so that `# 10.0.0.1 is my router` stays a comment.
    static func parse(_ content: String, strictComments: Bool = false) -> [ParsedHostRecord] {
        var result: [ParsedHostRecord] = []
        for rawLine in content.components(separatedBy: "\n") {
            guard let line = hostLine(rawLine, strictComments: strictComments) else { continue }
            for hostname in line.hostnames where HostValidator.isValidHostname(hostname) {
                result.append(ParsedHostRecord(ip: line.ip, hostname: hostname, isEnabled: !line.isCommented))
            }
        }
        return result
    }

    /// The parts of a line that can give records, or nil for blank lines, comments and lines
    /// that do not start with a valid IP followed by a word.
    static func hostLine(_ rawLine: String, strictComments: Bool) -> HostLine? {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return nil }

        let isCommented = line.hasPrefix("#")
        let payload = isCommented
            ? String(line.dropFirst()).trimmingCharacters(in: .whitespaces)
            : line

        let body: String
        let trail: String
        if let hashIdx = payload.firstIndex(of: "#") {
            body = String(payload[..<hashIdx]).trimmingCharacters(in: .whitespaces)
            trail = String(payload[hashIdx...])
        } else {
            body = payload
            trail = ""
        }

        let tokens = body.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard tokens.count >= 2, HostValidator.isValidIP(tokens[0]) else { return nil }

        let hostnames = Array(tokens.dropFirst())
        if isCommented && strictComments && !hostnames.allSatisfy(isRecordLikeHostname) {
            return nil
        }
        return HostLine(isCommented: isCommented, ip: tokens[0], hostnames: hostnames, trail: trail)
    }

    private static func isRecordLikeHostname(_ word: String) -> Bool {
        guard HostValidator.isValidHostname(word) else { return false }
        return word.contains(".") || SystemHostEntries.isSystemHostname(word)
    }
}
