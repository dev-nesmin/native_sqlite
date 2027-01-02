@file:Suppress("UNCHECKED_CAST")

package com.example.shared_sqlite_example.generated

import dev.nesmin.shared_sqlite.SharedSqliteManager
import java.time.Instant

/**
 * Data class for StyledItem.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
data class StyledItem(
    val id: Long? = null,
    val name: String,
    /** Raw value stored by the Dart TypeConverter for `Color`. */
    val backgroundColor: Long,
    /** Raw value stored by the Dart TypeConverter for `Color?`. */
    val textColor: Long? = null,
    /** Raw JSON text of Dart `List<String>`. */
    val tags: String,
    val createdAt: Instant
)

/**
 * Helper class for StyledItem CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * val helper = StyledItemHelper("example_app")
 * val id = helper.insert(StyledItem(...))
 * val item = helper.findById(id)
 * ```
 */
class StyledItemHelper(private val databaseName: String) {

    fun insert(entity: StyledItem): Long {
        val values: Map<String, Any?> = mapOf(
            StyledItemSchema.NAME to entity.name,
            StyledItemSchema.BACKGROUND_COLOR to entity.backgroundColor,
            StyledItemSchema.TEXT_COLOR to entity.textColor,
            StyledItemSchema.TAGS to entity.tags,
            StyledItemSchema.CREATED_AT to entity.createdAt.toEpochMilli()
        ) + listOfNotNull(entity.id?.let { StyledItemSchema.ID to it })
        return SharedSqliteManager.Instance.insert(databaseName, StyledItemSchema.TABLE_NAME, values)
    }

    fun findById(id: Long): StyledItem? {
        val result = SharedSqliteManager.Instance.query(
            databaseName,
            "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.ID)} = ? LIMIT 1",
            listOf(id)
        )
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        if (rows.isEmpty()) return null
        val columns = result["columns"] as List<String>
        val columnMap = columns.withIndex().associate { it.value to it.index }
        return fromRow(columnMap, rows[0])
    }

    fun findAll(): List<StyledItem> {
        val result = SharedSqliteManager.Instance.query(databaseName, "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}")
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
    fun update(entity: StyledItem): Int {
        val values: Map<String, Any?> = mapOf(
            StyledItemSchema.NAME to entity.name,
            StyledItemSchema.BACKGROUND_COLOR to entity.backgroundColor,
            StyledItemSchema.TEXT_COLOR to entity.textColor,
            StyledItemSchema.TAGS to entity.tags,
            StyledItemSchema.CREATED_AT to entity.createdAt.toEpochMilli()
        )
        return SharedSqliteManager.Instance.update(
            databaseName,
            StyledItemSchema.TABLE_NAME,
            values,
            "${StyledItemSchema.ID} = ?",
            listOf(entity.id)
        )
    }

    /**
     * Insert an entity, or update the row that has its ID.
     * A conflict with another unique column is still an error.
     * @param entity The entity to store
     * @return The ID
     */
    fun upsert(entity: StyledItem): Long {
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
            StyledItemSchema.TABLE_NAME,
            updates,
            "${StyledItemSchema.ID} = ?",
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
            StyledItemSchema.TABLE_NAME,
            "${StyledItemSchema.ID} = ?",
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
            StyledItemSchema.TABLE_NAME,
            whereClause,
            whereArgs
        )
    }

    /**
     * Insert multiple entities in a single transaction.
     * @param entities List of entities to insert
     * @return List of inserted row IDs
     */
    fun insertBatch(entities: List<StyledItem>): List<Long> {
        return SharedSqliteManager.Instance.transaction(databaseName) {
            entities.map { insert(it) }
        }
    }

    /**
     * Update multiple entities in a single transaction.
     * @param entities List of entities to update
     * @return Total number of rows affected
     */
    fun updateBatch(entities: List<StyledItem>): Int {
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
    ): List<StyledItem> {
        val sql = buildString {
            append("SELECT * FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}")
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
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}"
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
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}"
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
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}"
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
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}"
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
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(StyledItemSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return (rows.firstOrNull()?.firstOrNull() as? Number)?.toDouble()
    }

    private fun fromRow(columnMap: Map<String, Int>, row: List<Any?>): StyledItem {
        return StyledItem(
            id = row[columnMap.getValue(StyledItemSchema.ID)]?.let { (it as Number).toLong() },
            name = row[columnMap.getValue(StyledItemSchema.NAME)] as String,
            backgroundColor = (row[columnMap.getValue(StyledItemSchema.BACKGROUND_COLOR)] as Number).toLong(),
            textColor = row[columnMap.getValue(StyledItemSchema.TEXT_COLOR)]?.let { (it as Number).toLong() },
            tags = row[columnMap.getValue(StyledItemSchema.TAGS)] as String,
            createdAt = Instant.ofEpochMilli((row[columnMap.getValue(StyledItemSchema.CREATED_AT)] as Number).toLong())
        )
    }
}
