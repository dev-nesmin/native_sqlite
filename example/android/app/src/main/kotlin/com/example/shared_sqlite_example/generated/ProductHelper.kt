@file:Suppress("UNCHECKED_CAST")

package com.example.shared_sqlite_example.generated

import dev.nesmin.shared_sqlite.SharedSqliteManager
import java.time.Instant

/**
 * Data class for Product.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 */
data class Product(
    val id: Long? = null,
    val name: String,
    val description: String? = null,
    val price: Double,
    val stock: Long,
    val isAvailable: Boolean,
    val categoryId: Long,
    val imageUrl: String? = null,
    val createdAt: Instant,
    val updatedAt: Instant? = null
)

/**
 * Helper class for Product CRUD operations.
 * AUTO-GENERATED from Dart - DO NOT EDIT MANUALLY
 * Create an instance for each native caller/database.
 *
 * Example usage (single isolate):
 * ```
 * val helper = ProductHelper("example_app")
 * val id = helper.insert(Product(...))
 * val item = helper.findById(id)
 * ```
 */
class ProductHelper(private val databaseName: String) {

    fun insert(entity: Product): Long {
        val values: Map<String, Any?> = mapOf(
            ProductSchema.NAME to entity.name,
            ProductSchema.DESCRIPTION to entity.description,
            ProductSchema.PRICE to entity.price,
            ProductSchema.STOCK to entity.stock,
            ProductSchema.IS_AVAILABLE to if (entity.isAvailable) 1L else 0L,
            ProductSchema.CATEGORY_ID to entity.categoryId,
            ProductSchema.IMAGE_URL to entity.imageUrl,
            ProductSchema.CREATED_AT to entity.createdAt.toEpochMilli(),
            ProductSchema.UPDATED_AT to entity.updatedAt?.let { it.toEpochMilli() }
        ) + listOfNotNull(entity.id?.let { ProductSchema.ID to it })
        return SharedSqliteManager.Instance.insert(databaseName, ProductSchema.TABLE_NAME, values)
    }

    fun findById(id: Long): Product? {
        val result = SharedSqliteManager.Instance.query(
            databaseName,
            "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE ${SharedSqliteManager.quoteIdentifier(ProductSchema.ID)} = ? LIMIT 1",
            listOf(id)
        )
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        if (rows.isEmpty()) return null
        val columns = result["columns"] as List<String>
        val columnMap = columns.withIndex().associate { it.value to it.index }
        return fromRow(columnMap, rows[0])
    }

    fun findAll(): List<Product> {
        val result = SharedSqliteManager.Instance.query(databaseName, "SELECT * FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}")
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
    fun update(entity: Product): Int {
        val values: Map<String, Any?> = mapOf(
            ProductSchema.NAME to entity.name,
            ProductSchema.DESCRIPTION to entity.description,
            ProductSchema.PRICE to entity.price,
            ProductSchema.STOCK to entity.stock,
            ProductSchema.IS_AVAILABLE to if (entity.isAvailable) 1L else 0L,
            ProductSchema.CATEGORY_ID to entity.categoryId,
            ProductSchema.IMAGE_URL to entity.imageUrl,
            ProductSchema.CREATED_AT to entity.createdAt.toEpochMilli(),
            ProductSchema.UPDATED_AT to entity.updatedAt?.let { it.toEpochMilli() }
        )
        return SharedSqliteManager.Instance.update(
            databaseName,
            ProductSchema.TABLE_NAME,
            values,
            "${ProductSchema.ID} = ?",
            listOf(entity.id)
        )
    }

    /**
     * Insert an entity, or update the row that has its ID.
     * A conflict with another unique column is still an error.
     * @param entity The entity to store
     * @return The ID
     */
    fun upsert(entity: Product): Long {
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
            ProductSchema.TABLE_NAME,
            updates,
            "${ProductSchema.ID} = ?",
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
            ProductSchema.TABLE_NAME,
            "${ProductSchema.ID} = ?",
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
            ProductSchema.TABLE_NAME,
            whereClause,
            whereArgs
        )
    }

    /**
     * Insert multiple entities in a single transaction.
     * @param entities List of entities to insert
     * @return List of inserted row IDs
     */
    fun insertBatch(entities: List<Product>): List<Long> {
        return SharedSqliteManager.Instance.transaction(databaseName) {
            entities.map { insert(it) }
        }
    }

    /**
     * Update multiple entities in a single transaction.
     * @param entities List of entities to update
     * @return Total number of rows affected
     */
    fun updateBatch(entities: List<Product>): Int {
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
    ): List<Product> {
        val sql = buildString {
            append("SELECT * FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}")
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
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT COUNT(*) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}"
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
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MAX(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}"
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
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT MIN(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}"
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
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT AVG(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}"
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
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)} WHERE $whereClause"
        } else {
            "SELECT SUM(${SharedSqliteManager.quoteIdentifier(column)}) FROM ${SharedSqliteManager.quoteIdentifier(ProductSchema.TABLE_NAME)}"
        }
        val result = SharedSqliteManager.Instance.query(databaseName, sql, whereArgs)
        val rows = result["rows"] as? List<List<Any?>> ?: return null
        return (rows.firstOrNull()?.firstOrNull() as? Number)?.toDouble()
    }

    private fun fromRow(columnMap: Map<String, Int>, row: List<Any?>): Product {
        return Product(
            id = row[columnMap.getValue(ProductSchema.ID)]?.let { (it as Number).toLong() },
            name = row[columnMap.getValue(ProductSchema.NAME)] as String,
            description = row[columnMap.getValue(ProductSchema.DESCRIPTION)]?.let { it as String },
            price = (row[columnMap.getValue(ProductSchema.PRICE)] as Number).toDouble(),
            stock = (row[columnMap.getValue(ProductSchema.STOCK)] as Number).toLong(),
            isAvailable = (row[columnMap.getValue(ProductSchema.IS_AVAILABLE)] as Number).toLong() == 1L,
            categoryId = (row[columnMap.getValue(ProductSchema.CATEGORY_ID)] as Number).toLong(),
            imageUrl = row[columnMap.getValue(ProductSchema.IMAGE_URL)]?.let { it as String },
            createdAt = Instant.ofEpochMilli((row[columnMap.getValue(ProductSchema.CREATED_AT)] as Number).toLong()),
            updatedAt = row[columnMap.getValue(ProductSchema.UPDATED_AT)]?.let { Instant.ofEpochMilli((it as Number).toLong()) }
        )
    }
}
