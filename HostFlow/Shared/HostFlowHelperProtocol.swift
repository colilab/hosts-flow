import Foundation

@objc public protocol HostFlowHelperProtocol {
    func writeHosts(content: String, reply: @escaping (Error?) -> Void)
}

public enum HostFlowHelperConstants {
    public static let machServiceName = "com.colilab.hostflow.helper"
    /// Domain of the errors the helper replies with; the app maps their codes to its own messages.
    public static let errorDomain = "com.colilab.hostflow.helper"
}
