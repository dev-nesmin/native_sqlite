import Foundation
import shared_sqlite_ios

/**
 * Struct for Order.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
public struct Order {
    public let id: Int64?
    public let userId: Int64
    public let productId: Int64
    public let quantity: Int64
    public let totalPrice: Double
    public let status: OrderStatus
    public let notes: String?
    public let createdAt: Date
    public let updatedAt: Date?
    public let deliveredAt: Date?

    public init(
        id: Int64? = nil,
        userId: Int64,
        productId: Int64,
        quantity: Int64,
        totalPrice: Double,
        status: OrderStatus,
        notes: String? = nil,
        createdAt: Date,
        updatedAt: Date? = nil,
        deliveredAt: Date? = nil
    ) {
        self.id = id
        self.userId = userId
        self.productId = productId
        self.quantity = quantity
        self.totalPrice = totalPrice
        self.status = status
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deliveredAt = deliveredAt
    }
}

/**
 * Helper class for Order CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * let helper = OrderHelper(databaseName: "example_app")
 * let id = try helper.insert(Order(...))
 * let item = try helper.findById(id)
 * ```
 */
public class OrderHelper {
    private let databaseName: String
    private let manager = SharedSqliteManager.shared

    public init(databaseName: String) {
        self.databaseName = databaseName
    }

    public func insert(_ entity: Order) throws -> Int64 {
        return try insert(entity) { values in
            try manager.insert(name: databaseName, table: OrderSchema.tableName, values: values)
        }
    }

    private func insert(
        _ entity: Order,
        using write: ([String: Any?]) throws -> Int64
    ) throws -> Int64 {
        let values: [String: Any?] = [
            OrderSchema.userId: entity.userId,
            OrderSchema.productId: entity.productId,
            OrderSchema.quantity: entity.quantity,
            OrderSchema.totalPrice: entity.totalPrice,
            OrderSchema.status: entity.status.rawValue,
            OrderSchema.notes: entity.notes,
            OrderSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            OrderSchema.updatedAt: entity.updatedAt.map { GeneratedValue.milliseconds($0) },
            OrderSchema.deliveredAt: entity.deliveredAt.map { GeneratedValue.milliseconds($0) },
        ]
        if let id = entity.id {
            return try write(values.merging([OrderSchema.id: id]) { $1 })
        }
        return try write(values)
    }

    public func findById(_ id: Int64) throws -> Order? {
        let result = try manager.query(
            name: databaseName,
            sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(SharedSqliteManager.quoteIdentifier(OrderSchema.id)) = ? LIMIT 1",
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

    public func findAll() throws -> [Order] {
        let result = try manager.query(name: databaseName, sql: "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))")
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
    public func update(_ entity: Order) throws -> Int {
        return try update(entity) { values, id in
            try manager.update(
                name: databaseName,
                table: OrderSchema.tableName,
                values: values,
                whereClause: "\(OrderSchema.id) = ?",
                whereArgs: [id]
            )
        }
    }

    private func update(
        _ entity: Order,
        using write: ([String: Any?], Any?) throws -> Int
    ) throws -> Int {
        let values: [String: Any?] = [
            OrderSchema.userId: entity.userId,
            OrderSchema.productId: entity.productId,
            OrderSchema.quantity: entity.quantity,
            OrderSchema.totalPrice: entity.totalPrice,
            OrderSchema.status: entity.status.rawValue,
            OrderSchema.notes: entity.notes,
            OrderSchema.createdAt: GeneratedValue.milliseconds(entity.createdAt),
            OrderSchema.updatedAt: entity.updatedAt.map { GeneratedValue.milliseconds($0) },
            OrderSchema.deliveredAt: entity.deliveredAt.map { GeneratedValue.milliseconds($0) },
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
    public func upsert(_ entity: Order) throws -> Int64 {
        guard let id = entity.id else { return try insert(entity) }
        return try manager.transaction(name: databaseName) { transaction in
            let updated = try update(entity) { values, id in
                try transaction.update(
                    table: OrderSchema.tableName,
                    values: values,
                    whereClause: "\(OrderSchema.id) = ?",
                    whereArgs: [id]
                )
            }
            if updated > 0 { return id }
            _ = try insert(entity) { values in
                try transaction.insert(table: OrderSchema.tableName, values: values)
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
            table: OrderSchema.tableName,
            values: updates,
            whereClause: "\(OrderSchema.id) = ?",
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
            table: OrderSchema.tableName,
            whereClause: "\(OrderSchema.id) = ?",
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
            table: OrderSchema.tableName,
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
    public func insertBatch(_ entities: [Order]) throws -> [Int64] {
        return try manager.transaction(name: databaseName) { transaction in
            try entities.map { entity in
                try insert(entity) { values in
                    try transaction.insert(table: OrderSchema.tableName, values: values)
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
    public func updateBatch(_ entities: [Order]) throws -> Int {
        return try manager.transaction(name: databaseName) { transaction in
            var totalAffected = 0
            for entity in entities {
                totalAffected += try update(entity) { values, id in
                    try transaction.update(
                        table: OrderSchema.tableName,
                        values: values,
                        whereClause: "\(OrderSchema.id) = ?",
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
                    table: OrderSchema.tableName,
                    whereClause: "\(OrderSchema.id) = ?",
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
    ) throws -> [Order] {
        var sql = "SELECT * FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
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
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT COUNT(*) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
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
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MAX(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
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
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT MIN(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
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
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT AVG(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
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
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName)) WHERE \(whereClause)"
        } else {
            sql = "SELECT SUM(\(SharedSqliteManager.quoteIdentifier(column))) FROM \(SharedSqliteManager.quoteIdentifier(OrderSchema.tableName))"
        }
        let result = try manager.query(name: databaseName, sql: sql, arguments: whereArgs)
        guard let rows = result["rows"] as? [[Any?]] else { return nil }
        return rows.first?.first.flatMap { $0 }.flatMap(GeneratedValue.double)
    }

    private func fromRow(columnMap: [String: Int], row values: [Any?]) throws -> Order {
        let row = GeneratedRow(columnMap: columnMap, values: values)
        return Order(
            id: try row.optional(OrderSchema.id, GeneratedValue.int64, expected: "Int64"),
            userId: try row.required(OrderSchema.userId, GeneratedValue.int64, expected: "Int64"),
            productId: try row.required(OrderSchema.productId, GeneratedValue.int64, expected: "Int64"),
            quantity: try row.required(OrderSchema.quantity, GeneratedValue.int64, expected: "Int64"),
            totalPrice: try row.required(OrderSchema.totalPrice, GeneratedValue.double, expected: "Double"),
            status: try row.required(OrderSchema.status, { GeneratedValue.string($0).flatMap(OrderStatus.init(rawValue:)) }, expected: "OrderStatus"),
            notes: try row.optional(OrderSchema.notes, GeneratedValue.string, expected: "String"),
            createdAt: try row.required(OrderSchema.createdAt, GeneratedValue.date, expected: "Date"),
            updatedAt: try row.optional(OrderSchema.updatedAt, GeneratedValue.date, expected: "Date"),
            deliveredAt: try row.optional(OrderSchema.deliveredAt, GeneratedValue.date, expected: "Date")
        )
    }
}
