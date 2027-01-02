@file:Suppress("UNCHECKED_CAST")

package com.example.shared_sqlite_example.generated

import dev.nesmin.shared_sqlite.SharedSqliteManager
import java.time.Instant

/**
 * Data class for User.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
data class User(
    val id: Long? = null,
    val name: String,
    val email: String,
    val phoneNumber: String? = null,
    val address: String? = null,
    val age: Long,
    val isActive: Boolean,
    val createdAt: Instant,
    val updatedAt: Instant? = null
)

/**
 * Helper class for User CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * val helper = UserHelper("example_app")
 * val id = helper.insert(User(...))
 * val item = helper.findById(id)
 * ```
 */
class UserHelper(private val databaseName: String) {

    fun insert(entity: User): Long {
        val values: Map<String, Any?> = mapOf(
            UserSchema.NAME to entity.name,
            UserSchema.EMAIL to entity.email,
            UserSchema.PHONE_NUMBER to entity.phoneNumber,
            UserSchema.ADDRESS to entity.address,
            UserSchema.AGE to entity.age,
            UserSchema.IS_ACTIVE to if (entity.isActive) 1L else 0L,
            UserSchema.CREATED_AT to entity.createdAt.toEpochMilli(),
            UserSchema.UPDATED_AT to entity.updatedAt?.let { it.toEpochMilli() }
        ) + listOfNotNull(entity.id?.let { UserSchema.ID to it })
        return SharedSqliteManager.Instance.insert(databaseName, UserSchema.TABLE_NAME, values)
    }

    fun findById(id: Long): User? {
        val result = SharedSqliteManager.Instance.query(
            databaseName,
            "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE ${SharedSqliteManager.quoteIdentifier(UserSchema.ID)} = ? LIMIT 1",
            listOf(id)
        )
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        if (rows.isEmpty()) return null
        val columns = result["columns"] as List<String>
        val columnMap = columns.withIndex().associate { it.value to it.index }
        return fromRow(columnMap, rows[0])
    }

    fun findAll(): List<User> {
        val result = SharedSqliteManager.Instance.query(databaseName, "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}")
        val rows = result["rows"] as? List<List<Any?>> ?: return emptyList()
        val columns = result["columns"] as List<String>
        val columnMap = columns.withIndex().associate { it.value to it.index }
        return rows.map { fromRow(columnMap, it) }
    }

    /**
     * Update an existing entity.
     * @param entity The entity to update (must have a valid primary key)
     * @return Number of rows affected
     */
    fun update(entity: User): Int {
        val values: Map<String, Any?> = mapOf(
            UserSchema.NAME to entity.name,
            UserSchema.EMAIL to entity.email,
            UserSchema.PHONE_NUMBER to entity.phoneNumber,
            UserSchema.ADDRESS to entity.address,
            UserSchema.AGE to entity.age,
            UserSchema.IS_ACTIVE to if (entity.isActive) 1L else 0L,
            UserSchema.CREATED_AT to entity.createdAt.toEpochMilli(),
            UserSchema.UPDATED_AT to entity.updatedAt?.let { it.toEpochMilli() }
        )
        return SharedSqliteManager.Instance.update(
            databaseName,
            UserSchema.TABLE_NAME,
            values,
            "${UserSchema.ID} = ?",
            listOf(entity.id)
        )
    }

    /**
     * Insert an entity, or update the row that has its ID.
     * A conflict with another unique column is still an error.
     * @param entity The entity to store
     * @return The ID
     */
    fun upsert(entity: User): Long {
        val id = entity.id ?: return insert(entity)
        return SharedSqliteManager.Instance.transaction(databaseName) {
            if (update(entity) == 0) insert(entity)
            id
        }
    }

    /**
     * Update specific fields of an entity.
     * @param id The primary key value
     * @param updates Map of column names to new values
     * @return Number of rows affected
     */
    fun updatePartial(id: Long, updates: Map<String, Any?>): Int {
        return SharedSqliteManager.Instance.update(
            databaseName,
            UserSchema.TABLE_NAME,
            updates,
            "${UserSchema.ID} = ?",
            listOf(id)
        )
    }

    /**
     * Delete an entity by its primary key.
     * @param id The primary key value
     * @return Number of rows deleted
     */
    fun delete(id: Long): Int {
        return SharedSqliteManager.Instance.delete(
            databaseName,
            UserSchema.TABLE_NAME,
            "${UserSchema.ID} = ?",
            listOf(id)
        )
    }

    /**
     * Delete entities matching a WHERE clause.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param whereClause SQL WHERE clause (without "WHERE" keyword)
     * @param whereArgs Arguments for the WHERE clause
     * @return Number of rows deleted
     */
    fun deleteWhere(whereClause: String, whereArgs: List<Any?>? = null): Int {
        return SharedSqliteManager.Instance.delete(
            databaseName,
            UserSchema.TABLE_NAME,
            whereClause,
            whereArgs
        )
    }

    /**
     * Insert multiple entities in a single transaction.
     * @param entities List of entities to insert
     * @return List of inserted row IDs
     */
    fun insertBatch(entities: List<User>): List<Long> {
        return SharedSqliteManager.Instance.transaction(databaseName) {
            entities.map { insert(it) }
        }
    }

    /**
     * Update multiple entities in a single transaction.
     * @param entities List of entities to update
     * @return Total number of rows affected
     */
    fun updateBatch(entities: List<User>): Int {
        return SharedSqliteManager.Instance.transaction(databaseName) {
            entities.sumOf { update(it) }
        }
    }

    /**
     * Delete multiple entities by their IDs in a single transaction.
     * @param ids List of primary key values
     * @return Total number of rows deleted
     */
    fun deleteBatch(ids: List<Long>): Int {
        return SharedSqliteManager.Instance.transaction(databaseName) {
            ids.sumOf { delete(it) }
        }
    }

    /**
     * Find entities matching a WHERE clause with optional ordering and limit.
     * IMPORTANT: whereClause and orderBy are trusted SQL. Never pass user input; use whereArgs for values.
     * @param whereClause SQL WHERE clause (without "WHERE" keyword)
     * @param whereArgs Arguments for the WHERE clause
     * @param orderBy Column to order by (e.g., "name ASC", "age DESC")
     * @param limit Maximum number of results
     * @param offset Number of results to skip
     * @return List of matching entities
     */
    fun findWhere(
        whereClause: String? = null,
        whereArgs: List<Any?>? = null,
        orderBy: String? = null,
        limit: Int? = null,
        offset: Int? = null
    ): List<User> {
        val sql = buildString {
            append("SELECT * FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}")
            whereClause?.let { append(" WHERE $it") }
            orderBy?.let { append(" ORDER BY $it") }
            if (limit != null) {
                append(" LIMIT $limit")
            } else if (offset != null) {
                append(" LIMIT -1")
            }
            offset?.let { append(" OFFSET $it") }
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return emptyList()
        val columns = result["columns"] as List<String>
        val columnMap = columns.withIndex().associate { it.value to it.index }
        return rows.map { fromRow(columnMap, it) }
    }

    /**
     * Count entities matching a WHERE clause.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param whereClause SQL WHERE clause (without "WHERE" keyword)
     * @param whereArgs Arguments for the WHERE clause
     * @return Number of matching entities
     */
    fun count(whereClause: String? = null, whereArgs: List<Any?>? = null): Long {
        val sql = if (whereClause != null) {
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return 0
        return (rows.firstOrNull()?.firstOrNull() as? Long) ?: 0
    }

    /**
     * Get the maximum value of a column.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param column Column name to get max value from
     * @param whereClause Optional WHERE clause
     * @param whereArgs Arguments for WHERE clause
     * @return Maximum value or null
     */
    fun max(column: String, whereClause: String? = null, whereArgs: List<Any?>? = null): Any? {
        val sql = if (whereClause != null) {
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return rows.firstOrNull()?.firstOrNull()
    }

    /**
     * Get the minimum value of a column.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param column Column name to get min value from
     * @param whereClause Optional WHERE clause
     * @param whereArgs Arguments for WHERE clause
     * @return Minimum value or null
     */
    fun min(column: String, whereClause: String? = null, whereArgs: List<Any?>? = null): Any? {
        val sql = if (whereClause != null) {
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return rows.firstOrNull()?.firstOrNull()
    }

    /**
     * Get the average value of a column.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param column Column name to get average from
     * @param whereClause Optional WHERE clause
     * @param whereArgs Arguments for WHERE clause
     * @return Average value or null
     */
    fun avg(column: String, whereClause: String? = null, whereArgs: List<Any?>? = null): Double? {
        val sql = if (whereClause != null) {
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return (rows.firstOrNull()?.firstOrNull() as? Number)?.toDouble()
    }

    /**
     * Get the sum of a column.
     * IMPORTANT: whereClause is trusted SQL. Never pass user input; use whereArgs for values.
     * @param column Column name to sum
     * @param whereClause Optional WHERE clause
     * @param whereArgs Arguments for WHERE clause
     * @return Sum value or null
     */
    fun sum(column: String, whereClause: String? = null, whereArgs: List<Any?>? = null): Double? {
        val sql = if (whereClause != null) {
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(UserSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return (rows.firstOrNull()?.firstOrNull() as? Number)?.toDouble()
    }

    private fun fromRow(columnMap: Map<String, Int>, row: List<Any?>): User {
        return User(
            id = row[columnMap.getValue(UserSchema.ID)]?.let { (it as Number).toLong() },
            name = row[columnMap.getValue(UserSchema.NAME)] as String,
            email = row[columnMap.getValue(UserSchema.EMAIL)] as String,
            phoneNumber = row[columnMap.getValue(UserSchema.PHONE_NUMBER)]?.let { it as String },
            address = row[columnMap.getValue(UserSchema.ADDRESS)]?.let { it as String },
            age = (row[columnMap.getValue(UserSchema.AGE)] as Number).toLong(),
            isActive = (row[columnMap.getValue(UserSchema.IS_ACTIVE)] as Number).toLong() == 1L,
            createdAt = Instant.ofEpochMilli((row[columnMap.getValue(UserSchema.CREATED_AT)] as Number).toLong()),
            updatedAt = row[columnMap.getValue(UserSchema.UPDATED_AT)]?.let { Instant.ofEpochMilli((it as Number).toLong()) }
        )
    }
}
