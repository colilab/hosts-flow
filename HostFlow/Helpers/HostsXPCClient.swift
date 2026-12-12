import Foundation

@Observable
final class HostsXPCClient {
    static let shared = HostsXPCClient()

    private var connection: NSXPCConnection?
    private let queue = DispatchQueue(label: "com.colilab.hostflow.xpc-client")

    private init() {}

    /// How long a request may wait for the helper's reply before it is reported as failed.
    private static let replyTimeout: Duration = .seconds(10)

    /// Sends the new content of /etc/hosts to the helper. A connection the helper refuses, or one
    /// that breaks, throws `HostFlowClientError.connectionFailed`; no reply within `replyTimeout`
    /// throws `HostFlowClientError.timedOut`. Errors the helper replies with are thrown as they are.
    func writeHosts(_ content: String) async throws {
        let conn = try connect()
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let once = ResumeOnce()
                let timeout = Task {
                    try? await Task.sleep(for: Self.replyTimeout)
                    guard !Task.isCancelled else { return }
                    let timedOut = once.run { continuation.resume(throwing: HostFlowClientError.timedOut) }
                    // The helper may still be stuck on this connection: drop it so the next write starts afresh.
                    if timedOut { conn.invalidate() }
                }
                let proxy = conn.remoteObjectProxyWithErrorHandler { error in
                    timeout.cancel()
                    once.run { continuation.resume(throwing: error) }
                } as? HostFlowHelperProtocol
                guard let proxy else {
                    timeout.cancel()
                    once.run { continuation.resume(throwing: HostFlowClientError.connectionFailed) }
                    return
                }
                proxy.writeHosts(content: content) { error in
                    timeout.cancel()
                    once.run {
                        if let error {
                            continuation.resume(throwing: error)
                        } else {
                            continuation.resume()
                        }
                    }
                }
            }
        } catch {
            throw Self.clientError(for: error)
        }
    }

    /// An XPC connection error means the helper refused the caller, is not registered or went away:
    /// the caller tells these apart with `HelperInstaller.diagnose()`.
    private static func clientError(for error: Error) -> Error {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain,
           nsError.code == NSXPCConnectionInvalid || nsError.code == NSXPCConnectionInterrupted {
            return HostFlowClientError.connectionFailed
        }
        return error
    }

    func invalidate() {
        queue.sync {
            connection?.invalidate()
            connection = nil
        }
    }

    private func connect() throws -> NSXPCConnection {
        try queue.sync {
            if connection == nil {
                let conn = NSXPCConnection(machServiceName: HostFlowHelperConstants.machServiceName, options: .privileged)
                conn.remoteObjectInterface = NSXPCInterface(with: HostFlowHelperProtocol.self)
                conn.invalidationHandler = { [weak self] in
                    self?.queue.async { self?.connection = nil }
                }
                conn.interruptionHandler = { [weak self] in
                    self?.queue.async { self?.connection = nil }
                }
                conn.resume()
                connection = conn
            }
            guard let conn = connection else {
                throw HostFlowClientError.connectionFailed
            }
            return conn
        }
    }
}

private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    /// Runs `block` only on the first call; returns whether it ran.
    @discardableResult
    func run(_ block: () -> Void) -> Bool {
        lock.lock()
        let go = !done
        done = true
        lock.unlock()
        if go { block() }
        return go
    }
}

enum HostFlowClientError: LocalizedError {
    case connectionFailed
    case helperNotInstalled
    /// The helper is registered and is the one bundled with the app, yet it refused the connection.
    case refused
    case timedOut

    var errorDescription: String? {
        switch self {
        case .connectionFailed: "Could not connect to the privileged helper."
        case .helperNotInstalled: "The privileged helper is not installed."
        case .refused: String(localized: "error.client.refused")
        case .timedOut: String(localized: "error.client.timeout")
        }
    }
}
