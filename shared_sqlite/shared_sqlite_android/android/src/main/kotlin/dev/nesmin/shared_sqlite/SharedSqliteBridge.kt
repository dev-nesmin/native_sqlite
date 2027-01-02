package dev.nesmin.shared_sqlite

import android.database.sqlite.SQLiteConstraintException
import android.database.sqlite.SQLiteException
import android.os.ParcelFileDescriptor
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import androidx.annotation.Keep
import io.flutter.plugin.common.StandardMessageCodec
import java.nio.ByteBuffer

/** Reply id of change events; calls use ids from zero. */
internal const val CHANGE_EVENT = -1L

/**
 * Receives the encoded reply of one [SharedSqliteBridge] call, or with the id
 * [CHANGE_EVENT] the name and tables of a change made
 * outside that bridge.
 */
@Keep
interface SharedSqliteReplyHandler {
    fun onReply(id: Long, reply: ByteArray)
}

/**
 * The Kotlin API that Dart calls directly through JNIgen bindings.
 *
 * Every method returns immediately: the work runs on the worker thread of the
 * named database, and [handler] receives the reply with the caller's `id`.
 * SQL values and rows cross as [StandardMessageCodec] bytes, so a query costs
 * one native call regardless of its size.
 *
 * This is an implementation detail of the plugin. Native code should use
 * [SharedSqliteManager].
 */
@Keep
class SharedSqliteBridge(private val handler: SharedSqliteReplyHandler) {
    /** Replaced in tests. */
    internal var manager = SharedSqliteManager.Instance
    internal var dispatcher: (String, () -> Unit) -> Unit = manager::dispatch

    /** True while this bridge's own work runs; Dart already knows about it. */
    private val isOwnWork = ThreadLocal<Boolean>()

    // The manager holds listeners weakly, so this field keeps it alive.
    private val changeListener = SharedSqliteChangeListener { name, tables ->
        if (isOwnWork.get() != true) {
            handler.onReply(CHANGE_EVENT, encode(listOf(name, tables.toList())))
        }
    }

    init {
        manager.addChangeListener(changeListener)
    }

    // The end of a pipe whose other end closes when the isolate ends.
    @Volatile
    private var isolatePipe: ParcelFileDescriptor? = null

    /**
     * Returns a file descriptor that Dart closes when the calling isolate ends,
     * which rolls back a transaction left open.
     *
     * The life of this object can't tell: Dart releases it only when it next
     * collects garbage.
     */
    fun openIsolatePipe(): Int {
        val (reader, writer) = ParcelFileDescriptor.createPipe()
        isolatePipe = reader
        return writer.detachFd()
    }

    private fun isIsolateRunning(): Boolean {
        val pipe = StructPollfd().apply { fd = isolatePipe?.fileDescriptor ?: return true }
        Os.poll(arrayOf(pipe), 0)
        return pipe.revents.toInt() and OsConstants.POLLHUP == 0
    }

    fun openDatabase(id: Long, name: String, config: ByteArray) =
        run(id, name) { manager.openDatabase(databaseConfig(decode(config) as Map<*, *>)) }

    fun closeDatabase(id: Long, name: String) =
        run(id, name) { manager.closeDatabase(name) }

    fun execute(
        id: Long, name: String, sql: String, arguments: ByteArray?, transactionId: String?,
    ) = run(id, name, transactionId, { sql }) {
        manager.execute(name, sql, decodeList(arguments), transactionId)
    }

    fun executeInsert(
        id: Long, name: String, sql: String, arguments: ByteArray?, transactionId: String?,
    ) = run(id, name, transactionId, { sql }) {
        manager.executeInsert(name, sql, decodeList(arguments), transactionId)
    }

    fun query(
        id: Long, name: String, sql: String, arguments: ByteArray?, transactionId: String?,
    ) = run(id, name, transactionId, { sql }) {
        manager.query(name, sql, decodeList(arguments), transactionId)
    }

    fun insert(
        id: Long, name: String, table: String, values: ByteArray, transactionId: String?,
    ) {
        val row by lazy { decodeMap(values) }
        run(id, name, transactionId, { insertSql(table, row) }) {
            manager.insert(name, table, row, transactionId)
        }
    }

    fun update(
        id: Long, name: String, table: String, values: ByteArray,
        where: String?, whereArgs: ByteArray?, transactionId: String?,
    ) {
        val row by lazy { decodeMap(values) }
        run(id, name, transactionId, { updateSql(table, row, where) }) {
            manager.update(name, table, row, where, decodeList(whereArgs), transactionId)
        }
    }

    fun delete(
        id: Long, name: String, table: String,
        where: String?, whereArgs: ByteArray?, transactionId: String?,
    ) = run(id, name, transactionId, { deleteSql(table, where) }) {
        manager.delete(name, table, where, decodeList(whereArgs), transactionId)
    }

    fun beginTransaction(id: Long, name: String, transactionId: String) =
        run(id, name, waits = true) {
            manager.beginTransaction(name, transactionId)
            manager.setTransactionOwner(name, ::isIsolateRunning)
        }

    fun endTransaction(id: Long, name: String, transactionId: String, commit: Boolean) =
        run(id, name) { manager.endTransaction(name, transactionId, commit) }

    @Suppress("UNCHECKED_CAST")
    fun batch(id: Long, name: String, operations: ByteArray, transactionId: String?) =
        run(id, name, waits = transactionId == null) {
            manager.batch(name, decode(operations) as List<Map<String, Any?>>, transactionId)
        }

    fun encryptValues(id: Long, name: String, values: ByteArray) =
        run(id, name) { decodeList(values)?.map(manager.cipher::encrypt) }

    fun decryptValues(id: Long, name: String, values: ByteArray) = run(id, name) {
        mapOf(
            "columns" to emptyList<String>(),
            "rows" to listOf(decodeList(values)?.map(manager.cipher::decrypt)),
        )
    }

    fun getDatabasePath(id: Long, name: String, directory: String?) =
        run(id, name) { manager.getDatabasePath(name, directory) }

    fun databaseExists(id: Long, name: String, directory: String?) =
        run(id, name) { manager.databaseExists(name, directory) }

    fun importDatabase(
        id: Long, name: String, bytes: ByteArray, directory: String?, overwrite: Boolean,
    ) = run(id, name) { manager.importDatabase(name, bytes, directory, overwrite) }

    fun exportDatabase(id: Long, name: String) =
        run(id, name, waits = true) { manager.exportDatabase(name) }

    fun deleteDatabase(id: Long, name: String, directory: String?) =
        run(id, name) { manager.deleteDatabase(name, directory) }

    private fun run(
        id: Long,
        name: String,
        transactionId: String?,
        sql: () -> String?,
        action: () -> Any?,
    ) = run(id, name, waits = transactionId == null, sql, action)

    /**
     * Runs [action] on the database's worker; [sql] describes a failed
     * statement. If it [waits], it runs after the active transaction, which
     * belongs to another isolate or to native code.
     */
    private fun run(
        id: Long,
        name: String,
        waits: Boolean = false,
        sql: () -> String? = { null },
        action: () -> Any?,
    ) {
        dispatcher(name) work@{
            if (waits && manager.deferUntilIdle(name) { run(id, name, true, sql, action) }) {
                return@work
            }
            isOwnWork.set(true)
            val reply = try {
                val value = action()
                encode(listOf(true, if (value is Unit) null else value))
            } catch (error: SQLiteException) {
                val code = extendedCode(error)
                encode(listOf(false, error.message, code and 0xff, code, sql()))
            } catch (error: UnreadableValueException) {
                encode(listOf(false, error.message, UNREADABLE_VALUE, null, null))
            } catch (error: Exception) {
                encode(listOf(false, error.message ?: error.javaClass.simpleName, null, null, null))
            } finally {
                isOwnWork.remove()
            }
            handler.onReply(id, reply)
        }
    }

    private companion object {
        /** Dart's `UnreadableValueException.nativeCode`. */
        private const val UNREADABLE_VALUE = -2

        private val reportedCodePattern = Regex("(?:code|error code)\\s+(\\d+)")

        fun encode(value: Any?): ByteArray {
            val buffer = checkNotNull(StandardMessageCodec.INSTANCE.encodeMessage(value))
            buffer.flip()
            return ByteArray(buffer.remaining()).also(buffer::get)
        }

        fun decode(bytes: ByteArray): Any? =
            StandardMessageCodec.INSTANCE.decodeMessage(ByteBuffer.wrap(bytes))

        @Suppress("UNCHECKED_CAST")
        private fun decodeList(bytes: ByteArray?): List<Any?>? =
            bytes?.let { decode(it) as List<Any?> }

        @Suppress("UNCHECKED_CAST")
        private fun decodeMap(bytes: ByteArray): Map<String, Any?> =
            decode(bytes) as Map<String, Any?>

        private fun extendedCode(error: SQLiteException): Int {
            val message = error.message.orEmpty()
            return when {
                message.contains("UNIQUE constraint failed", ignoreCase = true) -> 2067
                message.contains("NOT NULL constraint failed", ignoreCase = true) -> 1299
                message.contains("FOREIGN KEY constraint failed", ignoreCase = true) -> 787
                else -> reportedCodePattern.find(message)?.groupValues?.get(1)?.toIntOrNull()
                    ?: if (error is SQLiteConstraintException) 19 else 1
            }
        }

        // These describe statement shapes only; values are deliberately excluded.

        private fun insertSql(table: String, values: Map<String, Any?>): String {
            val columns = values.keys.joinToString(", ", transform = ::quote)
            val placeholders = values.keys.joinToString(", ") { "?" }
            return "INSERT INTO ${quote(table)} ($columns) VALUES ($placeholders)"
        }

        private fun updateSql(table: String, values: Map<String, Any?>, where: String?): String {
            val assignments = values.keys.joinToString(", ") { "${quote(it)} = ?" }
            return "UPDATE ${quote(table)} SET $assignments${whereSuffix(where)}"
        }

        private fun deleteSql(table: String, where: String?): String =
            "DELETE FROM ${quote(table)}${whereSuffix(where)}"

        private fun whereSuffix(where: String?): String =
            if (where.isNullOrBlank()) "" else " WHERE $where"

        private fun quote(identifier: String): String =
            SharedSqliteManager.quoteIdentifier(identifier)

        private fun databaseConfig(map: Map<*, *>) = DatabaseConfig(
            name = map["name"] as String,
            version = map["version"] as Int,
            onCreate = statements(map["onCreate"]),
            onUpgrade = statements(map["onUpgrade"]),
            onConfigure = statements(map["onConfigure"]),
            enableWAL = map["enableWAL"] as Boolean,
            enableForeignKeys = map["enableForeignKeys"] as Boolean,
            busyTimeout = map["busyTimeout"] as Int,
            readOnly = map["readOnly"] as Boolean,
            migrations = (map["migrations"] as? Map<*, *>)?.entries?.associate { (version, sql) ->
                (version as Number).toInt() to statements(sql).orEmpty()
            },
            directory = map["directory"] as String?,
        )

        private fun statements(value: Any?): List<String>? =
            (value as List<*>?)?.map { it as String }
    }
}
