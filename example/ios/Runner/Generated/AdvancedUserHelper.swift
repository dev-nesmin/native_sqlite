import Foundation
import shared_sqlite_ios

/**
 * Struct for AdvancedUser.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
public struct AdvancedUser {
    public let id: Int64?
    public let name: String
    public let phoneNumber: String?
    public let address: String?
    public let country: String?
    public let zipCode: String?
    public let age: Int64?
    public let city: String?
    public let loginDuration: TimeInterval?
    public let profileUrl: URL?
    public let score: Double?
    public let status: UserStatus
    public let priority: Priority?
    public let createdAt: Date
    public let isVerified: Bool

    public init(
        id: Int64? = nil,
        name: String,
        phoneNumber: String? = nil,
        address: String? = nil,
        country: String? = nil,
        zipCode: String? = nil,
        age: Int64? = nil,
        city: String? = nil,
        loginDuration: TimeInterval? = nil,
        profileUrl: URL? = nil,
        score: Double? = nil,
        status: UserStatus,
        priority: Priority? = nil,
        createdAt: Date,
        isVerified: Bool
    ) {
        self.id = id
        self.name = name
        self.phoneNumber = phoneNumber
        self.address = address
        self.country = country
        self.zipCode = zipCode
        self.age = age
        self.city = city
        self.loginDuration = loginDuration
        self.profileUrl = profileUrl
        self.score = score
        self.status = status
        self.priority = priority
        self.createdAt = createdAt
        self.isVerified = isVerified
    }
}

/**
 * Helper class for AdvancedUser CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * let helper = AdvancedUserHelper(databaseName: "example_app")
 * let id = try helper.insert(AdvancedUser(...))
 * let item = try helper.findById(id)
 * ```
 */
public class AdvancedUserHelper {
    private let databaseName: String
    private let manager = SharedSqliteManager.shared

    public init(databaseName: String) {
        self.databaseName = databaseName
    }

    public func insert(_ entity: AdvancedUser) throws -> Int64 {
        return try insert(entity) { values in
            try manager.insert(name: databaseName, table: AdvancedUserSchema.tableName, values: values)
        }
    }

    private func insert(
        _ entity: AdvancedUser,
        using write: ([String: Any?]) throws -> Int64
    ) throws -> Int64 {
        let values: [String: Any?] = [
            AdvancedUserSchema.name: entity.name,
            AdvancedUserSchema.phoneNumber: entity.phoneNumber,
            AdvancedUserSchema.address: entity.address,
            AdvancedUserSchema.country: entity.country,
            AdvancedUserSchema.zipCode: entity.zipCode,
            AdvancedUserSchema.age: entity.age,
            AdvancedUserSchema.city: entity.city,
            AdvancedUserSchema.loginDuration: entity.loginDuration.map { GeneratedValue.milliseconds($0) },
            AdvancedUserSchema.profileUrl: entity.profileUrl.map { $0.absoluteString },
            AdvancedUserSchema.score: entity.score,
            AdvancedUserSchema.status: entity.status.ordinal,
            AdvancedUserSchema.priority: entity.priority.map { $0.rawValue },
            AdvancedUserSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            AdvancedUserSchema.isVerified: (entity.isVerified ? Int64(1) : Int64(0)),
        ]
        if let id = entity.id {
            return try write(values.merging([AdvancedUserSchema.id: id]) { $1 })
        }
        return try write(values)
    }

    public func findById(_ id: Int64) throws -> AdvancedUser? {
        let result = try manager.query(
            name: databaseName,
            sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.id)) = ? LIMIT 1",
            arguments: [id]
        )
        guard let rows = result["rows"] as? [[Any?]], !rows.isEmpty,
              let columns = result["columns"] as? [String] else {
            return nil
        }
        var columnMap: [String: Int] = [:]
        for (index, column) in columns.enumerated() {
            columnMap[column] = index
        }
        return try fromRow(columnMap: columnMap, row: rows[0])
    }

    public func findAll() throws -> [AdvancedUser] {
        let result = try manager.query(name: databaseName, sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))")
        guard let rows = result["rows"] as? [[Any?]],
              let columns = result["columns"] as? [String] else {
            return []
        }
        var columnMap: [String: Int] = [:]
        for (index, column) in columns.enumerated() {
            columnMap[column] = index
        }
        return try rows.map { try fromRow(columnMap: columnMap, row: $0) }
    }

    /**
     * Update an existing entity.
     * - Parameter entity: The entity to update (must have a valid primary key)
     * - Returns: Number of rows affected
     * - Throws: Database errors
     */
    public func update(_ entity: AdvancedUser) throws -> Int {
        return try update(entity) { values, id in
            try manager.update(
                name: databaseName,
                table: AdvancedUserSchema.tableName,
                values: values,
                whereClause: "\(AdvancedUserSchema.id) = ?",
                whereArgs: [id]
            )
        }
    }

    private func update(
        _ entity: AdvancedUser,
        using write: ([String: Any?], Any?) throws -> Int
    ) throws -> Int {
        let values: [String: Any?] = [
            AdvancedUserSchema.name: entity.name,
            AdvancedUserSchema.phoneNumber: entity.phoneNumber,
            AdvancedUserSchema.address: entity.address,
            AdvancedUserSchema.country: entity.country,
            AdvancedUserSchema.zipCode: entity.zipCode,
            AdvancedUserSchema.age: entity.age,
            AdvancedUserSchema.city: entity.city,
            AdvancedUserSchema.loginDuration: entity.loginDuration.map { GeneratedValue.milliseconds($0) },
            AdvancedUserSchema.profileUrl: entity.profileUrl.map { $0.absoluteString },
            AdvancedUserSchema.score: entity.score,
            AdvancedUserSchema.status: entity.status.ordinal,
            AdvancedUserSchema.priority: entity.priority.map { $0.rawValue },
            AdvancedUserSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            AdvancedUserSchema.isVerified: (entity.isVerified ? Int64(1) : Int64(0)),
        ]
        return try write(values, entity.id)
    }

    /**
     * Insert an entity, or update the row that has its ID.
     * A conflict with another unique column is still an error.
     * - Parameter entity: The entity to store
     * - Returns: The ID
     * - Throws: Database errors
     */
    public func upsert(_ entity: AdvancedUser) throws -> Int64 {
        guard let id = entity.id else { return try insert(entity) }
        return try manager.transaction(name: databaseName) { transaction in
            let updated = try update(entity) { values, id in
                try transaction.update(
                    table: AdvancedUserSchema.tableName,
                    values: values,
                    whereClause: "\(AdvancedUserSchema.id) = ?",
                    whereArgs: [id]
                )
            }
            if updated > 0 { return id }
            _ = try insert(entity) { values in
                try transaction.insert(table: AdvancedUserSchema.tableName, values: values)
            }
            return id
        }
    }

    /**
     * Update specific fields of an entity.
     * - Parameters:
     *   - id: The primary key value
     *   - updates: Dictionary of column names to new values
     * - Returns: Number of rows affected
     * - Throws: Database errors
     */
    public func updatePartial(id: Int64, updates: [String: Any?]) throws -> Int {
        return try manager.update(
            name: databaseName,
            table: AdvancedUserSchema.tableName,
            values: updates,
            whereClause: "\(AdvancedUserSchema.id) = ?",
            whereArgs: [id]
        )
    }

    /**
     * Delete an entity by its primary key.
     * - Parameter id: The primary key value
     * - Returns: Number of rows deleted
     * - Throws: Database errors
     */
    public func delete(id: Int64) throws -> Int {
        return try manager.delete(
            name: databaseName,
            table: AdvancedUserSchema.tableName,
            whereClause: "\(AdvancedUserSchema.id) = ?",
            whereArgs: [id]
        )
    }

    /**
     * Delete entities matching a WHERE clause.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - whereClause: SQL WHERE clause (without "WHERE" keyword)
     *   - whereArgs: Arguments for the WHERE clause
     * - Returns: Number of rows deleted
     * - Throws: Database errors
     */
    public func deleteWhere(whereClause: String, whereArgs: [Any?]? = nil) throws -> Int {
        return try manager.delete(
            name: databaseName,
            table: AdvancedUserSchema.tableName,
            whereClause: whereClause,
            whereArgs: whereArgs
        )
    }

    /**
     * Insert multiple entities in a single transaction.
     * - Parameter entities: Array of entities to insert
     * - Returns: Array of inserted row IDs
     * - Throws: Database errors
     */
    public func insertBatch(_ entities: [AdvancedUser]) throws -> [Int64] {
        return try manager.transaction(name: databaseName) { transaction in
            try entities.map { entity in
                try insert(entity) { values in
                    try transaction.insert(table: AdvancedUserSchema.tableName, values: values)
                }
            }
        }
    }

    /**
     * Update multiple entities in a single transaction.
     * - Parameter entities: Array of entities to update
     * - Returns: Total number of rows affected
     * - Throws: Database errors
     */
    public func updateBatch(_ entities: [AdvancedUser]) throws -> Int {
        return try manager.transaction(name: databaseName) { transaction in
            var totalAffected = 0
            for entity in entities {
                totalAffected += try update(entity) { values, id in
                    try transaction.update(
                        table: AdvancedUserSchema.tableName,
                        values: values,
                        whereClause: "\(AdvancedUserSchema.id) = ?",
                        whereArgs: [id]
                    )
                }
            }
            return totalAffected
        }
    }

    /**
     * Delete multiple entities by their IDs in a single transaction.
     * - Parameter ids: Array of primary key values
     * - Returns: Total number of rows deleted
     * - Throws: Database errors
     */
    public func deleteBatch(ids: [Int64]) throws -> Int {
        return try manager.transaction(name: databaseName) { transaction in
            var totalDeleted = 0
            for id in ids {
                totalDeleted += try transaction.delete(
                    table: AdvancedUserSchema.tableName,
                    whereClause: "\(AdvancedUserSchema.id) = ?",
                    whereArgs: [id]
                )
            }
            return totalDeleted
        }
    }

    /**
     * Find entities matching a WHERE clause with optional ordering and limit.
     * Important: `whereClause` and `orderBy` are trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - whereClause: SQL WHERE clause (without "WHERE" keyword)
     *   - whereArgs: Arguments for the WHERE clause
     *   - orderBy: Column to order by (e.g., "name ASC", "age DESC")
     *   - limit: Maximum number of results
     *   - offset: Number of results to skip
     * - Returns: Array of matching entities
     * - Throws: Database errors
     */
    public func findWhere(
        whereClause: String? = nil,
        whereArgs: [Any?]? = nil,
        orderBy: String? = nil,
        limit: Int? = nil,
        offset: Int? = nil
    ) throws -> [AdvancedUser] {
        var sql = "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        if let whereClause = whereClause {
            sql += " WHERE \(whereClause)"
        }
        if let orderBy = orderBy {
            sql += " ORDER BY \(orderBy)"
        }
        if let limit = limit {
            sql += " LIMIT \(limit)"
        } else if offset != nil {
            sql += " LIMIT -1"
        }
        if let offset = offset {
            sql += " OFFSET \(offset)"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]],
              let columns = result["columns"] as? [String] else {
            return []
        }
        var columnMap: [String: Int] = [:]
        for (index, column) in columns.enumerated() {
            columnMap[column] = index
        }
        return try rows.map { try fromRow(columnMap: columnMap, row: $0) }
    }

    /**
     * Count entities matching a WHERE clause.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - whereClause: SQL WHERE clause (without "WHERE" keyword)
     *   - whereArgs: Arguments for the WHERE clause
     * - Returns: Number of matching entities
     * - Throws: Database errors
     */
    public func count(whereClause: String? = nil, whereArgs: [Any?]? = nil) throws -> Int64 {
        let sql: String
        if let whereClause = whereClause {
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]],
              let count = rows.first?.first as? Int64 else {
            return 0
        }
        return count
    }

    /**
     * Get the maximum value of a column.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - column: Column name to get max value from
     *   - whereClause: Optional WHERE clause
     *   - whereArgs: Arguments for WHERE clause
     * - Returns: Maximum value or nil
     * - Throws: Database errors
     */
    public func max(column: String, whereClause: String? = nil, whereArgs: [Any?]? = nil) throws -> Any? {
        let sql: String
        if let whereClause = whereClause {
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first ?? nil
    }

    /**
     * Get the minimum value of a column.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - column: Column name to get min value from
     *   - whereClause: Optional WHERE clause
     *   - whereArgs: Arguments for WHERE clause
     * - Returns: Minimum value or nil
     * - Throws: Database errors
     */
    public func min(column: String, whereClause: String? = nil, whereArgs: [Any?]? = nil) throws -> Any? {
        let sql: String
        if let whereClause = whereClause {
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first ?? nil
    }

    /**
     * Get the average value of a column.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - column: Column name to get average from
     *   - whereClause: Optional WHERE clause
     *   - whereArgs: Arguments for WHERE clause
     * - Returns: Average value or nil
     * - Throws: Database errors
     */
    public func avg(column: String, whereClause: String? = nil, whereArgs: [Any?]? = nil) throws -> Double? {
        let sql: String
        if let whereClause = whereClause {
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first.flatMap { $0 }.flatMap(GeneratedValue.double)
    }

    /**
     * Get the sum of a column.
     * Important: `whereClause` is trusted SQL. Never pass user input; use `whereArgs` for values.
     * - Parameters:
     *   - column: Column name to sum
     *   - whereClause: Optional WHERE clause
     *   - whereArgs: Arguments for WHERE clause
     * - Returns: Sum value or nil
     * - Throws: Database errors
     */
    public func sum(column: String, whereClause: String? = nil, whereArgs: [Any?]? = nil) throws -> Double? {
        let sql: String
        if let whereClause = whereClause {
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(AdvancedUserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first.flatMap { $0 }.flatMap(GeneratedValue.double)
    }

    private func fromRow(columnMap: [String: Int], row values: [Any?]) throws -> AdvancedUser {
        let row = GeneratedRow(columnMap: columnMap, values: values)
        return AdvancedUser(
            id: try row.optional(AdvancedUserSchema.id, GeneratedValue.int64, expected: "Int64"),
            name: try row.required(AdvancedUserSchema.name, GeneratedValue.string, expected: "String"),
            phoneNumber: try row.optional(AdvancedUserSchema.phoneNumber, GeneratedValue.string, expected: "String"),
            address: try row.optional(AdvancedUserSchema.address, GeneratedValue.string, expected: "String"),
            country: try row.optional(AdvancedUserSchema.country, GeneratedValue.string, expected: "String"),
            zipCode: try row.optional(AdvancedUserSchema.zipCode, GeneratedValue.string, expected: "String"),
            age: try row.optional(AdvancedUserSchema.age, GeneratedValue.int64, expected: "Int64"),
            city: try row.optional(AdvancedUserSchema.city, GeneratedValue.string, expected: "String"),
            loginDuration: try row.optional(AdvancedUserSchema.loginDuration, GeneratedValue.timeInterval, expected: "TimeInterval"),
            profileUrl: try row.optional(AdvancedUserSchema.profileUrl, GeneratedValue.url, expected: "URL"),
            score: try row.optional(AdvancedUserSchema.score, GeneratedValue.double, expected: "Double"),
            status: try row.required(AdvancedUserSchema.status, { GeneratedValue.int64($0).flatMap(UserStatus.init(ordinal:)) }, expected: "UserStatus"),
            priority: try row.optional(AdvancedUserSchema.priority, { GeneratedValue.string($0).flatMap(Priority.init(rawValue:)) }, expected: "Priority"),
            createdAt: try row.required(AdvancedUserSchema.createdAt, GeneratedValue.date, expected: "Date"),
            isVerified: try row.required(AdvancedUserSchema.isVerified, GeneratedValue.bool, expected: "Bool")
        )
    }
}
