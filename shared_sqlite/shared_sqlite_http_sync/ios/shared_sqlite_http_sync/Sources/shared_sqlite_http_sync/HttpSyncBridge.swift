import Foundation

/// The Swift API that Dart calls directly through FFIgen bindings.
///
/// Every method returns immediately and answers with the caller's `id`. This is
/// an implementation detail of the plugin. Native code should use `HttpSync`.
@objc(HttpSyncBridge)
public final class HttpSyncBridge: NSObject {
    /// Receives the caller's `id`, the result and the error message.
    public typealias Reply = (Int64, NSString?, NSString?) -> Void

    private static let queue = DispatchQueue(
        label: "dev.nesmin.shared_sqlite.http_sync.calls", attributes: .concurrent
    )
    private let reply: Reply

    @objc public init(reply: @escaping Reply) {
        self.reply = reply
    }

    @objc public func start(id: Int64, name: String, plan: String) {
        run(id) {
            let values = try JSONSerialization.jsonObject(with: Data(plan.utf8))
            try HttpSync.shared.start(name, values as? [String: Any] ?? [:])
            return nil
        }
    }

    @objc public func sync(id: Int64, name: String, automatic: Bool) {
        run(id) {
            HttpSync.shared.run(name, pull: true, automatic: automatic)
            return nil
        }
    }

    @objc public func stop(id: Int64, name: String) {
        run(id) {
            HttpSync.shared.stop(name)
            return nil
        }
    }

    @objc public func tokens(id: Int64, name: String) {
        run(id) {
            guard let auth = HttpSync.shared.plan(name)?.values["auth"] as? [String: Any] else {
                return nil
            }
            return String(decoding: try JSONSerialization.data(withJSONObject: auth), as: UTF8.self)
        }
    }

    private func run(_ id: Int64, _ action: @escaping () throws -> String?) {
        Self.queue.async { [reply] in
            do {
                reply(id, try action() as NSString?, nil)
            } catch {
                reply(id, nil, "\(error)" as NSString)
            }
        }
    }
}
