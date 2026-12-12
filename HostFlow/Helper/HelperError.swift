import Foundation

enum HelperError: Int, Error {
    case unauthorizedCaller = 1
    case manifestMissing = 2
    case manifestInvalid = 3
    case writeFailed = 4
}

/// English texts for the daemon's own logs: the app shows its catalog text for each code.
extension HelperError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .unauthorizedCaller: return "Caller is not authorized."
        case .manifestMissing: return "The authorization manifest is missing from the app bundle."
        case .manifestInvalid: return "The authorization manifest signature is invalid."
        case .writeFailed: return "Failed to write /etc/hosts."
        }
    }
}

extension HelperError: CustomNSError {
    static var errorDomain: String { HostFlowHelperConstants.errorDomain }
    var errorCode: Int { rawValue }
    var errorUserInfo: [String: Any] { [NSLocalizedDescriptionKey: errorDescription ?? ""] }
}
