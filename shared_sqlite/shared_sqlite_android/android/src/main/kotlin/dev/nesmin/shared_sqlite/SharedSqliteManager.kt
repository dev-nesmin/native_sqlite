package dev.nesmin.shared_sqlite

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.CursorWindow
import android.database.DatabaseUtils
import android.database.sqlite.SQLiteCursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import android.database.sqlite.SQLiteException
import android.database.sqlite.SQLiteOpenHelper
import android.database.sqlite.SQLiteProgram
import android.os.Build
import android.os.Looper
import java.io.File
import java.io.FileOutputStream
import java.lang.ref.WeakReference
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/** Receives the tables of a committed change; an empty set means any table. */
fun interface SharedSqliteChangeListener {
    fun onChange(name: String, tables: Set<String>)
}

/**
 * Singleton manager for SQLite databases.
 *
 * This manager handles multiple databases and ensures thread-safe access.
 * It can be used directly from native Android code (e.g., WorkManager, Services)
 * without going through Flutter method channels.
 *
 * Example usage from native Android code:
 * ```kotlin
 * // In a WorkManager or Service
 * SharedSqliteManager.Instance.initialize(applicationContext)
 * val db = SharedSqliteManager.Instance.getDatabase("location_db")
 * db.insert("locations", null, ContentValues().apply {
 *     put("latitude", 37.7749)
 *     put("longitude", -122.4194)
 *     put("timestamp", System.currentTimeMillis())
 * })
 * ```
 */
open class SharedSqliteManager {
    companion object {
        val Instance = SharedSqliteManager()

        /** Size of the buffer that has to hold a complete result row. */
        private const val WINDOW_BYTES = 16 * 1024 * 1024

        /** Marks a pending change whose tables are unknown. */
        private const val UNKNOWN_TABLE = ""

        /** Quotes a SQLite identifier and escapes embedded double quotes. */
        @JvmStatic
        fun quoteIdentifier(identifier: String): String =
            "\"${identifier.replace("\"", "\"\"")}\""

        /** Rejects SQL strings containing more than one executable statement. */
        @JvmStatic
        fun requireSingleStatement(sql: String) {
            var statements = 0
            var hasSql = false
            var index = 0
            // A trigger contains statements of its own and ends with "; END".
            val firstWords = mutableListOf<String>()
            var isTrigger = false
            var afterSemicolon = false
            var triggerEnded = false

            while (index < sql.length) {
                val char = sql[index]
                when {
                    char.isWhitespace() -> index++
                    char == '-' && index + 1 < sql.length && sql[index + 1] == '-' -> {
                        index += 2
                        while (index < sql.length && sql[index] != '\n' && sql[index] != '\r') {
                            index++
                        }
                    }
                    char == '/' && index + 1 < sql.length && sql[index + 1] == '*' -> {
                        index += 2
                        while (index + 1 < sql.length &&
                            !(sql[index] == '*' && sql[index + 1] == '/')
                        ) {
                            index++
                        }
                        index = minOf(index + 2, sql.length)
                    }
                    char == ';' -> {
                        if (isTrigger && !triggerEnded) {
                            afterSemicolon = true
                        } else if (hasSql) {
                            statements++
                            hasSql = false
                            isTrigger = false
                            firstWords.clear()
                        }
                        index++
                    }
                    char.isLetter() || char == '_' -> {
                        hasSql = true
                        val start = index
                        while (index < sql.length &&
                            (sql[index].isLetterOrDigit() || sql[index] == '_' || sql[index] == '$')
                        ) {
                            index++
                        }
                        val word = sql.substring(start, index).uppercase(Locale.ROOT)
                        if (isTrigger) {
                            triggerEnded = afterSemicolon && word == "END"
                            afterSemicolon = false
                        } else if (firstWords.size < 3) {
                            firstWords += word
                            isTrigger = word == "TRIGGER" && firstWords[0] == "CREATE" &&
                                (firstWords.size == 2 || firstWords[1] in setOf("TEMP", "TEMPORARY"))
                            afterSemicolon = false
                            triggerEnded = false
                        }
                    }
                    char == '\'' || char == '"' || char == '`' -> {
                        hasSql = true
                        afterSemicolon = false
                        val quote = char
                        index++
                        while (index < sql.length) {
                            if (sql[index] == quote) {
                                if (index + 1 < sql.length && sql[index + 1] == quote) {
                                    index += 2
                                } else {
                                    index++
                                    break
                                }
                            } else {
                                index++
                            }
                        }
                    }
                    char == '[' -> {
                        hasSql = true
                        afterSemicolon = false
                        index++
                        while (index < sql.length && sql[index] != ']') index++
                        if (index < sql.length) index++
                    }
                    else -> {
                        hasSql = true
                        afterSemicolon = false
                        index++
                    }
                }

                if (statements > 1) {
                    throw IllegalArgumentException(
                        "Exactly one SQL statement is allowed per string"
                    )
                }
            }

            if (hasSql) statements++
            if (statements > 1) {
                throw IllegalArgumentException(
                    "Exactly one SQL statement is allowed per string"
                )
            }
        }

        private fun executeConfigurationSql(db: SQLiteDatabase, sql: String) {
            requireSingleStatement(sql)
            if (sql.trimStart().startsWith("PRAGMA", ignoreCase = true)) {
                db.rawQuery(sql, null).use { cursor ->
                    while (cursor.moveToNext()) {
                        // Some assignment PRAGMAs return their configured value.
                    }
                }
            } else {
                db.execSQL(sql)
            }
        }

        private fun configsMatch(left: DatabaseConfig, right: DatabaseConfig): Boolean =
            left.name == right.name &&
                left.version == right.version &&
                sqlListsMatch(left.onCreate, right.onCreate) &&
                sqlListsMatch(left.onUpgrade, right.onUpgrade) &&
                sqlListsMatch(left.onConfigure, right.onConfigure) &&
                migrationMapsMatch(left.migrations, right.migrations) &&
                left.enableWAL == right.enableWAL &&
                left.enableForeignKeys == right.enableForeignKeys &&
                left.busyTimeout == right.busyTimeout &&
                left.readOnly == right.readOnly &&
                left.directory == right.directory

        private fun sqlListsMatch(left: List<String>?, right: List<String>?): Boolean {
            if (left == null || right == null) return left == right
            return left.size == right.size && left.indices.all { index ->
                sqlTokens(left[index]) == sqlTokens(right[index])
            }
        }

        private fun migrationMapsMatch(
            left: Map<Int, List<String>>?,
            right: Map<Int, List<String>>?
        ): Boolean {
            if (left == null || right == null) return left == right
            return left.keys == right.keys && left.all { (version, statements) ->
                sqlListsMatch(statements, right[version])
            }
        }

        private fun sqlTokens(sql: String): String {
            val result = StringBuilder()
            var index = 0

            fun addToken(token: String) {
                if (result.isNotEmpty()) result.append('\u001f')
                result.append(token)
            }

            while (index < sql.length) {
                val char = sql[index]
                when {
                    char.isWhitespace() -> index++
                    char == '-' && index + 1 < sql.length && sql[index + 1] == '-' -> {
                        index += 2
                        while (index < sql.length && sql[index] != '\n' && sql[index] != '\r') {
                            index++
                        }
                    }
                    char == '/' && index + 1 < sql.length && sql[index + 1] == '*' -> {
                        index += 2
                        while (index + 1 < sql.length &&
                            !(sql[index] == '*' && sql[index + 1] == '/')
                        ) {
                            index++
                        }
                        index = minOf(index + 2, sql.length)
                    }
                    char == '\'' || char == '"' || char == '`' -> {
                        val start = index++
                        while (index < sql.length) {
                            if (sql[index] == char) {
                                if (index + 1 < sql.length && sql[index + 1] == char) {
                                    index += 2
                                } else {
                                    index++
                                    break
                                }
                            } else {
                                index++
                            }
                        }
                        addToken(sql.substring(start, index))
                    }
                    char == '[' -> {
                        val start = index++
                        while (index < sql.length && sql[index] != ']') index++
                        if (index < sql.length) index++
                        addToken(sql.substring(start, index))
                    }
                    char.isLetterOrDigit() || char == '_' || char == '$' -> {
                        val start = index++
                        while (index < sql.length &&
                            (sql[index].isLetterOrDigit() || sql[index] == '_' || sql[index] == '$')
                        ) {
                            index++
                        }
                        addToken(sql.substring(start, index))
                    }
                    else -> {
                        addToken(char.toString())
                        index++
                    }
                }
            }
            return result.toString()
        }
    }

    private lateinit var appContext: Context
    private val databases = ConcurrentHashMap<String, SQLiteDatabase>()
    private val helpers = ConcurrentHashMap<String, DatabaseHelper>()
    private val databaseConfigs = ConcurrentHashMap<String, DatabaseConfig>()
    private val referenceCounts = ConcurrentHashMap<String, Int>()
    private val activeTransactions = ConcurrentHashMap<String, String>()
    private val executors = ConcurrentHashMap<String, java.util.concurrent.ExecutorService>()
    private val pendingChanges = ConcurrentHashMap<String, MutableSet<String>>()
    private val changeListeners =
        CopyOnWriteArrayList<WeakReference<SharedSqliteChangeListener>>()

    /** Calls [listener] after every committed change while its owner keeps it. */
    fun addChangeListener(listener: SharedSqliteChangeListener) {
        changeListeners.add(WeakReference(listener))
    }

    /**
     * Tells Flutter that [tables] of the database [name] changed, so matching
     * `watch()` queries refresh at once. No tables means any table.
     *
     * This class reports its own writes. Call this after committing work done
     * directly on the [SQLiteDatabase] returned by [getDatabase].
     */
    fun notifyChanges(name: String, vararg tables: String) {
        val changed = tables.toSet()
        changeListeners.forEach { reference ->
            val listener = reference.get()
            if (listener == null) {
                changeListeners.remove(reference)
            } else {
                // The write is already committed, so it must not appear to fail.
                runCatching { listener.onChange(name, changed) }
            }
        }
    }

    /**
     * Reports a completed write now, or when its transaction commits. A null
     * [table] means the changed tables are unknown.
     */
    private fun recordChange(name: String, table: String?) {
        when {
            // Only this thread's own transaction counts. There is no pending
            // set for one on the raw database, whose owner reports it.
            databases[name]?.inTransaction() == true ->
                pendingChanges[name]?.add(table ?: UNKNOWN_TABLE)
            table == null -> notifyChanges(name)
            else -> notifyChanges(name, table)
        }
    }

    // Guards starting, ending and waiting for transactions.
    private val transactionLock = ReentrantLock()
    private val transactionEnded = transactionLock.newCondition()
    private val deferredActions = HashMap<String, MutableList<() -> Unit>>()
    private val transactionOwners = ConcurrentHashMap<String, () -> Boolean>()
    private val watchedTransactions: MutableSet<String> = ConcurrentHashMap.newKeySet()
    private val ownerWatcher by lazy {
        Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "shared-sqlite-watcher").apply { isDaemon = true }
        }
    }

    /**
     * Keeps [action] until the active transaction of [name] ends, or returns
     * false if there is none.
     *
     * The transactions of all Dart isolates run on the database's worker, so
     * waiting there would block the call that ends the transaction.
     */
    internal open fun deferUntilIdle(name: String, action: () -> Unit): Boolean {
        transactionLock.withLock {
            if (!activeTransactions.containsKey(name)) return false
            deferredActions.getOrPut(name) { mutableListOf() }.add(action)
        }
        watchTransactionOwner(name)
        return true
    }

    /**
     * Ties a transaction started on the worker to a Dart isolate. If the isolate
     * ends first, the transaction is rolled back as soon as someone else needs
     * the database.
     */
    internal open fun setTransactionOwner(name: String, isRunning: () -> Boolean) {
        transactionOwners[name] = isRunning
    }

    /** Starts watching the active transaction, once, for an isolate that ended. */
    private fun watchTransactionOwner(name: String) {
        val transactionId = activeTransactions[name] ?: return
        if (watchedTransactions.add(transactionId)) checkTransactionOwner(name, transactionId)
    }

    private fun checkTransactionOwner(name: String, transactionId: String) {
        ownerWatcher.schedule({
            if (activeTransactions[name] != transactionId) {
                watchedTransactions.remove(transactionId)
            } else if (transactionOwners[name]?.invoke() == false) {
                dispatch(name) {
                    watchedTransactions.remove(transactionId)
                    if (activeTransactions[name] == transactionId) {
                        runCatching { endTransaction(name, transactionId, commit = false) }
                    }
                }
            } else {
                checkTransactionOwner(name, transactionId)
            }
        }, 500, TimeUnit.MILLISECONDS)
    }

    /** Waits for the active transaction; call with [transactionLock] held. */
    private fun awaitTransactionEnd(name: String) {
        var remaining = TimeUnit.MILLISECONDS.toNanos(
            (databaseConfigs[name]?.busyTimeout ?: 0).toLong()
        )
        while (activeTransactions.containsKey(name)) {
            if (remaining <= 0) {
                throw SQLiteDatabaseLockedException(
                    "Database $name is busy with another transaction (code 5 SQLITE_BUSY)"
                )
            }
            remaining = transactionEnded.awaitNanos(remaining)
        }
    }

    private fun releaseTransaction(name: String) {
        val deferred = transactionLock.withLock {
            activeTransactions.remove(name)
            transactionOwners.remove(name)
            pendingChanges.remove(name)
            transactionEnded.signalAll()
            deferredActions.remove(name).orEmpty()
        }
        deferred.forEach { it() }
    }

    /** Ends the transaction on [db], also when its commit fails. */
    private fun finishTransaction(name: String, db: SQLiteDatabase) {
        try {
            db.endTransaction()
        } catch (error: SQLiteException) {
            // Android returns the connection to its pool with the transaction
            // still open, so later writes would never be committed.
            synchronized(this) { reopenLocked(name, db) }
            throw error
        }
    }

    private fun reopenLocked(name: String, db: SQLiteDatabase) {
        val config = databaseConfigs[name]
        if (config == null || databases[name] !== db) return
        helpers.remove(name)?.close()
        try {
            val helper = DatabaseHelper(requireAppContext(), config, db.path)
            databases[name] = helper.writableDatabase
            helpers[name] = helper
        } catch (_: SQLiteException) {
            closeDatabaseLocked(name, force = true)
        }
    }

    /** Runs Flutter channel work on the database's dedicated worker thread. */
    open fun dispatch(name: String, action: () -> Unit) {
        val executor = executors.computeIfAbsent(name) { databaseName ->
            Executors.newSingleThreadExecutor { runnable ->
                Thread(runnable, "shared-sqlite-${databaseName.take(32)}")
            }
        }
        executor.execute(action)
    }

    private fun assertNotMainThread() {
        if (BuildConfig.DEBUG) {
            check(Looper.myLooper() != Looper.getMainLooper()) {
                "SharedSqliteManager performs synchronous SQLite work; call it from a background thread"
            }
        }
    }

    /**
     * Initialize the manager with application context.
     * This should be called once when the plugin is attached.
     */
    fun initialize(context: Context) {
        appContext = context.applicationContext
    }

    /** Encrypts and decrypts the values of `@Encrypted` fields. */
    val cipher: SharedSqliteCipher by lazy { SharedSqliteCipher(requireAppContext()) }

    private fun requireAppContext(): Context {
        check(::appContext.isInitialized) {
            "SharedSqliteManager is not initialized. Call initialize(applicationContext) before opening, locating, or deleting a database."
        }
        return appContext
    }

    /**
     * Opens a database with the given configuration.
     *
     * @return The absolute path to the database file
     */
    open fun openDatabase(config: DatabaseConfig): String {
        assertNotMainThread()
        synchronized(this) {
            val existing = databases[config.name]
            if (existing != null) {
                val existingConfig = databaseConfigs[config.name]
                require(existingConfig != null && configsMatch(existingConfig, config)) {
                    "Database '${config.name}' is already open with a different configuration"
                }
                referenceCounts[config.name] = referenceCounts.getValue(config.name) + 1
                return existing.path
            }

            val path = getDatabasePath(config.name, config.directory)
            File(path).parentFile?.mkdirs()
            val helper = if (config.readOnly) null else
                DatabaseHelper(requireAppContext(), config, path)
            val db = try {
                if (config.readOnly) {
                    require(File(path).isFile) {
                        "Read-only database '${config.name}' does not exist"
                    }
                    SQLiteDatabase.openDatabase(
                        path,
                        null,
                        SQLiteDatabase.OPEN_READONLY,
                    ).also {
                        require(it.version == config.version) {
                            "Read-only database is at version ${it.version}, expected ${config.version}"
                        }
                        executeConfigurationSql(
                            it,
                            "PRAGMA busy_timeout = ${config.busyTimeout}",
                        )
                        if (config.enableForeignKeys) {
                            it.setForeignKeyConstraintsEnabled(true)
                        }
                        config.onConfigure?.forEach { sql ->
                            executeConfigurationSql(it, sql)
                        }
                    }
                } else {
                    helper!!.writableDatabase
                }
            } catch (error: Throwable) {
                helper?.close()
                throw error
            }

            if (helper != null) helpers[config.name] = helper
            databases[config.name] = db
            databaseConfigs[config.name] = config
            referenceCounts[config.name] = 1
            return db.path
        }
    }

    /**
     * Gets an open database instance.
     * Throws an exception if the database is not open.
     *
     * This is useful for native code that needs direct database access.
     */
    open fun getDatabase(name: String): SQLiteDatabase {
        assertNotMainThread()
        return databases[name] ?: throw IllegalStateException("Database '$name' is not open")
    }

    /**
     * Checks if a database is currently open.
     */
    open fun isDatabaseOpen(name: String): Boolean {
        return databases.containsKey(name)
    }

    /** Returns whether a database file exists at the configured location. */
    open fun databaseExists(name: String, directory: String? = null): Boolean {
        assertNotMainThread()
        return File(getDatabasePath(name, directory)).exists()
    }

    /** Writes a complete database file while no connection is open. */
    open fun importDatabase(
        name: String,
        bytes: ByteArray,
        directory: String? = null,
        overwrite: Boolean = false,
    ) {
        assertNotMainThread()
        synchronized(this) {
            check(!databases.containsKey(name)) { "Database '$name' is open" }
            val path = getDatabasePath(name, directory)
            val file = File(path)
            if (file.exists() && !overwrite) return
            file.parentFile?.mkdirs()
            if (overwrite) {
                listOf("$path-journal", "$path-wal", "$path-shm").forEach { sidecar ->
                    File(sidecar).delete()
                }
            }
            // Renamed only when complete, so that an interrupted import can't
            // be mistaken for a database.
            val partial = File("$path-import")
            try {
                FileOutputStream(partial).use { output ->
                    output.write(bytes)
                    output.fd.sync()
                }
                if (!partial.renameTo(file)) {
                    throw java.io.IOException("Could not write database '$name'")
                }
            } finally {
                partial.delete()
            }
        }
    }

    /**
     * Returns a consistent copy of an open database as the bytes of its file.
     *
     * The write-ahead log is moved into the file first, and other writers wait
     * while the file is read.
     */
    open fun exportDatabase(name: String): ByteArray {
        requireTransactionAccess(name, null)
        val db = getDatabase(name)
        val log = File("${db.path}-wal")
        if (db.isReadOnly) {
            check(log.length() == 0L) {
                "Open database '$name' for writing to export it: its write-ahead log is in use"
            }
            return File(db.path).readBytes()
        }
        repeat(10) {
            val isBusy = db.rawQuery("PRAGMA wal_checkpoint(TRUNCATE)", null).use { cursor ->
                cursor.moveToFirst() && cursor.getInt(0) != 0
            }
            if (!isBusy) {
                db.beginTransactionNonExclusive()
                try {
                    // Another writer may have been faster than this transaction.
                    if (log.length() == 0L) return File(db.path).readBytes()
                } finally {
                    db.endTransaction()
                }
            }
        }
        throw SQLiteDatabaseLockedException(
            "Another connection is using the write-ahead log of $name (code 5 SQLITE_BUSY)"
        )
    }

    /**
     * Closes a database.
     */
    open fun closeDatabase(name: String) {
        assertNotMainThread()
        synchronized(this) {
            closeDatabaseLocked(name, force = false)
        }
    }

    private fun closeDatabaseLocked(name: String, force: Boolean) {
        val references = referenceCounts[name] ?: return
        if (!force && references > 1) {
            referenceCounts[name] = references - 1
            return
        }
        check(force || !activeTransactions.containsKey(name)) {
            "Cannot close database $name while a transaction is active"
        }

        referenceCounts.remove(name)
        databaseConfigs.remove(name)
        val database = databases.remove(name)
        val helper = helpers.remove(name)
        if (helper != null) helper.close() else database?.close()
        releaseTransaction(name)
    }

    /**
     * Closes all open databases.
     */
    open fun closeAll() {
        assertNotMainThread()
        synchronized(this) {
            databases.forEach { (name, database) ->
                val helper = helpers[name]
                if (helper != null) helper.close() else database.close()
            }
            databases.clear()
            helpers.clear()
            databaseConfigs.clear()
            referenceCounts.clear()
            activeTransactions.keys.toList().forEach(::releaseTransaction)
            executors.values.forEach { it.shutdown() }
            executors.clear()
        }
    }

    /**
     * Executes a raw SQL statement (INSERT, UPDATE, DELETE, etc.)
     *
     * @return Number of rows affected
     */
    open fun execute(
        name: String,
        sql: String,
        arguments: List<Any?>? = null,
        transactionId: String? = null,
    ): Int {
        val affectedRows = executeStatement(name, sql, arguments, transactionId)
        if (affectedRows > 0) recordChange(name, null)
        return affectedRows
    }

    private fun executeStatement(
        name: String,
        sql: String,
        arguments: List<Any?>?,
        transactionId: String?,
    ): Int {
        requireTransactionAccess(name, transactionId)
        requireSingleStatement(sql)
        val db = getDatabase(name)
        val isPragma = sql.trimStart().startsWith("PRAGMA", ignoreCase = true)

        // Android's SQLiteStatement rejects statements that return rows, but
        // only after stepping them, so an INSERT ... RETURNING has already been
        // applied by then. Detect such statements before running anything.
        openCursor(db, sql, arguments.orEmpty()).use { cursor ->
            if (cursor.columnCount > 0) {
                val isRead = isPragma || db.isReadOnly ||
                    DatabaseUtils.getSqlStatementType(sql) == DatabaseUtils.STATEMENT_SELECT
                if (isRead) {
                    runOnce(cursor)
                    return 0
                }
                // The transaction keeps total_changes() on the connection that
                // runs the statement.
                db.beginTransactionNonExclusive()
                try {
                    val changesBefore = totalChanges(db)
                    runOnce(cursor)
                    val changes = totalChanges(db) - changesBefore
                    db.setTransactionSuccessful()
                    return changes.toInt()
                } finally {
                    finishTransaction(name, db)
                }
            }
        }

        val statement = db.compileStatement(sql)
        try {
            bindArguments(statement, arguments.orEmpty())
            val affectedRows = statement.executeUpdateDelete()
            // Android reports one affected row for some PRAGMA assignments,
            // although they modify no table rows (and iOS reports zero).
            return if (isPragma) 0 else affectedRows
        } finally {
            statement.close()
        }
    }

    /**
     * Executes a raw INSERT and returns its SQLite row ID, or 0 if it inserted
     * no row, as with `INSERT OR IGNORE`.
     */
    open fun executeInsert(
        name: String,
        sql: String,
        arguments: List<Any?>? = null,
        transactionId: String? = null,
    ): Long {
        requireTransactionAccess(name, transactionId)
        requireSingleStatement(sql)
        val statement = getDatabase(name).compileStatement(sql)
        val rowId = try {
            bindArguments(statement, arguments.orEmpty())
            statement.executeInsert()
        } finally {
            statement.close()
        }
        // Android's answer if no row was changed.
        if (rowId == -1L) return 0
        recordChange(name, null)
        return rowId
    }

    /**
     * Executes a SELECT query and returns the results.
     *
     * @return A map with "columns" and "rows" keys
     */
    open fun query(
        name: String,
        sql: String,
        arguments: List<Any?>? = null,
        transactionId: String? = null,
    ): Map<String, Any> {
        requireTransactionAccess(name, transactionId)
        requireSingleStatement(sql)
        val db = getDatabase(name)
        val result = openCursor(db, sql, arguments.orEmpty()).use { c ->
            useLargeWindow(c)
            val columns = c.columnNames.toList()
            val rows = mutableListOf<List<Any?>>()

            while (c.moveToNext()) {
                requireRowInWindow(c)
                val row = mutableListOf<Any?>()
                for (i in 0 until c.columnCount) {
                    row.add(c.getValue(i))
                }
                rows.add(row)
            }

            mapOf(
                "columns" to columns,
                "rows" to rows
            )
        }
        // INSERT, UPDATE or DELETE with a RETURNING clause.
        if (DatabaseUtils.getSqlStatementType(sql) == DatabaseUtils.STATEMENT_UPDATE) {
            recordChange(name, null)
        }
        return result
    }

    /**
     * Inserts a row into a table.
     *
     * @return The row ID of the newly inserted row
     */
    open fun insert(
        name: String,
        table: String,
        values: Map<String, Any?>,
        transactionId: String? = null,
    ): Long {
        requireTransactionAccess(name, transactionId)
        val db = getDatabase(name)
        val contentValues = ContentValues().apply {
            values.forEach { (key, value) ->
                putValue(quoteIdentifier(key), value)
            }
        }
        val rowId = db.insertOrThrow(quoteIdentifier(table), null, contentValues)
        recordChange(name, table)
        return rowId
    }

    /**
     * Updates rows in a table.
     *
     * @return The number of rows affected
     */
    open fun update(
        name: String,
        table: String,
        values: Map<String, Any?>,
        where: String? = null,
        whereArgs: List<Any?>? = null,
        transactionId: String? = null,
    ): Int {
        requireTransactionAccess(name, transactionId)
        require(whereArgs.isNullOrEmpty() || !where.isNullOrBlank()) {
            "whereArgs requires a non-empty where clause"
        }
        val db = getDatabase(name)
        require(values.isNotEmpty()) { "Values cannot be empty for update" }
        val entries = values.entries.toList()
        val setClause = entries.joinToString(", ") {
            "${quoteIdentifier(it.key)} = ?"
        }
        val sql = buildString {
            append("UPDATE ${quoteIdentifier(table)} SET $setClause")
            if (!where.isNullOrBlank()) append(" WHERE $where")
        }
        val arguments = entries.map { it.value } + whereArgs.orEmpty()
        requireSingleStatement(sql)
        val statement = db.compileStatement(sql)
        return try {
            bindArguments(statement, arguments)
            statement.executeUpdateDelete()
        } finally {
            statement.close()
        }.also { if (it > 0) recordChange(name, table) }
    }

    /**
     * Deletes rows from a table.
     *
     * @return The number of rows deleted
     */
    open fun delete(
        name: String,
        table: String,
        where: String? = null,
        whereArgs: List<Any?>? = null,
        transactionId: String? = null,
    ): Int {
        requireTransactionAccess(name, transactionId)
        require(whereArgs.isNullOrEmpty() || !where.isNullOrBlank()) {
            "whereArgs requires a non-empty where clause"
        }
        val db = getDatabase(name)
        val sql = buildString {
            append("DELETE FROM ${quoteIdentifier(table)}")
            if (!where.isNullOrBlank()) append(" WHERE $where")
        }
        requireSingleStatement(sql)
        val statement = db.compileStatement(sql)
        return try {
            bindArguments(statement, whereArgs.orEmpty())
            statement.executeUpdateDelete()
        } finally {
            statement.close()
        }.also { if (it > 0) recordChange(name, table) }
    }

    /**
     * Executes multiple SQL statements in a transaction.
     *
     * Throws and rolls back if any statement fails.
     */
    open fun transaction(name: String, statements: List<String>) {
        transaction(name) {
            val db = getDatabase(name)
            statements.forEach { sql ->
                requireSingleStatement(sql)
                db.execSQL(sql)
            }
            recordChange(name, null)
        }
    }

    /**
     * Runs native database work atomically on the calling background thread.
     *
     * Waits for the active transaction of another thread or of Flutter, for up
     * to [DatabaseConfig.busyTimeout].
     */
    fun <T> transaction(name: String, block: (SharedSqliteTransaction) -> T): T {
        val transactionId = "native-${System.nanoTime()}"
        beginTransaction(name, transactionId)
        val transaction = SharedSqliteTransaction(this, name, transactionId)
        return try {
            val value = block(transaction)
            transaction.finish()
            endTransaction(name, transactionId, commit = true)
            value
        } catch (error: Throwable) {
            transaction.finish()
            if (activeTransactions[name] == transactionId) {
                try {
                    endTransaction(name, transactionId, commit = false)
                } catch (_: Exception) {
                    // Preserve the callback error.
                }
            }
            throw error
        }
    }

    open fun beginTransaction(name: String, transactionId: String) {
        check(!activeTransactions.containsKey(name) || !getDatabase(name).inTransaction()) {
            "Database $name already has an active transaction on this thread"
        }
        watchTransactionOwner(name)
        transactionLock.withLock {
            awaitTransactionEnd(name)
            activeTransactions[name] = transactionId
        }
        try {
            getDatabase(name).beginTransaction()
            pendingChanges[name] = ConcurrentHashMap.newKeySet()
        } catch (error: Exception) {
            releaseTransaction(name)
            throw error
        }
    }

    open fun endTransaction(name: String, transactionId: String, commit: Boolean) {
        requireTransactionAccess(name, transactionId)
        val db = getDatabase(name)
        var changes: Set<String>? = null
        try {
            if (commit) db.setTransactionSuccessful()
        } finally {
            try {
                finishTransaction(name, db)
            } finally {
                changes = pendingChanges.remove(name)
                releaseTransaction(name)
            }
        }
        val committed = changes.orEmpty()
        when {
            !commit || committed.isEmpty() -> Unit
            UNKNOWN_TABLE in committed -> notifyChanges(name)
            else -> notifyChanges(name, *committed.toTypedArray())
        }
    }

    /** Runs [operations] in the given transaction, or in one of their own. */
    open fun batch(
        name: String,
        operations: List<Map<String, Any?>>,
        transactionId: String? = null,
    ): List<Any?> {
        if (transactionId != null) return runBatch(name, operations, transactionId)
        val ownTransactionId = "batch-${System.nanoTime()}"
        beginTransaction(name, ownTransactionId)
        return try {
            val results = runBatch(name, operations, ownTransactionId)
            endTransaction(name, ownTransactionId, commit = true)
            results
        } catch (error: Exception) {
            if (activeTransactions[name] == ownTransactionId) {
                try {
                    endTransaction(name, ownTransactionId, commit = false)
                } catch (_: Exception) {
                    // Preserve the operation that caused the rollback.
                }
            }
            throw error
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun runBatch(
        name: String,
        operations: List<Map<String, Any?>>,
        transactionId: String,
    ): List<Any?> = operations.map { operation ->
        when (val type = operation["type"] as? String) {
            "execute" -> execute(
                name,
                operation["sql"] as String,
                operation["arguments"] as? List<Any?>,
                transactionId,
            )
            "executeInsert" -> executeInsert(
                name,
                operation["sql"] as String,
                operation["arguments"] as? List<Any?>,
                transactionId,
            )
            "query" -> query(
                name,
                operation["sql"] as String,
                operation["arguments"] as? List<Any?>,
                transactionId,
            )
            "insert" -> insert(
                name,
                operation["table"] as String,
                operation["values"] as Map<String, Any?>,
                transactionId,
            )
            "update" -> update(
                name,
                operation["table"] as String,
                operation["values"] as Map<String, Any?>,
                operation["where"] as? String,
                operation["whereArgs"] as? List<Any?>,
                transactionId,
            )
            "delete" -> delete(
                name,
                operation["table"] as String,
                operation["where"] as? String,
                operation["whereArgs"] as? List<Any?>,
                transactionId,
            )
            else -> throw IllegalArgumentException("Unknown batch operation: $type")
        }
    }

    private fun requireTransactionAccess(name: String, transactionId: String?) {
        if (activeTransactions[name] == transactionId) return
        check(transactionId == null) {
            "Transaction $transactionId is not active for database $name"
        }
        // The thread that owns the transaction takes part in it.
        if (databases[name]?.inTransaction() == true) return
        watchTransactionOwner(name)
        transactionLock.withLock { awaitTransactionEnd(name) }
    }

    /**
     * Gets the absolute path to a database file.
     */
    open fun getDatabasePath(name: String, directory: String? = null): String {
        assertNotMainThread()
        require(Regex("^[A-Za-z0-9_-]+$").matches(name)) {
            "Database name must contain only ASCII letters, digits, underscores, and hyphens"
        }
        return if (directory == null) {
            requireAppContext().getDatabasePath("$name.db").absolutePath
        } else {
            require(File(directory).isAbsolute) { "Database directory must be absolute" }
            File(directory, "$name.db").absolutePath
        }
    }

    /**
     * Deletes a database file.
     */
    open fun deleteDatabase(name: String, directory: String? = null) {
        assertNotMainThread()
        // Validates the name, which Context.deleteDatabase would otherwise
        // accept as an absolute path.
        val path = getDatabasePath(name, directory)
        synchronized(this) {
            closeDatabaseLocked(name, force = true)
            if (directory == null) {
                requireAppContext().deleteDatabase("$name.db")
            } else {
                listOf(path, "$path-journal", "$path-wal", "$path-shm").forEach { file ->
                    File(file).delete()
                }
            }
        }
    }

    /** Prepares [sql] and binds [arguments]; nothing runs until rows are read. */
    private fun openCursor(
        db: SQLiteDatabase,
        sql: String,
        arguments: List<Any?>,
    ): SQLiteCursor = db.rawQueryWithFactory(
        { database, masterQuery, editTable, query ->
            bindArguments(query, arguments)
            SQLiteCursor(database, masterQuery, editTable, query)
        },
        sql,
        emptyArray(),
        "",
    ) as SQLiteCursor

    /** Makes room for rows larger than the default window. */
    private fun useLargeWindow(cursor: SQLiteCursor) {
        cursor.window = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            CursorWindow("shared_sqlite", WINDOW_BYTES.toLong())
        } else {
            createLargeWindowBeforeApi28()
        }
    }

    /**
     * Android 8 has no public way to choose a window's size: the constructor
     * reads it from a private static field. The field is changed only while the
     * window is created. If that fails, the default size is used, and
     * [requireRowInWindow] reports rows that don't fit.
     */
    private fun createLargeWindowBeforeApi28(): CursorWindow =
        synchronized(CursorWindow::class.java) {
            val sizeField = try {
                CursorWindow::class.java.getDeclaredField("sCursorWindowSize")
                    .apply { isAccessible = true }
            } catch (_: ReflectiveOperationException) {
                null
            }
            val previousSize = sizeField?.getInt(null)
            try {
                sizeField?.setInt(null, WINDOW_BYTES)
                CursorWindow("shared_sqlite")
            } finally {
                if (previousSize != null) sizeField.setInt(null, previousSize)
            }
        }

    /**
     * Fails if the current row didn't fit. Android 8 would otherwise return
     * null for each of its columns.
     */
    private fun requireRowInWindow(cursor: SQLiteCursor) {
        val window = cursor.window
        val first = window?.startPosition ?: 0
        val count = window?.numRows ?: 0
        if (cursor.position !in first until first + count) {
            throw SQLiteException(
                "Row ${cursor.position} is too large to read (limit: $WINDOW_BYTES bytes)"
            )
        }
    }

    /**
     * Runs the cursor's statement to completion exactly once.
     *
     * Counting steps through every row in one pass. Moving the cursor instead
     * would run the statement again for each additional window of rows.
     */
    private fun runOnce(cursor: SQLiteCursor) {
        useLargeWindow(cursor)
        cursor.count
    }

    private fun totalChanges(db: SQLiteDatabase): Long =
        DatabaseUtils.longForQuery(db, "SELECT total_changes()", null)

    // Helper extensions
    private fun Cursor.getValue(index: Int): Any? {
        return when (getType(index)) {
            Cursor.FIELD_TYPE_NULL -> null
            Cursor.FIELD_TYPE_INTEGER -> getLong(index)
            Cursor.FIELD_TYPE_FLOAT -> getDouble(index)
            // CursorWindow.getString stops at an embedded NUL on Android.
            // getBlob retains the full UTF-8 text plus its C terminator.
            Cursor.FIELD_TYPE_STRING -> getBlob(index).let { bytes ->
                val length = if (bytes.isNotEmpty() && bytes.last() == 0.toByte()) {
                    bytes.size - 1
                } else {
                    bytes.size
                }
                String(bytes, 0, length, Charsets.UTF_8)
            }
            Cursor.FIELD_TYPE_BLOB -> getBlob(index)
            else -> null
        }
    }

    private fun ContentValues.putValue(key: String, value: Any?) {
        when (value) {
            null -> putNull(key)
            is String -> put(key, value)
            is Int -> put(key, value)
            is Long -> put(key, value)
            is Double -> put(key, value)
            is Float -> put(key, value)
            is Boolean -> put(key, value)
            is ByteArray -> put(key, value)
            else -> throw IllegalArgumentException(
                "Unsupported SQLite value type for '$key': ${value::class.java.name}"
            )
        }
    }

    /** Binds values without converting their SQLite storage classes to text. */
    private fun bindArguments(program: SQLiteProgram, arguments: List<Any?>) {
        arguments.forEachIndexed { index, value ->
            val bindIndex = index + 1
            when (value) {
                null -> program.bindNull(bindIndex)
                is Boolean -> program.bindLong(bindIndex, if (value) 1L else 0L)
                is Byte -> program.bindLong(bindIndex, value.toLong())
                is Short -> program.bindLong(bindIndex, value.toLong())
                is Int -> program.bindLong(bindIndex, value.toLong())
                is Long -> program.bindLong(bindIndex, value)
                is Float -> program.bindDouble(bindIndex, value.toDouble())
                is Double -> program.bindDouble(bindIndex, value)
                is String -> program.bindString(bindIndex, value)
                is ByteArray -> program.bindBlob(bindIndex, value)
                else -> throw IllegalArgumentException(
                    "Unsupported SQLite argument type at index $index: ${value::class.java.name}"
                )
            }
        }
    }

    /**
     * SQLiteOpenHelper implementation
     */
    private class DatabaseHelper(
        context: Context,
        private val config: DatabaseConfig,
        path: String,
    ) : SQLiteOpenHelper(context, path, null, config.version) {

        init {
            setWriteAheadLoggingEnabled(config.enableWAL)
        }

        // onCreate/onUpgrade run inside SQLiteOpenHelper's transaction with
        // foreign keys still disabled, so table rebuilds can't cascade.
        //
        // SQLiteOpenHelper reads the version before that transaction starts, so
        // it is read again in case another process has just migrated the file.
        override fun onCreate(db: SQLiteDatabase) {
            if (db.version != 0) return onUpgrade(db, db.version, config.version)
            config.onCreate?.forEach { sql ->
                requireSingleStatement(sql)
                db.execSQL(sql)
            }
            db.rawQuery("PRAGMA foreign_key_check", null).use { cursor ->
                check(!cursor.moveToFirst()) {
                    "Database creation left ${cursor.count} foreign key violation(s)"
                }
            }
        }

        override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
            check(db.version <= newVersion) {
                "Database is at version ${db.version}, newer than the requested version $newVersion"
            }
            config.upgradeStatements(maxOf(oldVersion, db.version)).forEach { sql ->
                requireSingleStatement(sql)
                db.execSQL(sql)
            }
            db.rawQuery("PRAGMA foreign_key_check", null).use { cursor ->
                check(!cursor.moveToFirst()) {
                    "Migration to version $newVersion left ${cursor.count} foreign key violation(s)"
                }
            }
        }

        override fun onOpen(db: SQLiteDatabase) {
            // After create/upgrade; applies to every pooled connection.
            if (config.enableForeignKeys) db.setForeignKeyConstraintsEnabled(true)
            executeConfigurationSql(db, "PRAGMA busy_timeout = ${config.busyTimeout}")
            config.onConfigure?.forEach { sql ->
                executeConfigurationSql(db, sql)
            }
        }
    }
}

/** Database operations scoped to a native interactive transaction. */
class SharedSqliteTransaction internal constructor(
    private val manager: SharedSqliteManager,
    private val databaseName: String,
    private val transactionId: String,
) {
    private var active = true

    fun execute(sql: String, arguments: List<Any?>? = null): Int {
        checkActive()
        return manager.execute(databaseName, sql, arguments, transactionId)
    }

    fun query(sql: String, arguments: List<Any?>? = null): Map<String, Any> {
        checkActive()
        return manager.query(databaseName, sql, arguments, transactionId)
    }

    fun insert(table: String, values: Map<String, Any?>): Long {
        checkActive()
        return manager.insert(databaseName, table, values, transactionId)
    }

    fun update(
        table: String,
        values: Map<String, Any?>,
        where: String? = null,
        whereArgs: List<Any?>? = null,
    ): Int {
        checkActive()
        return manager.update(
            databaseName, table, values, where, whereArgs, transactionId,
        )
    }

    fun delete(
        table: String,
        where: String? = null,
        whereArgs: List<Any?>? = null,
    ): Int {
        checkActive()
        return manager.delete(databaseName, table, where, whereArgs, transactionId)
    }

    internal fun finish() {
        active = false
    }

    private fun checkActive() {
        check(active) { "This transaction has already completed" }
    }
}
