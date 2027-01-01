import Foundation
import SQLite3
import shared_sqlite_ios

/// Ends a sync that can't continue; `retry` tells whether waiting can help.
struct SyncStopped: Error, CustomStringConvertible {
    let message: String
    let retry: Bool
    let retryAfter: TimeInterval?

    init(_ message: String, retry: Bool = true, retryAfter: TimeInterval? = nil) {
        self.message = message
        self.retry = retry
        self.retryAfter = retryAfter
    }

    var description: String { message }
}

/// The server's answer or a row can't be used, which only concerns one table.
private struct BadAnswer: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

private typealias Row = [String: Any]
private typealias Json = [String: Any]

/// Runs a sync plan. `engine.dart` and `HttpSyncEngine.kt` follow the same
/// steps; keep the three alike.
///
/// It uses a connection of its own, so it neither depends on the app having
/// opened the database nor holds up the app's queries.
final class HttpSyncEngine {
    private static let rowsTable = "_http_sync_rows"
    private static let metaTable = "_http_sync_meta"
    private static let newId = "lower(hex(randomblob(16)))"

    private static let runningLock = NSLock()
    private static var running: [ObjectIdentifier: URLSession] = [:]

    private let plan: HttpSyncPlan
    private let automatic: Bool
    private let isActive: () -> Bool
    private let saveTokens: () throws -> Void
    private let notify: (Set<String>) -> Void
    private let tables: [Table]
    private let keepServer: Bool
    private let params: Json
    private let cipher: SharedSqliteCipher
    private var db: Connection!
    private var session: URLSession!

    init(plan: HttpSyncPlan, automatic: Bool, isActive: @escaping () -> Bool,
         saveTokens: @escaping () throws -> Void,
         notify: @escaping (Set<String>) -> Void) {
        self.plan = plan
        self.automatic = automatic
        self.isActive = isActive
        self.saveTokens = saveTokens
        self.notify = notify
        tables = plan.tables.map(Table.init)
        keepServer = plan.flag("keepServer")
        params = plan.values["params"] as? Json ?? [:]
        cipher = SharedSqliteCipher(appGroup: plan.values["iosAppGroup"] as? String)
    }

    /// Ends the running sync of `plan`; its changes stay queued.
    static func cancel(_ plan: HttpSyncPlan) {
        runningLock.lock()
        defer { runningLock.unlock() }
        running[ObjectIdentifier(plan)]?.invalidateAndCancel()
    }

    /// Returns the error that ended the sync early, if any.
    func run(pull: Bool) -> SyncStopped? {
        do {
            guard let db = try Connection.open(plan) else { return nil }
            self.db = db
            guard try db.isInstalled() else { return nil }
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = Double(plan.values["timeoutMs"] as? Int ?? 60000) / 1000
            configuration.httpCookieStorage = nil
            configuration.urlCredentialStorage = nil
            configuration.allowsCellularAccess = !(automatic && plan.flag("wifiOnly"))
            session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
            setRunning(session)
            defer {
                setRunning(nil)
                session.finishTasksAndInvalidate()
            }

            try setMeta("running", 1)
            var stopped: SyncStopped?
            var problem: String?
            do {
                var pulled: Set<String> = []
                if pull {
                    // Learns which rows the server already has before sending the others.
                    for table in tables where table.push && table.pull && !table.serverIds {
                        guard try meta("pulled:\(table.name)") == nil else { continue }
                        problem = try tryPull(table) ?? problem
                        pulled.insert(table.name)
                    }
                }
                try push()
                if pull {
                    for table in tables where table.pull && !pulled.contains(table.name) {
                        problem = try tryPull(table) ?? problem
                    }
                }
            } catch let error as SyncStopped {
                stopped = error
            } catch {
                stopped = SyncStopped("\(error)")
            }
            try setMeta("error", stopped?.message ?? problem)
            if stopped == nil && problem == nil {
                try setMeta("synced_at", Int64(Date().timeIntervalSince1970 * 1000))
            }
            try setMeta("running", nil)
            return stopped
        } catch {
            return error as? SyncStopped ?? SyncStopped("\(error)")
        }
    }

    /// Whether enough changes wait for an automatic upload.
    static func hasPending(_ plan: HttpSyncPlan) -> Bool {
        do {
            guard let db = try Connection.open(plan), try db.isInstalled() else { return false }
            let waiting = try db.query(
                "SELECT COUNT(*) AS n FROM \(rowsTable) WHERE dirty > 0 AND error IS NULL"
            ).first?["n"] as? Int64 ?? 0
            return waiting >= (plan.values["minPending"] as? NSNumber)?.int64Value ?? 1
        } catch {
            return true
        }
    }

    private func setRunning(_ session: URLSession?) {
        Self.runningLock.lock()
        defer { Self.runningLock.unlock() }
        Self.running[ObjectIdentifier(plan)] = session
    }

    // MARK: Sending

    private func push() throws {
        var progress = true
        // Rows that wait for their parent get another turn after it.
        while progress {
            progress = false
            var last: Int64 = -1
            while let entry = try db.query(
                "SELECT * FROM \(Self.rowsTable) WHERE dirty > 0 AND error IS NULL "
                    + "AND seq > ? ORDER BY seq LIMIT 1", [last]
            ).first {
                last = entry["seq"] as! Int64
                if let table = tables.first(where: { $0.name == entry["tbl"] as? String && $0.push }),
                   try pushRow(table, entry) {
                    progress = true
                }
            }
        }
    }

    /// Returns whether anything was settled, so the caller doesn't loop forever.
    private func pushRow(_ table: Table, _ entry: Row) throws -> Bool {
        guard hasUsableId(table, entry) else {
            try fail(entry, "This id cannot be used in an address.")
            return true
        }
        if entry["dirty"] as? Int64 == 2 { return try pushDelete(table, entry) }
        if entry["known"] as? Int64 == 1 { return try pushUpdate(table, entry) }

        let entries = table.batch == 1 ? [entry] : try db.query(
            "SELECT * FROM \(Self.rowsTable) WHERE tbl = ? AND dirty = 1 AND known = 0 "
                + "AND error IS NULL AND seq >= ? ORDER BY seq LIMIT ?",
            [table.name, entry["seq"]!, Int64(table.batch)]
        )
        var bodies: [(Row, Json)] = []
        for entry in entries where hasUsableId(table, entry) {
            if let body = try body(table, entry) { bodies.append((entry, body)) }
        }
        if bodies.isEmpty { return false }
        // From here on, deleting a row is recorded. One deleted since it was read
        // must not be sent, as nothing would delete it on the server.
        var marked: [(Row, Json)] = []
        try transaction {
            marked = try bodies.filter { entry, _ in
                try db.execute(
                    "UPDATE \(Self.rowsTable) "
                        + "SET sent_rev = CASE sent_rev WHEN 0 THEN rev ELSE sent_rev END "
                        + "WHERE tbl = ? AND local_id = ? AND change_id = ? AND dirty = 1",
                    [table.name, entry["local_id"]!, entry["change_id"]!]
                ) == 1
            }
        }
        if marked.count > 1, try createMany(table, marked) { return true }
        for (entry, body) in marked { try create(table, entry, body) }
        return true
    }

    /// Returns false if the rows should be tried one by one.
    private func createMany(_ table: Table, _ rows: [(Row, Json)]) throws -> Bool {
        let response = try send(table.createMethod, url(table), body: payload(table, rows.map(\.1)), key: rows[0].0["change_id"] as? String)
        guard response.ok else { return false }
        let answers = response.json as? [Any]
            ?? table.wrappers.lazy.compactMap { (response.json as? Json)?[$0] as? [Any] }.first ?? []
        let matches = answers.count == rows.count
        if table.serverIds && !matches && !table.deleteAfterUpload {
            for (entry, _) in rows { try fail(entry, "The batch answer does not list the created rows.") }
            return true
        }
        for (index, row) in rows.enumerated() {
            try settle(table, row.0, matches ? answers[index] as? Json : nil)
        }
        return true
    }

    private func create(_ table: Table, _ entry: Row, _ body: Json) throws {
        let hasAddress = table.createMethod != "POST" && !table.serverIds
        let response = try send(
            table.createMethod, hasAddress ? url(table, remoteId(entry)) : url(table),
            body: payload(table, body), key: entry["change_id"] as? String
        )
        if response.ok {
            try settle(table, entry, answer(table, response.json))
        } else if response.isConflict && !table.serverIds {
            // The server has this id already.
            try transaction {
                try db.execute(
                    "UPDATE \(Self.rowsTable) SET known = 1, remote_id = local_id "
                        + "WHERE tbl = ? AND local_id = ?", [table.name, entry["local_id"]!]
                )
            }
            if keepServer { try takeServerRow(table, entry) }
        } else {
            try fail(entry, response.problem)
        }
    }

    private func pushUpdate(_ table: Table, _ entry: Row) throws -> Bool {
        guard let body = try body(table, entry) else { return false }
        let response = try send(table.updateMethod, url(table, remoteId(entry)), body: payload(table, body))
        if response.ok {
            try settle(table, entry, answer(table, response.json))
        } else if response.isConflict && keepServer {
            try takeServerRow(table, entry)
        } else {
            try fail(entry, response.problem)
        }
        return true
    }

    private func pushDelete(_ table: Table, _ entry: Row) throws -> Bool {
        // Without an id, the server's answer to its creation never arrived.
        if let id = entry["remote_id"] ?? (table.serverIds ? nil : entry["local_id"]) {
            let response = try send("DELETE", url(table, id))
            if !response.ok && response.status != 404 && response.status != 410 {
                try fail(entry, response.problem)
                return true
            }
        }
        try transaction {
            let removed = try db.execute(
                "DELETE FROM \(Self.rowsTable) WHERE tbl = ? AND local_id = ? AND rev = ?",
                [entry["tbl"]!, entry["local_id"]!, entry["rev"]!]
            )
            if removed == 0 {
                // Created again meanwhile, which makes it a new row for the server.
                try db.execute(
                    "UPDATE \(Self.rowsTable) SET known = 0, sent_rev = 0, remote_id = NULL, "
                        + "change_id = \(Self.newId) WHERE tbl = ? AND local_id = ?",
                    [entry["tbl"]!, entry["local_id"]!]
                )
            }
        }
        return true
    }

    /// The request body for one row.
    private func payload(_ table: Table, _ row: Json) -> Any {
        withParams(table.rootProperty.map { [$0: row] } ?? row)
    }

    /// The request body for several rows.
    private func payload(_ table: Table, _ rows: [Json]) -> Any {
        table.rootProperty.map { withParams([$0: rows]) } ?? rows.map(withParams)
    }

    private func withParams(_ body: Json) -> Json {
        body.merging(params) { own, _ in own }
    }

    /// The row in an answer, which may be inside `rootProperty` or `itemsField`.
    private func answer(_ table: Table, _ json: Any?) -> Json? {
        guard let json = json as? Json, json[table.idField] == nil else { return json as? Json }
        return table.wrappers.lazy.compactMap { json[$0] as? Json }.first ?? json
    }

    /// Records that the server has the revision in `entry`.
    private func settle(_ table: Table, _ entry: Row, _ answer: Json?) throws {
        let localId = entry["local_id"]!
        if table.deleteAfterUpload {
            try applying(table) {
                let removed = try db.execute(
                    "DELETE FROM \(Self.rowsTable) WHERE tbl = ? AND local_id = ? AND rev = ?",
                    [table.name, localId, entry["rev"]!]
                )
                if removed == 1 { try deleteRow(table, localId) }
            }
            return
        }
        let answerId = Self.id(answer?[table.idField])
        guard let id = entry["remote_id"] ?? (table.serverIds ? answerId : localId) else {
            return try fail(entry, "The answer has no usable '\(table.idField)'.")
        }
        try applying(table) {
            try db.execute(
                "UPDATE \(Self.rowsTable) SET known = 1, remote_id = ? WHERE tbl = ? AND local_id = ?",
                [id, table.name, localId]
            )
            // An earlier attempt may have created the row with older values, and the
            // server then ignores this one, so changed rows are sent once more.
            let cleared = try db.execute(
                "UPDATE \(Self.rowsTable) SET dirty = 0, seq = NULL WHERE tbl = ? AND local_id = ? "
                    + "AND rev = ? AND (? = 1 OR sent_rev IN (0, rev))",
                [table.name, localId, entry["rev"]!, entry["known"]!]
            )
            if cleared == 1, let answer, let answerId, Self.same(answerId, id) {
                try writeRow(table, answer, localId, exists: true)
            }
        }
    }

    /// Replaces a rejected local change by the server's version.
    private func takeServerRow(_ table: Table, _ entry: Row) throws {
        let id = remoteId(entry)
        let response = try send("GET", url(table, id))
        guard response.ok, var json = answer(table, response.json) else {
            return try fail(entry, response.ok ? "Not a JSON object." : response.problem)
        }
        json[table.idField] = id
        try applying(table) { _ = try applyItem(table, json) }
    }

    /// The row as JSON, or nil if it can't be sent now.
    private func body(_ table: Table, _ entry: Row) throws -> Json? {
        guard let row = try db.query(
            "SELECT * FROM \(table.quoted) WHERE \(table.key) = ?", [entry["local_id"]!]
        ).first else {
            try transaction {
                try db.execute(
                    "DELETE FROM \(Self.rowsTable) WHERE tbl = ? AND local_id = ? AND rev = ?",
                    [entry["tbl"]!, entry["local_id"]!, entry["rev"]!]
                )
            }
            return nil
        }
        var body: Json = [:]
        if !table.serverIds { body[table.idField] = entry["local_id"]! }
        for column in table.columns {
            var value = row[column.name]
            if column.encryptedType != nil {
                do {
                    value = try cipher.decrypt(value)
                } catch let error as NSError where error.code == SharedSqliteCipher.unreadableValue {
                    try fail(entry, error.localizedDescription)
                    return nil
                }
            }
            if let localParent = value, let parent = column.parent {
                value = try db.query(
                    "SELECT remote_id FROM \(Self.rowsTable) WHERE tbl = ? AND local_id = ?",
                    [parent, localParent]
                ).first?["remote_id"]
                if value == nil { return nil }
            }
            do {
                body[column.field] = try Self.toJson(value, column.type)
            } catch {
                // Errors are stored unencrypted and can contain the value.
                if column.encryptedType == nil { throw error }
                try fail(entry, "'\(column.field)' cannot be converted to JSON.")
                return nil
            }
        }
        return body
    }

    private func fail(_ entry: Row, _ problem: String) throws {
        try transaction {
            try db.execute(
                "UPDATE \(Self.rowsTable) SET error = ? WHERE tbl = ? AND local_id = ? AND rev = ?",
                [problem, entry["tbl"]!, entry["local_id"]!, entry["rev"]!]
            )
        }
    }

    // MARK: Fetching

    /// Fetches `table` and returns the problem if its answer can't be used.
    private func tryPull(_ table: Table) throws -> String? {
        do {
            try fetch(table)
            return nil
        } catch let error as SyncStopped {
            throw error
        } catch {
            return "\(table.name): \(error)"
        }
    }

    private func fetch(_ table: Table) throws {
        let start = table.since == nil ? nil : try meta("since:\(table.name)")
        var newest = start
        var seen: Set<String> = []
        var position = table.paging?.first ?? 0
        var cursor: String?
        var next: String?
        while true {
            var query = table.query.map { ($0.key, "\($0.value)") }
            if let start, let since = table.since { query.append((since.param, "\(start)")) }
            if let paging = table.paging {
                query.append((paging.sizeParam, "\(paging.size)"))
                if let value = paging.kind == "cursor" ? cursor : "\(position)" {
                    query.append((paging.param, value))
                }
            }
            let response = try send("GET", next ?? url(table) + Self.encode(query))
            guard response.ok else { throw BadAnswer(response.problem) }
            let items: [Any]
            if let field = table.itemsField {
                guard let list = (response.json as? Json)?[field] as? [Any] else {
                    throw BadAnswer("The answer has no list '\(field)'.")
                }
                items = list
            } else {
                guard let list = response.json as? [Any] else {
                    throw BadAnswer("The answer is not a list. Set itemsField if it is inside one.")
                }
                items = list
            }
            try applying(table) {
                for item in items {
                    guard let item = item as? Json else { throw BadAnswer("Not a JSON object.") }
                    seen.insert("\(try applyItem(table, item))")
                    if let since = table.since { newest = Self.later(newest, Self.id(item[since.field])) }
                }
            }

            guard let paging = table.paging else { break }
            if paging.kind == "cursor" {
                guard let value = Self.id((response.json as? Json)?[paging.nextField ?? ""]),
                      "\(value)" != "" else { break }
                if "\(value)" == cursor { throw BadAnswer("The next page is the same page.") }
                cursor = "\(value)"
                next = "\(value)".hasPrefix("http") ? try sameServer("\(value)") : nil
            } else {
                if items.count < paging.size { break }
                position += paging.kind == "page" ? 1 : items.count
            }
        }
        if table.deleteMissing { try deleteUnseen(table, seen) }
        if let newest { try setMeta("since:\(table.name)", newest) }
        try setMeta("pulled:\(table.name)", 1)
    }

    private func sameServer(_ address: String) throws -> String {
        func origin(_ text: String) -> String? {
            guard let url = URLComponents(string: text), let scheme = url.scheme?.lowercased(),
                  let host = url.host?.lowercased() else { return nil }
            return "\(scheme)://\(host):\(url.port ?? (scheme == "https" ? 443 : 80))"
        }
        // The next request carries the access token.
        guard let next = origin(address), next == origin(plan.values["baseUrl"] as? String ?? "") else {
            throw BadAnswer("The next page is on another server.")
        }
        return address
    }

    private static func later(_ a: Any?, _ b: Any?) -> Any? {
        guard let b else { return a }
        guard let a else { return b }
        if let x = number(a), let y = number(b) { return y > x ? b : a }
        return "\(b)" > "\(a)" ? b : a
    }

    private static func number(_ value: Any) -> Double? {
        (value as? Int64).map(Double.init) ?? value as? Double
    }

    /// Merges one server row and returns its id.
    private func applyItem(_ table: Table, _ item: Json) throws -> Any {
        guard let id = Self.id(item[table.idField]) else {
            throw BadAnswer("A row has no usable '\(table.idField)'.")
        }
        let entry = try db.query(
            "SELECT * FROM \(Self.rowsTable) WHERE tbl = ? AND "
                + "\(table.serverIds ? "remote_id" : "local_id") = ?", [table.name, id]
        ).first
        if let entry, entry["dirty"] as? Int64 != 0, !keepServer {
            try db.execute(
                "UPDATE \(Self.rowsTable) SET known = 1, remote_id = ? WHERE tbl = ? AND local_id = ?",
                [id, table.name, entry["local_id"]!]
            )
            return id
        }

        let localId = entry?["local_id"] ?? (table.serverIds ? nil : id)
        if let field = table.deletedField, let deleted = Self.stored(item[field]),
           Self.number(deleted) != 0 {
            if let localId {
                try deleteRow(table, localId)
                try forget(table, localId)
            }
            return id
        }

        let exists = try localId.map {
            try !db.query("SELECT 1 FROM \(table.quoted) WHERE \(table.key) = ?", [$0]).isEmpty
        } ?? false
        let written = try writeRow(table, item, localId, exists: exists)
        let known = try db.execute(
            "UPDATE \(Self.rowsTable) SET known = 1, remote_id = ?, dirty = 0, seq = NULL, "
                + "error = NULL WHERE tbl = ? AND local_id = ?", [id, table.name, written]
        )
        if known == 0 {
            try db.execute(
                "INSERT INTO \(Self.rowsTable) (tbl, local_id, remote_id, known, change_id) "
                    + "VALUES (?, ?, ?, 1, \(Self.newId))", [table.name, written, id]
            )
        }
        return id
    }

    /// Writes the fields present in `item` and returns the local id.
    @discardableResult
    private func writeRow(_ table: Table, _ item: Json, _ localId: Any?, exists: Bool) throws -> Any {
        var names: [String] = []
        var values: [Any?] = []
        for column in table.columns {
            guard let json = item[column.field] else { continue }
            var value: Any?
            do {
                value = try Self.fromJson(json, column.type)
            } catch {
                // Errors are stored unencrypted and can contain the value.
                if column.encryptedType == nil { throw error }
                throw BadAnswer("'\(column.field)' has a value that cannot be used.")
            }
            if let remoteParent = value, let parent = column.parent {
                value = try db.query(
                    "SELECT local_id FROM \(Self.rowsTable) WHERE tbl = ? AND remote_id = ?",
                    [parent, remoteParent]
                ).first?["local_id"]
                if value == nil {
                    throw BadAnswer("'\(column.field)' refers to an unknown row: \(remoteParent).")
                }
            }
            names.append(Self.quote(column.name))
            if let type = column.encryptedType {
                value = try cipher.encrypt(Self.asType(value, type))
            }
            values.append(value)
        }
        if exists, let localId {
            if !names.isEmpty {
                try db.execute(
                    "UPDATE \(table.quoted) SET \(names.map { "\($0) = ?" }.joined(separator: ", ")) "
                        + "WHERE \(table.key) = ?", values + [localId]
                )
            }
            return localId
        }
        // With server ids, a null INTEGER PRIMARY KEY gets the next free id.
        try db.execute(
            "INSERT INTO \(table.quoted) (\((names + [table.key]).joined(separator: ", "))) "
                + "VALUES (\(Array(repeating: "?", count: names.count + 1).joined(separator: ", ")))",
            values + [localId]
        )
        return localId ?? db.lastInsertId
    }

    /// Deletes unchanged rows the server didn't list.
    private func deleteUnseen(_ table: Table, _ seen: Set<String>) throws {
        try applying(table) {
            for row in try db.query(
                "SELECT local_id, remote_id FROM \(Self.rowsTable) "
                    + "WHERE tbl = ? AND known = 1 AND dirty = 0", [table.name]
            ) where !seen.contains("\(remoteId(row))") {
                try deleteRow(table, row["local_id"]!)
                try forget(table, row["local_id"]!)
            }
        }
    }

    private func deleteRow(_ table: Table, _ localId: Any) throws {
        try db.execute("DELETE FROM \(table.quoted) WHERE \(table.key) = ?", [localId])
    }

    private func forget(_ table: Table, _ localId: Any) throws {
        try db.execute(
            "DELETE FROM \(Self.rowsTable) WHERE tbl = ? AND local_id = ?", [table.name, localId]
        )
    }

    /// Runs `action` in one transaction whose changes are not sent back.
    private func applying(_ table: Table, _ action: () throws -> Void) throws {
        try transaction([table.name]) {
            // Lets a page contain a child before its parent.
            try db.execute("PRAGMA defer_foreign_keys = ON")
            try db.execute("INSERT INTO \(Self.metaTable) (key, value) VALUES ('applying', 1)")
            try action()
            try db.execute("DELETE FROM \(Self.metaTable) WHERE key = 'applying'")
        }
    }

    // MARK: Values

    private static func toJson(_ value: Any?, _ type: String) throws -> Any {
        guard let value else { return NSNull() }
        switch type {
        case "bool": if let number = number(value) { return number != 0 }
        case "date":
            if let millis = number(value) {
                return formatter(fraction: true).string(from: Date(timeIntervalSince1970: millis / 1000))
            }
        case "json":
            if let text = value as? String {
                return try JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)
            }
        default: break
        }
        return (value as? Data)?.base64EncodedString() ?? value
    }

    private static func fromJson(_ json: Any, _ type: String) throws -> Any? {
        if json is NSNull { return nil }
        if type == "json" { return try text(json) }
        if type == "blob", let text = json as? String {
            guard let data = Data(base64Encoded: text, options: .ignoreUnknownCharacters) else {
                throw BadAnswer("Not base64.")
            }
            return data
        }
        if type == "date", let text = json as? String { return try millis(text) }
        if json is [Any] || json is Json { return try text(json) }
        return stored(json)
    }

    /// Converts a value for an encrypted column of `type`, as SQLite would for
    /// a normal one.
    private static func asType(_ value: Any?, _ type: String) -> Any? {
        guard let value, let number = number(value) else { return value }
        switch type {
        case "REAL": return number
        case "INTEGER": return value is Int64 ? value : Int64(exactly: number) ?? value
        case "TEXT": return "\(value)"
        default: return value
        }
    }

    private static func text(_ json: Any) throws -> String {
        String(
            decoding: try JSONSerialization.data(
                withJSONObject: json, options: [.fragmentsAllowed, .withoutEscapingSlashes]
            ), as: UTF8.self
        )
    }

    private static func formatter(fraction: Bool) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fraction
            ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return formatter
    }

    private static func millis(_ original: String) throws -> Int64 {
        var text = original.replacingOccurrences(of: " ", with: "T")
        if text.count == 10 { text += "T00:00:00" }
        // A time without a zone is UTC, not the time of this device.
        if text.range(of: "(Z|[+-]\\d\\d:?\\d\\d)$", options: [.regularExpression, .caseInsensitive]) == nil {
            text += "Z"
        }
        // The formatter reads three decimals only, so they are added apart.
        var fraction = 0.0
        if let range = text.range(of: "\\.\\d+", options: .regularExpression) {
            fraction = Double("0" + text[range]) ?? 0
            text.removeSubrange(range)
        }
        guard let date = formatter(fraction: false).date(from: text.uppercased()) else {
            throw BadAnswer("Not a date: \(original).")
        }
        return Int64(date.timeIntervalSince1970) * 1000 + Int64((fraction * 1000 + 1e-6).rounded(.down))
    }

    /// A JSON value as SQLite stores it, or nil for null, lists and objects.
    private static func stored(_ json: Any?) -> Any? {
        switch json {
        case let text as String: return text
        case let value as Int64 where !(json is NSNumber): return value
        case let number as NSNumber:
            // JSONSerialization returns booleans as numbers of their own type.
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return Int64(number.boolValue ? 1 : 0) }
            return CFNumberIsFloatType(number) ? number.doubleValue : number.int64Value
        default: return nil
        }
    }

    /// The value if it can be an id: a text or a number but not a boolean.
    ///
    /// Addresses with an empty, `.` or `..` part lead to another resource, and
    /// encoding does not prevent that.
    private static func id(_ json: Any?) -> Any? {
        if let number = json as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
        if let text = json as? String, ["", ".", ".."].contains(text) { return nil }
        return stored(json)
    }

    private func hasUsableId(_ table: Table, _ entry: Row) -> Bool {
        entry["remote_id"] == nil && table.serverIds || Self.id(remoteId(entry)) != nil
    }

    private static func same(_ a: Any, _ b: Any) -> Bool { "\(a)" == "\(b)" }

    private func remoteId(_ entry: Row) -> Any { entry["remote_id"] ?? entry["local_id"]! }

    fileprivate static func quote(_ name: String) -> String { SharedSqliteManager.quoteIdentifier(name) }

    // MARK: Database

    /// Waits for the app's own transactions, then runs `action` in one.
    private func transaction(_ changed: Set<String> = [], _ action: () throws -> Void) throws {
        try db.execute("BEGIN IMMEDIATE")
        do {
            try action()
            try db.execute("COMMIT")
        } catch {
            _ = try? db.execute("ROLLBACK")
            throw error
        }
        notify(changed.union([Self.rowsTable, Self.metaTable]))
    }

    private func meta(_ key: String) throws -> Any? {
        try db.query("SELECT value FROM \(Self.metaTable) WHERE key = ?", [key]).first?["value"]
    }

    private func setMeta(_ key: String, _ value: Any?) throws {
        try transaction {
            try db.execute("DELETE FROM \(Self.metaTable) WHERE key = ?", [key])
            if let value {
                try db.execute("INSERT INTO \(Self.metaTable) (key, value) VALUES (?, ?)", [key, value])
            }
        }
    }

    // MARK: HTTP

    private func url(_ table: Table, _ id: Any? = nil) -> String {
        let address = "\(plan.values["baseUrl"] as? String ?? "")/\(table.path)"
        return id.map { "\(address)/\(Self.encode("\($0)"))" } ?? address
    }

    private static func encode(_ text: String) -> String {
        let safe = CharacterSet(charactersIn:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: safe) ?? text
    }

    private static func encode(_ query: [(String, String)]) -> String {
        query.isEmpty ? "" : "?" + query.map { "\(encode($0.0))=\(encode($0.1))" }.joined(separator: "&")
    }

    private func send(_ method: String, _ url: String, body: Any? = nil, key: String? = nil) throws -> Response {
        let data = try body.map { try JSONSerialization.data(withJSONObject: $0) }
        var response = try request(method, url, data, key)
        if response.status == 401, try refresh() { response = try request(method, url, data, key) }
        switch response.status {
        case 401:
            throw SyncStopped("The server rejected the login.", retry: false)
        case 408, 425, 429, 500...599:
            throw SyncStopped(response.problem, retryAfter: response.retryAfter)
        // A redirect could send the access token to another server.
        case 300...399:
            throw SyncStopped(response.problem, retry: false)
        default:
            return response
        }
    }

    private func request(_ method: String, _ url: String, _ body: Data?, _ key: String?) throws -> Response {
        var headers = plan.values["headers"] as? [String: String] ?? [:]
        if let auth = plan.values["auth"] as? Json, let access = auth["access"] as? String {
            headers["authorization"] = "Bearer \(access)"
        }
        headers["idempotency-key"] = key
        return try perform(method, url, headers, body)
    }

    private func perform(_ method: String, _ url: String, _ headers: [String: String],
                         _ body: Data?) throws -> Response {
        guard isActive() else { throw SyncStopped("Stopped.", retry: false) }
        guard let address = URL(string: url) else {
            throw SyncStopped("Not a valid address: \(url)", retry: false)
        }
        var request = URLRequest(url: address)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "content-type") }
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        request.httpBody = body

        let done = DispatchSemaphore(value: 0)
        var result: (Data?, URLResponse?, Error?)
        session.dataTask(with: request) {
            result = ($0, $1, $2)
            done.signal()
        }.resume()
        done.wait()
        guard let response = result.1 as? HTTPURLResponse, result.2 == nil else {
            let timedOut = (result.2 as? URLError)?.code == .timedOut
            throw SyncStopped(
                timedOut ? "The server took too long to answer."
                    : "No connection: \(result.2?.localizedDescription ?? "no answer")"
            )
        }
        return Response(response, result.0 ?? Data())
    }

    /// Gets a new access token and returns whether that worked.
    private func refresh() throws -> Bool {
        guard var auth = plan.values["auth"] as? Json, let token = auth["refresh"] as? String,
              let url = auth["url"] as? String, let refreshField = auth["refreshField"] as? String,
              let accessField = auth["accessField"] as? String else { return false }
        var body = auth["body"] as? Json ?? [:]
        body[refreshField] = token
        let response = try perform(
            "POST", url, [:], try JSONSerialization.data(withJSONObject: body)
        )
        if response.status == 429 || response.status >= 500 {
            throw SyncStopped(response.problem, retryAfter: response.retryAfter)
        }
        guard response.ok, let json = response.json as? Json,
              let access = json[accessField] as? String else { return false }
        auth["access"] = access
        if let renewed = json[auth["newRefreshField"] as? String ?? ""] as? String {
            auth["refresh"] = renewed
        }
        plan.values["auth"] = auth
        try saveTokens()
        return true
    }

    private struct Response {
        let status: Int
        let retryAfter: TimeInterval?
        private let body: Data

        init(_ response: HTTPURLResponse, _ body: Data) {
            status = response.statusCode
            retryAfter = (response.value(forHTTPHeaderField: "retry-after")).flatMap(Double.init)
                .map { min(max($0, 0), 3600) }
            self.body = body
        }

        var ok: Bool { (200...299).contains(status) }
        var isConflict: Bool { status == 409 || status == 412 }

        /// The decoded body, or nil if it isn't JSON.
        var json: Any? { try? JSONSerialization.jsonObject(with: body) }

        var problem: String {
            let text = String(decoding: body, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines).prefix(200)
            return text.isEmpty ? "HTTP \(status)" : "HTTP \(status): \(text)"
        }
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}

/// One table of the plan.
private struct Table {
    struct Column {
        let name, field, type: String
        let parent: String?
        let encryptedType: String?
    }
    struct Paging {
        let kind, param, sizeParam: String
        let size, first: Int
        let nextField: String?
    }

    let name, quoted, path, key, idField, createMethod, updateMethod: String
    let serverIds, push, pull, deleteAfterUpload, deleteMissing: Bool
    let batch: Int
    let itemsField, rootProperty, deletedField: String?
    /// Fields that an answer may have its rows in.
    var wrappers: [String] { [rootProperty, itemsField].compactMap { $0 } }
    let query: [String: Any]
    let paging: Paging?
    let since: (param: String, field: String)?
    let columns: [Column]

    init(_ json: Json) {
        func text(_ key: String) -> String { json[key] as? String ?? "" }
        func flag(_ key: String) -> Bool { json[key] as? Bool ?? false }
        name = text("name")
        quoted = HttpSyncEngine.quote(text("name"))
        path = text("path")
        key = HttpSyncEngine.quote(text("key"))
        idField = text("idField")
        createMethod = text("createMethod")
        updateMethod = text("updateMethod")
        serverIds = flag("serverIds")
        push = flag("push")
        pull = flag("pull")
        deleteAfterUpload = flag("deleteAfterUpload")
        deleteMissing = flag("deleteMissing")
        batch = json["batch"] as? Int ?? 1
        itemsField = json["itemsField"] as? String
        rootProperty = json["rootProperty"] as? String
        deletedField = json["deletedField"] as? String
        query = json["query"] as? Json ?? [:]
        paging = (json["paging"] as? Json).map {
            Paging(
                kind: $0["kind"] as? String ?? "", param: $0["param"] as? String ?? "",
                sizeParam: $0["sizeParam"] as? String ?? "", size: $0["size"] as? Int ?? 100,
                first: $0["first"] as? Int ?? 0, nextField: $0["nextField"] as? String
            )
        }
        since = (json["since"] as? Json).map {
            ($0["param"] as? String ?? "", $0["field"] as? String ?? "")
        }
        columns = (json["columns"] as? [Json] ?? []).map {
            Column(
                name: $0["name"] as? String ?? "", field: $0["field"] as? String ?? "",
                type: $0["type"] as? String ?? "any", parent: $0["parent"] as? String,
                encryptedType: $0["encrypted"] as? String
            )
        }
    }
}

/// A connection of the engine's own.
private final class Connection {
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    private let handle: OpaquePointer

    private init(_ handle: OpaquePointer) { self.handle = handle }
    deinit { sqlite3_close_v2(handle) }

    /// Returns nil if the database doesn't exist.
    static func open(_ plan: HttpSyncPlan) throws -> Connection? {
        let path = try SharedSqliteManager.shared.getDatabasePath(
            name: plan.values["name"] as? String ?? "",
            directory: plan.values["directory"] as? String,
            iosAppGroup: plan.values["iosAppGroup"] as? String
        )
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        let code = sqlite3_open_v2(path, &handle, flags, nil)
        guard code == SQLITE_OK, let handle else {
            sqlite3_close_v2(handle)
            throw SyncStopped("Could not open the database (\(code)).")
        }
        sqlite3_busy_timeout(handle, 30_000)
        let connection = Connection(handle)
        try connection.execute("PRAGMA foreign_keys = \(plan.flag("foreignKeys") ? "ON" : "OFF")")
        return connection
    }

    var lastInsertId: Int64 { sqlite3_last_insert_rowid(handle) }

    func isInstalled() throws -> Bool {
        try !query("SELECT 1 FROM sqlite_master WHERE name = '_http_sync_rows'").isEmpty
    }

    /// Runs a write and returns the number of changed rows.
    @discardableResult
    func execute(_ sql: String, _ arguments: [Any?] = []) throws -> Int {
        _ = try query(sql, arguments)
        return Int(sqlite3_changes(handle))
    }

    /// Null columns are left out of the rows.
    func query(_ sql: String, _ arguments: [Any?] = []) throws -> [Row] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        for (offset, value) in arguments.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case let number as Int64: sqlite3_bind_int64(statement, index, number)
            case let number as Double: sqlite3_bind_double(statement, index, number)
            case let text as String:
                sqlite3_bind_text64(statement, index, text, UInt64(text.utf8.count),
                                    Self.transient, UInt8(SQLITE_UTF8))
            case let data as Data:
                if data.isEmpty {
                    sqlite3_bind_zeroblob(statement, index, 0)
                } else {
                    data.withUnsafeBytes {
                        _ = sqlite3_bind_blob64(statement, index, $0.baseAddress,
                                                UInt64(data.count), Self.transient)
                    }
                }
            case let number as Int: sqlite3_bind_int64(statement, index, Int64(number))
            default: sqlite3_bind_null(statement, index)
            }
        }
        var rows: [Row] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE { return rows }
            guard code == SQLITE_ROW else { throw failure() }
            var row: Row = [:]
            for column in 0..<sqlite3_column_count(statement) {
                let name = String(cString: sqlite3_column_name(statement, column))
                let size = Int(sqlite3_column_bytes(statement, column))
                switch sqlite3_column_type(statement, column) {
                case SQLITE_INTEGER: row[name] = sqlite3_column_int64(statement, column)
                case SQLITE_FLOAT: row[name] = sqlite3_column_double(statement, column)
                case SQLITE_BLOB:
                    row[name] = sqlite3_column_blob(statement, column)
                        .map { Data(bytes: $0, count: size) } ?? Data()
                case SQLITE_NULL: break
                default:
                    row[name] = String(
                        decoding: UnsafeBufferPointer(
                            start: sqlite3_column_text(statement, column), count: size
                        ), as: UTF8.self
                    )
                }
            }
            rows.append(row)
        }
    }

    private func failure() -> Error {
        BadAnswer(String(cString: sqlite3_errmsg(handle)))
    }
}
