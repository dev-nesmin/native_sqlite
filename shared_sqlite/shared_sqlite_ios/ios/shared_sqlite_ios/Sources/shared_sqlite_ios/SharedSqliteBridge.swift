import Flutter
import Foundation

/// The Swift API that Dart calls directly through FFIgen bindings.
///
/// Every method returns immediately: the work runs on a serial queue of the
/// named database, and `reply` receives the encoded result on that queue. SQL
/// values and rows cross as standard message codec bytes, so a query costs one
/// native call regardless of its size.
///
/// This is an implementation detail of the plugin. Native code should use
/// `SharedSqliteManager`.
@objc(SharedSqliteBridge)
public final class SharedSqliteBridge: NSObject {
    /// Receives the caller's `id` and the encoded reply, or with the id
    /// `changeEvent` the name and tables of a change made outside this bridge.
    public typealias Reply = (Int64, Data) -> Void

    private static let manager = SharedSqliteManager.shared
    private static let codec = FlutterStandardMessageCodec.sharedInstance()
    private static let lock = NSLock()
    private static var queues: [String: DispatchQueue] = [:]

    /// Reply id of change events; calls use ids from zero.
    static let changeEvent: Int64 = -1

    /// Marks the thread that runs a bridge's own work, which Dart already
    /// knows about.
    private static let ownerKey = "dev.nesmin.shared_sqlite.bridge.owner"

    private let reply: Reply
    fileprivate let isolate = IsolateLifetime()

    @objc public init(reply: @escaping Reply) {
        self.reply = reply
        super.init()
        Self.manager.addChangeListener(self)
    }

    @objc public func openDatabase(id: Int64, name: String, config: Data) {
        run(id, name) {
            try Self.manager.openDatabase(config: Self.databaseConfig(Self.decode(config)))
        }
    }

    @objc public func closeDatabase(id: Int64, name: String) {
        run(id, name) { try Self.manager.closeDatabase(name: name) }
    }

    @objc public func execute(id: Int64, name: String, sql: String,
                              arguments: Data?, transactionId: String?) {
        run(id, name, waits: transactionId == nil, sql: sql) {
            try Self.manager.execute(
                name: name, sql: sql, arguments: Self.decodeList(arguments),
                transactionId: transactionId
            )
        }
    }

    @objc public func executeInsert(id: Int64, name: String, sql: String,
                                    arguments: Data?, transactionId: String?) {
        run(id, name, waits: transactionId == nil, sql: sql) {
            try Self.manager.executeInsert(
                name: name, sql: sql, arguments: Self.decodeList(arguments),
                transactionId: transactionId
            )
        }
    }

    @objc public func query(id: Int64, name: String, sql: String,
                            arguments: Data?, transactionId: String?) {
        run(id, name, waits: transactionId == nil, sql: sql) {
            Self.queryReply(try Self.manager.query(
                name: name, sql: sql, arguments: Self.decodeList(arguments),
                transactionId: transactionId
            ))
        }
    }

    @objc public func insert(id: Int64, name: String, table: String,
                             values: Data, transactionId: String?) {
        run(id, name, waits: transactionId == nil) {
            try Self.manager.insert(
                name: name, table: table, values: Self.decodeMap(values),
                transactionId: transactionId
            )
        }
    }

    @objc public func update(id: Int64, name: String, table: String, values: Data,
                             whereClause: String?, whereArgs: Data?,
                             transactionId: String?) {
        run(id, name, waits: transactionId == nil) {
            try Self.manager.update(
                name: name, table: table, values: Self.decodeMap(values),
                whereClause: whereClause, whereArgs: Self.decodeList(whereArgs),
                transactionId: transactionId
            )
        }
    }

    @objc public func delete(id: Int64, name: String, table: String,
                             whereClause: String?, whereArgs: Data?,
                             transactionId: String?) {
        run(id, name, waits: transactionId == nil) {
            try Self.manager.delete(
                name: name, table: table, whereClause: whereClause,
                whereArgs: Self.decodeList(whereArgs), transactionId: transactionId
            )
        }
    }

    @objc public func beginTransaction(id: Int64, name: String, transactionId: String) {
        let isolate = self.isolate
        run(id, name, waits: true) {
            // The isolate may end while this call waits, or while it runs.
            if isolate.hasEnded { return () }
            try Self.manager.beginTransaction(
                name: name, transactionId: transactionId, thread: nil, owner: isolate
            )
            if isolate.hasEnded { Self.manager.rollBackTransactions(of: isolate) }
            return ()
        }
    }

    @objc public func endTransaction(id: Int64, name: String, transactionId: String,
                                     commit: Bool) {
        run(id, name) {
            try Self.manager.endTransaction(
                name: name, transactionId: transactionId, commit: commit
            )
        }
    }

    @objc public func batch(id: Int64, name: String, operations: Data,
                            transactionId: String?) {
        run(id, name, waits: transactionId == nil) {
            try Self.manager.batch(name: name, operations: Self.batchOperations(operations),
                                   transactionId: transactionId)
                .map { value -> Any in
                    if let query = value as? [String: Any] { return Self.queryReply(query) }
                    return value
                }
        }
    }

    @objc public func encryptValues(id: Int64, name: String, values: Data) {
        run(id, name) {
            let cipher = try Self.manager.cipher(name: name)
            return try (Self.decodeList(values) ?? []).map { value -> Any in
                try cipher.encrypt(value).map(FlutterStandardTypedData.init(bytes:)) ?? NSNull()
            }
        }
    }

    @objc public func decryptValues(id: Int64, name: String, values: Data) {
        run(id, name) {
            let cipher = try Self.manager.cipher(name: name)
            let row = try (Self.decodeList(values) ?? []).map(cipher.decrypt)
            return Self.queryReply(["columns": [String](), "rows": [row]])
        }
    }

    @objc public func getDatabasePath(id: Int64, name: String, directory: String?,
                                      iosAppGroup: String?) {
        run(id, name) {
            try Self.manager.getDatabasePath(
                name: name, directory: directory, iosAppGroup: iosAppGroup
            )
        }
    }

    @objc public func databaseExists(id: Int64, name: String, directory: String?,
                                     iosAppGroup: String?) {
        run(id, name) {
            try Self.manager.databaseExists(
                name: name, directory: directory, iosAppGroup: iosAppGroup
            )
        }
    }

    @objc public func importDatabase(id: Int64, name: String, bytes: Data,
                                     directory: String?, iosAppGroup: String?,
                                     overwrite: Bool) {
        run(id, name) {
            try Self.manager.importDatabase(
                name: name, data: bytes, directory: directory,
                iosAppGroup: iosAppGroup, overwrite: overwrite
            )
        }
    }

    @objc public func exportDatabase(id: Int64, name: String) {
        run(id, name, waits: true) {
            FlutterStandardTypedData(bytes: try Self.manager.exportDatabase(name: name))
        }
    }

    @objc public func deleteDatabase(id: Int64, name: String, directory: String?,
                                     iosAppGroup: String?) {
        run(id, name) {
            try Self.manager.deleteDatabase(
                name: name, directory: directory, iosAppGroup: iosAppGroup
            )
        }
    }

    // MARK: - Dispatch

    private static func queue(for name: String) -> DispatchQueue {
        lock.lock()
        defer { lock.unlock() }
        if let queue = queues[name] { return queue }
        let queue = DispatchQueue(
            label: "dev.nesmin.shared_sqlite.bridge.\(name)", qos: .userInitiated
        )
        queues[name] = queue
        return queue
    }

    /// Runs `action` off the caller's thread; `sql` describes a failed
    /// statement. If it `waits`, it runs after the active transaction, which
    /// belongs to another isolate or to native code.
    private func run(_ id: Int64, _ name: String, waits: Bool = false, sql: String? = nil,
                     _ action: @escaping () throws -> Any) {
        Self.run(id, name, waits: waits, sql: sql, reply: reply, owner: isolate, action)
    }

    private static func run(_ id: Int64, _ name: String, waits: Bool, sql: String?,
                            reply: @escaping Reply, owner: NSObject,
                            _ action: @escaping () throws -> Any) {
        Self.queue(for: name).async {
            if waits, manager.deferUntilIdle(name: name, {
                run(id, name, waits: true, sql: sql, reply: reply, owner: owner, action)
            }) { return }
            Thread.current.threadDictionary[Self.ownerKey] = owner
            defer { Thread.current.threadDictionary.removeObject(forKey: Self.ownerKey) }
            let message: [Any]
            do {
                let value = try action()
                message = [true, value is Void ? NSNull() : value]
            } catch let error as NSError {
                message = Self.errorReply(error, sql: sql)
            }
            reply(id, Self.codec.encode(message) ?? Data())
        }
    }

    private static func errorReply(_ error: NSError, sql: String?) -> [Any] {
        if error.domain == "SharedSqlite", error.code == SharedSqliteCipher.unreadableValue {
            // Dart's `UnreadableValueException.nativeCode`.
            return [false, error.localizedDescription, error.code, NSNull(), NSNull()]
        }
        guard error.domain == "SharedSqlite", error.code > 0 else {
            return [false, error.localizedDescription, NSNull(), NSNull(), NSNull()]
        }
        return [
            false,
            error.localizedDescription,
            error.code,
            error.userInfo["extendedCode"] as? Int ?? error.code,
            (error.userInfo["sql"] as? String ?? sql) as Any? ?? NSNull(),
        ]
    }

    // MARK: - Values
    //
    // The standard codec delivers nested nulls as NSNull and Uint8List as
    // FlutterStandardTypedData; SharedSqliteManager works with plain Swift
    // values (nil, Data), shared with native callers.

    private static func malformed(_ what: String) -> NSError {
        NSError(domain: "SharedSqlite", code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Malformed \(what)"])
    }

    private static func decode(_ data: Data) -> Any? { codec.decode(data) }

    private static func decodeList(_ data: Data?) throws -> [Any?]? {
        guard let data = data else { return nil }
        guard let values = decode(data) as? [Any] else { throw malformed("arguments") }
        return values.map(sqlValue)
    }

    private static func decodeMap(_ data: Data) throws -> [String: Any?] {
        guard let values = decode(data) as? [String: Any] else { throw malformed("values") }
        return values.mapValues(sqlValue)
    }

    private static func sqlValue(_ value: Any) -> Any? {
        switch value {
        case is NSNull: return nil
        case let typed as FlutterStandardTypedData: return typed.data
        default: return value
        }
    }

    /// Flutter's Apple standard codec measures some strings with `strlen` and
    /// would truncate text at an embedded NUL, so such cells are null in `rows`
    /// and listed in `nulTexts` as `[row, column, UTF-8 bytes]`.
    private static func queryReply(_ result: [String: Any]) -> [String: Any] {
        var nulTexts: [[Any]] = []
        let rows = (result["rows"] as? [[Any?]] ?? []).enumerated().map { rowIndex, row in
            row.enumerated().map { columnIndex, value -> Any in
                switch value {
                case nil:
                    return NSNull()
                case let data as Data:
                    return FlutterStandardTypedData(bytes: data)
                case let text as String where text.utf8.contains(0):
                    nulTexts.append([
                        rowIndex, columnIndex,
                        FlutterStandardTypedData(bytes: Data(text.utf8)),
                    ])
                    return NSNull()
                case let value?:
                    return value
                }
            }
        }
        return ["columns": result["columns"] as? [String] ?? [], "rows": rows, "nulTexts": nulTexts]
    }

    private static func batchOperations(_ data: Data) throws -> [[String: Any]] {
        guard let operations = decode(data) as? [[String: Any]] else {
            throw malformed("batch operations")
        }
        return operations.map { operation in
            var converted = operation.filter { !($0.value is NSNull) }
            for key in ["arguments", "whereArgs"] {
                if let values = converted[key] as? [Any] { converted[key] = values.map(sqlValue) }
            }
            if let values = converted["values"] as? [String: Any] {
                converted["values"] = values.mapValues(sqlValue)
            }
            return converted
        }
    }

    private static func databaseConfig(_ value: Any?) throws -> DatabaseConfig {
        guard let map = value as? [String: Any], let name = map["name"] as? String else {
            throw malformed("database configuration")
        }
        var migrations: [Int: [String]]?
        if let steps = map["migrations"] as? [AnyHashable: Any] {
            migrations = [:]
            for (version, statements) in steps {
                guard let version = (version as? NSNumber)?.intValue,
                      let statements = statements as? [String] else {
                    throw malformed("migrations")
                }
                migrations?[version] = statements
            }
        }
        return DatabaseConfig(
            name: name,
            version: map["version"] as? Int ?? 1,
            onCreate: map["onCreate"] as? [String],
            onUpgrade: map["onUpgrade"] as? [String],
            onConfigure: map["onConfigure"] as? [String],
            enableWAL: map["enableWAL"] as? Bool ?? true,
            enableForeignKeys: map["enableForeignKeys"] as? Bool ?? true,
            busyTimeout: map["busyTimeout"] as? Int ?? 5_000,
            readOnly: map["readOnly"] as? Bool ?? false,
            migrations: migrations,
            directory: map["directory"] as? String,
            iosAppGroup: map["iosAppGroup"] as? String
        )
    }
}

extension SharedSqliteBridge: SharedSqliteChangeListener {
    public func databaseDidChange(name: String, tables: Set<String>) {
        guard Thread.current.threadDictionary[Self.ownerKey] as? NSObject !== isolate else { return }
        reply(Self.changeEvent, Self.codec.encode([name, Array(tables)]) ?? Data())
    }
}

/// Whether the Dart isolate of a bridge still runs. Identifies its
/// transactions.
private final class IsolateLifetime: NSObject {
    private let lock = NSLock()
    private var ended = false

    var hasEnded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return ended
    }

    func end() {
        lock.lock()
        ended = true
        lock.unlock()
        DispatchQueue.global(qos: .utility).async {
            SharedSqliteManager.shared.rollBackTransactions(of: self)
        }
    }
}

/// Stands for the isolate that uses `bridge`. Dart releases it when the isolate
/// ends, which rolls back a transaction left open.
///
/// The bridge itself can't do that: Dart releases it only when it next collects
/// garbage.
@objc(SharedSqliteOwner)
public final class SharedSqliteOwner: NSObject {
    private let isolate: IsolateLifetime

    @objc public init(bridge: SharedSqliteBridge) {
        isolate = bridge.isolate
        super.init()
    }

    deinit { isolate.end() }
}
