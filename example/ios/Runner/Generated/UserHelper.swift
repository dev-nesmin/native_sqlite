import Foundation
import shared_sqlite_ios

/**
 * Struct for User.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
public struct User {
    public let id: Int64?
    public let name: String
    public let email: String
    public let phoneNumber: String?
    public let address: String?
    public let age: Int64
    public let isActive: Bool
    public let createdAt: Date
    public let updatedAt: Date?

    public init(
        id: Int64? = nil,
        name: String,
        email: String,
        phoneNumber: String? = nil,
        address: String? = nil,
        age: Int64,
        isActive: Bool,
        createdAt: Date,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.email = email
        self.phoneNumber = phoneNumber
        self.address = address
        self.age = age
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/**
 * Helper class for User CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * let helper = UserHelper(databaseName: "example_app")
 * let id = try helper.insert(User(...))
 * let item = try helper.findById(id)
 * ```
 */
public class UserHelper {
    private let databaseName: String
    private let manager = SharedSqliteManager.shared

    public init(databaseName: String) {
        self.databaseName = databaseName
    }

    public func insert(_ entity: User) throws -> Int64 {
        return try insert(entity) { values in
            try manager.insert(name: databaseName, table: UserSchema.tableName, values: values)
        }
    }

    private func insert(
        _ entity: User,
        using write: ([String: Any?]) throws -> Int64
    ) throws -> Int64 {
        let values: [String: Any?] = [
            UserSchema.name: entity.name,
            UserSchema.email: entity.email,
            UserSchema.phoneNumber: entity.phoneNumber,
            UserSchema.address: entity.address,
            UserSchema.age: entity.age,
            UserSchema.isActive: (entity.isActive ? Int64(1) : Int64(0)),
            UserSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            UserSchema.updatedAt: entity.updatedAt.map { GeneratedValue.milliseconds($0) },
        ]
        if let id = entity.id {
            return try write(values.merging([UserSchema.id: id]) { $1 })
        }
        return try write(values)
    }

    public func findById(_ id: Int64) throws -> User? {
        let result = try manager.query(
            name: databaseName,
            sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(SharedSqliteManager.quoteIdentifier(UserSchema.id)) = ? LIMIT 1",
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

    public func findAll() throws -> [User] {
        let result = try manager.query(name: databaseName, sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))")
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
    public func update(_ entity: User) throws -> Int {
        return try update(entity) { values, id in
            try manager.update(
                name: databaseName,
                table: UserSchema.tableName,
                values: values,
                whereClause: "\(UserSchema.id) = ?",
                whereArgs: [id]
            )
        }
    }

    private func update(
        _ entity: User,
        using write: ([String: Any?], Any?) throws -> Int
    ) throws -> Int {
        let values: [String: Any?] = [
            UserSchema.name: entity.name,
            UserSchema.email: entity.email,
            UserSchema.phoneNumber: entity.phoneNumber,
            UserSchema.address: entity.address,
            UserSchema.age: entity.age,
            UserSchema.isActive: (entity.isActive ? Int64(1) : Int64(0)),
            UserSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            UserSchema.updatedAt: entity.updatedAt.map { GeneratedValue.milliseconds($0) },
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
    public func upsert(_ entity: User) throws -> Int64 {
        guard let id = entity.id else { return try insert(entity) }
        return try manager.transaction(name: databaseName) { transaction in
            let updated = try update(entity) { values, id in
                try transaction.update(
                    table: UserSchema.tableName,
                    values: values,
                    whereClause: "\(UserSchema.id) = ?",
                    whereArgs: [id]
                )
            }
            if updated > 0 { return id }
            _ = try insert(entity) { values in
                try transaction.insert(table: UserSchema.tableName, values: values)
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
            table: UserSchema.tableName,
            values: updates,
            whereClause: "\(UserSchema.id) = ?",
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
            table: UserSchema.tableName,
            whereClause: "\(UserSchema.id) = ?",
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
            table: UserSchema.tableName,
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
    public func insertBatch(_ entities: [User]) throws -> [Int64] {
        return try manager.transaction(name: databaseName) { transaction in
            try entities.map { entity in
                try insert(entity) { values in
                    try transaction.insert(table: UserSchema.tableName, values: values)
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
    public func updateBatch(_ entities: [User]) throws -> Int {
        return try manager.transaction(name: databaseName) { transaction in
            var totalAffected = 0
            for entity in entities {
                totalAffected += try update(entity) { values, id in
                    try transaction.update(
                        table: UserSchema.tableName,
                        values: values,
                        whereClause: "\(UserSchema.id) = ?",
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
                    table: UserSchema.tableName,
                    whereClause: "\(UserSchema.id) = ?",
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
    ) throws -> [User] {
        var sql = "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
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
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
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
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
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
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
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
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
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
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(UserSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first.flatMap { $0 }.flatMap(GeneratedValue.double)
    }

    private func fromRow(columnMap: [String: Int], row values: [Any?]) throws -> User {
        let row = GeneratedRow(columnMap: columnMap, values: values)
        return User(
            id: try row.optional(UserSchema.id, GeneratedValue.int64, expected: "Int64"),
            name: try row.required(UserSchema.name, GeneratedValue.string, expected: "String"),
            email: try row.required(UserSchema.email, GeneratedValue.string, expected: "String"),
            phoneNumber: try row.optional(UserSchema.phoneNumber, GeneratedValue.string, expected: "String"),
            address: try row.optional(UserSchema.address, GeneratedValue.string, expected: "String"),
            age: try row.required(UserSchema.age, GeneratedValue.int64, expected: "Int64"),
            isActive: try row.required(UserSchema.isActive, GeneratedValue.bool, expected: "Bool"),
            createdAt: try row.required(UserSchema.createdAt, GeneratedValue.date, expected: "Date"),
            updatedAt: try row.optional(UserSchema.updatedAt, GeneratedValue.date, expected: "Date")
        )
    }
}
