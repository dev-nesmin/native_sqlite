package dev.nesmin.shared_sqlite.http_sync

import android.database.Cursor
import android.database.CursorWindow
import android.database.sqlite.SQLiteCursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import android.database.sqlite.SQLiteProgram
import android.net.Uri
import android.os.Build
import android.util.Base64
import dev.nesmin.shared_sqlite.SharedSqliteManager
import dev.nesmin.shared_sqlite.UnreadableValueException
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import org.json.JSONTokener
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.OffsetDateTime
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/** Ends a sync that can't continue; [retry] tells whether waiting can help. */
internal class SyncStopped(
    override val message: String,
    val retry: Boolean = true,
) : Exception(message)

/** The server's answer can't be used, which only concerns one table. */
private class BadAnswer(override val message: String) : Exception(message)

private typealias Row = Map<String, Any?>

/**
 * Runs a sync plan. `engine.dart` and `HttpSyncEngine.swift` follow the same
 * steps; keep the three alike.
 *
 * It uses a connection of its own, so it neither depends on the app having
 * opened the database nor holds up the app's queries.
 */
internal class HttpSyncEngine(
    private val plan: JSONObject,
    private val saveTokens: () -> Unit,
    private val notify: (Array<String>) -> Unit,
    private val isActive: () -> Boolean,
) {
    private val tables = plan.getJSONArray("tables").objects()
    private val auth = plan.optJSONObject("auth")
    private val keepServer = plan.getBoolean("keepServer")
    private lateinit var db: SQLiteDatabase

    /** Returns the error that ended the sync early, if any. */
    fun run(pull: Boolean): SyncStopped? {
        db = open(plan) ?: return null
        try {
            if (!isInstalled(db)) return null
            setMeta("running", 1L)
            var stopped: SyncStopped? = null
            var problem: String? = null
            try {
                val pulled = mutableSetOf<String>()
                if (pull) {
                    // Learns which rows the server already has before sending the others.
                    for (table in tables) {
                        val isFirst = meta("pulled:${table.name}") == null && !table.serverIds
                        if (table.getBoolean("push") && table.getBoolean("pull") && isFirst) {
                            problem = tryPull(table) ?: problem
                            pulled += table.name
                        }
                    }
                }
                push()
                if (pull) {
                    for (table in tables) {
                        if (table.getBoolean("pull") && table.name !in pulled) {
                            problem = tryPull(table) ?: problem
                        }
                    }
                }
            } catch (error: SyncStopped) {
                stopped = error
            } catch (error: Exception) {
                stopped = SyncStopped(error.message ?: error.toString())
            }
            setMeta("error", stopped?.message ?: problem)
            if (stopped == null && problem == null) {
                setMeta("synced_at", System.currentTimeMillis())
            }
            setMeta("running", null)
            return stopped
        } catch (error: Exception) {
            return SyncStopped(error.message ?: error.toString())
        } finally {
            db.close()
        }
    }

    // Sending.

    private fun push() {
        var progress = true
        // Rows that wait for their parent get another turn after it.
        while (progress) {
            progress = false
            var last = -1L
            while (true) {
                val entry = query(
                    "SELECT * FROM $ROWS WHERE dirty > 0 AND error IS NULL " +
                        "AND seq > ? ORDER BY seq LIMIT 1",
                    last,
                ).firstOrNull() ?: break
                last = entry["seq"] as Long
                val table = tables.firstOrNull {
                    it.name == entry["tbl"] && it.getBoolean("push")
                }
                if (table != null && pushRow(table, entry)) progress = true
            }
        }
    }

    /** Returns whether anything was settled, so the caller doesn't loop forever. */
    private fun pushRow(table: JSONObject, entry: Row): Boolean {
        if (!hasUsableId(table, entry)) {
            fail(entry, "This id cannot be used in an address.")
            return true
        }
        if (entry["dirty"] == 2L) return pushDelete(table, entry)
        if (entry["known"] == 1L) return pushUpdate(table, entry)

        val batch = table.getLong("batch")
        val entries = if (batch == 1L) {
            listOf(entry)
        } else {
            query(
                "SELECT * FROM $ROWS WHERE tbl = ? AND dirty = 1 AND known = 0 " +
                    "AND error IS NULL AND seq >= ? ORDER BY seq LIMIT ?",
                table.name, entry["seq"], batch,
            )
        }
        val bodies = entries.filter { hasUsableId(table, it) }.mapNotNull { row -> body(table, row)?.let { row to it } }
        if (bodies.isEmpty()) return false
        // From here on, deleting a row is recorded. One deleted since it was read
        // must not be sent, as nothing would delete it on the server.
        val marked = mutableListOf<Pair<Row, JSONObject>>()
        transaction {
            bodies.filterTo(marked) { (row, _) ->
                execute(
                    "UPDATE $ROWS " +
                        "SET sent_rev = CASE sent_rev WHEN 0 THEN rev ELSE sent_rev END " +
                        "WHERE tbl = ? AND local_id = ? AND change_id = ? AND dirty = 1",
                    table.name, row["local_id"], row["change_id"],
                ) == 1
            }
        }
        if (marked.size > 1 && createMany(table, marked)) return true
        for ((row, body) in marked) create(table, row, body)
        return true
    }

    /** Returns false if the rows should be tried one by one. */
    private fun createMany(table: JSONObject, rows: List<Pair<Row, JSONObject>>): Boolean {
        val key = rows.first().first["change_id"] as String
        val response = send(table.getString("createMethod"), url(table), payload(table, rows.map { it.second }), key)
        if (!response.ok) return false
        val json = response.json
        val answers = json as? JSONArray ?: WRAPPERS.firstNotNullOfOrNull {
            if (table.isNull(it)) null else (json as? JSONObject)?.optJSONArray(table.getString(it))
        }
        val matches = answers?.length() == rows.size
        if (table.serverIds && !matches && !table.getBoolean("deleteAfterUpload")) {
            for ((row, _) in rows) fail(row, "The batch answer does not list the created rows.")
            return true
        }
        rows.forEachIndexed { index, (row, _) ->
            settle(table, row, if (matches) answers?.optJSONObject(index) else null)
        }
        return true
    }

    private fun create(table: JSONObject, entry: Row, body: JSONObject) {
        val method = table.getString("createMethod")
        val hasAddress = method != "POST" && !table.serverIds
        val address = if (hasAddress) url(table, remoteId(entry)) else url(table)
        val response = send(method, address, payload(table, body), entry["change_id"] as String)
        if (response.ok) {
            settle(table, entry, answer(table, response.json))
        } else if (response.isConflict && !table.serverIds) {
            // The server has this id already.
            transaction {
                execute(
                    "UPDATE $ROWS SET known = 1, remote_id = local_id " +
                        "WHERE tbl = ? AND local_id = ?",
                    table.name, entry["local_id"],
                )
            }
            if (keepServer) takeServerRow(table, entry)
        } else {
            fail(entry, response.problem)
        }
    }

    private fun pushUpdate(table: JSONObject, entry: Row): Boolean {
        val body = body(table, entry) ?: return false
        val method = table.getString("updateMethod")
        val response = send(method, url(table, remoteId(entry)), payload(table, body))
        if (response.ok) {
            settle(table, entry, answer(table, response.json))
        } else if (response.isConflict && keepServer) {
            takeServerRow(table, entry)
        } else {
            fail(entry, response.problem)
        }
        return true
    }

    private fun pushDelete(table: JSONObject, entry: Row): Boolean {
        val id = entry["remote_id"] ?: if (table.serverIds) null else entry["local_id"]
        // Without an id, the server's answer to its creation never arrived.
        if (id != null) {
            val response = send("DELETE", url(table, id))
            if (!response.ok && response.status != 404 && response.status != 410) {
                fail(entry, response.problem)
                return true
            }
        }
        transaction {
            val removed = execute(
                "DELETE FROM $ROWS WHERE tbl = ? AND local_id = ? AND rev = ?",
                entry["tbl"], entry["local_id"], entry["rev"],
            )
            if (removed == 0) {
                // Created again meanwhile, which makes it a new row for the server.
                execute(
                    "UPDATE $ROWS SET known = 0, sent_rev = 0, remote_id = NULL, " +
                        "change_id = $NEW_ID WHERE tbl = ? AND local_id = ?",
                    entry["tbl"], entry["local_id"],
                )
            }
        }
        return true
    }

    /** The request body for one row. */
    private fun payload(table: JSONObject, row: JSONObject): String =
        if (table.isNull("rootProperty")) {
            withParams(row).toString()
        } else {
            withParams(JSONObject().put(table.getString("rootProperty"), row)).toString()
        }

    /** The request body for several rows. */
    private fun payload(table: JSONObject, rows: List<JSONObject>): String =
        if (table.isNull("rootProperty")) {
            JSONArray(rows.map(::withParams)).toString()
        } else {
            withParams(JSONObject().put(table.getString("rootProperty"), JSONArray(rows))).toString()
        }

    private fun withParams(body: JSONObject): JSONObject {
        val params = plan.getJSONObject("params")
        for (key in params.keys()) if (!body.has(key)) body.put(key, params.get(key))
        return body
    }

    /** The row in an answer, which may be inside `rootProperty` or `itemsField`. */
    private fun answer(table: JSONObject, json: Any?): JSONObject? {
        if (json !is JSONObject || json.has(table.getString("idField"))) return json as? JSONObject
        return WRAPPERS.firstNotNullOfOrNull {
            if (table.isNull(it)) null else json.optJSONObject(table.getString(it))
        } ?: json
    }

    /** Records that the server has the revision in [entry]. */
    private fun settle(table: JSONObject, entry: Row, answer: JSONObject?) {
        val idField = table.getString("idField")
        val answerId = answer?.let { value(it.opt(idField)) }
        val id = entry["remote_id"] ?: if (table.serverIds) answerId else entry["local_id"]
        if (table.getBoolean("deleteAfterUpload")) {
            applying(table) {
                val removed = execute(
                    "DELETE FROM $ROWS WHERE tbl = ? AND local_id = ? AND rev = ?",
                    entry["tbl"], entry["local_id"], entry["rev"],
                )
                if (removed == 1) deleteRow(table, entry["local_id"])
            }
            return
        }
        if (!isUsableId(id)) {
            fail(entry, "The answer has no usable '$idField'.")
            return
        }
        applying(table) {
            execute(
                "UPDATE $ROWS SET known = 1, remote_id = ? WHERE tbl = ? AND local_id = ?",
                id, entry["tbl"], entry["local_id"],
            )
            // An earlier attempt may have created the row with older values, and the
            // server then ignores this one, so changed rows are sent once more.
            val cleared = execute(
                "UPDATE $ROWS SET dirty = 0, seq = NULL WHERE tbl = ? AND local_id = ? " +
                    "AND rev = ? AND (? = 1 OR sent_rev IN (0, rev))",
                entry["tbl"], entry["local_id"], entry["rev"], entry["known"],
            )
            if (cleared == 1 && answer != null && answerId == id) {
                writeRow(table, answer, entry["local_id"], exists = true)
            }
        }
    }

    /** Replaces a rejected local change by the server's version. */
    private fun takeServerRow(table: JSONObject, entry: Row) {
        val id = remoteId(entry)
        val response = send("GET", url(table, id))
        val json = answer(table, response.json)
        if (!response.ok || json == null) {
            fail(entry, if (response.ok) "Not a JSON object." else response.problem)
            return
        }
        json.put(table.getString("idField"), id)
        applying(table) { applyItem(table, json) }
    }

    /** The row as JSON, or null if it can't be sent now. */
    private fun body(table: JSONObject, entry: Row): JSONObject? {
        val row = query(
            "SELECT * FROM ${quote(table.name)} WHERE ${table.key} = ?", entry["local_id"],
        ).firstOrNull()
        if (row == null) {
            transaction {
                execute(
                    "DELETE FROM $ROWS WHERE tbl = ? AND local_id = ? AND rev = ?",
                    entry["tbl"], entry["local_id"], entry["rev"],
                )
            }
            return null
        }
        val body = JSONObject()
        if (!table.serverIds) body.put(table.getString("idField"), entry["local_id"])
        for (column in table.columns) {
            var value = row[column.name]
            if (column.encryptedType != null) {
                try {
                    value = SharedSqliteManager.Instance.cipher.decrypt(value)
                } catch (error: UnreadableValueException) {
                    fail(entry, error.message.orEmpty())
                    return null
                }
            }
            if (value != null && !column.isNull("parent")) {
                value = query(
                    "SELECT remote_id FROM $ROWS WHERE tbl = ? AND local_id = ?",
                    column.getString("parent"), value,
                ).firstOrNull()?.get("remote_id") ?: return null
            }
            val field = column.getString("field")
            val json = try {
                toJson(value, column.getString("type"))
            } catch (error: Exception) {
                // Errors are stored unencrypted and can contain the value.
                if (column.encryptedType == null) throw error
                fail(entry, "'$field' cannot be converted to JSON.")
                return null
            }
            body.put(field, json)
        }
        return body
    }

    private fun fail(entry: Row, problem: String) = transaction {
        execute(
            "UPDATE $ROWS SET error = ? WHERE tbl = ? AND local_id = ? AND rev = ?",
            problem, entry["tbl"], entry["local_id"], entry["rev"],
        )
    }

    // Fetching.

    /** Fetches [table] and returns the problem if its answer can't be used. */
    private fun tryPull(table: JSONObject): String? = try {
        pull(table)
        null
    } catch (error: SyncStopped) {
        throw error
    } catch (error: Exception) {
        "${table.name}: ${error.message ?: error}"
    }

    private fun pull(table: JSONObject) {
        val paging = table.optJSONObject("paging")
        val kind = paging?.getString("kind")
        val since = table.optJSONObject("since")
        val start = if (since == null) null else meta("since:${table.name}")
        var newest = start
        val seen = mutableSetOf<String>()
        var position = paging?.getInt("first") ?: 0
        var cursor: String? = null
        var next: String? = null
        while (true) {
            val address = next ?: Uri.parse(url(table)).buildUpon().apply {
                val query = table.getJSONObject("query")
                for (key in query.keys()) appendQueryParameter(key, query.getString(key))
                if (start != null) appendQueryParameter(since!!.getString("param"), "$start")
                if (paging != null) {
                    appendQueryParameter(paging.getString("sizeParam"), paging.getString("size"))
                    val value = if (kind == "cursor") cursor else "$position"
                    if (value != null) appendQueryParameter(paging.getString("param"), value)
                }
            }.build().toString()
            val response = send("GET", address)
            if (!response.ok) throw BadAnswer(response.problem)
            val json = response.json
            val items = if (table.isNull("itemsField")) {
                json as? JSONArray ?: throw BadAnswer(
                    "The answer is not a list. Set itemsField if it is inside one.",
                )
            } else {
                val field = table.getString("itemsField")
                (json as? JSONObject)?.optJSONArray(field)
                    ?: throw BadAnswer("The answer has no list '$field'.")
            }
            applying(table) {
                for (index in 0 until items.length()) {
                    val item = items.optJSONObject(index) ?: throw BadAnswer("Not a JSON object.")
                    seen += applyItem(table, item).toString()
                    if (since != null) {
                        newest = later(newest, value(item.opt(since.getString("field"))))
                    }
                }
            }

            if (paging == null) break
            if (kind == "cursor") {
                val value = (json as? JSONObject)?.opt(paging.getString("nextField"))
                if (value == null || value == JSONObject.NULL || value == "" || value == false) break
                if (value.toString() == cursor) throw BadAnswer("The next page is the same page.")
                cursor = value.toString()
                next = if (cursor.startsWith("http")) sameServer(cursor) else null
            } else {
                if (items.length() < paging.getInt("size")) break
                position += if (kind == "page") 1 else items.length()
            }
        }
        if (table.getBoolean("deleteMissing")) deleteUnseen(table, seen)
        if (newest != null) setMeta("since:${table.name}", newest)
        setMeta("pulled:${table.name}", 1L)
    }

    private fun sameServer(address: String): String {
        val url = URL(address)
        val base = URL(plan.getString("baseUrl"))
        fun port(url: URL) = if (url.port == -1) url.defaultPort else url.port
        // The next request carries the access token.
        if (url.protocol != base.protocol || !url.host.equals(base.host, ignoreCase = true) ||
            port(url) != port(base)
        ) {
            throw BadAnswer("The next page is on another server.")
        }
        return address
    }

    private fun later(a: Any?, b: Any?): Any? = when {
        !isId(b) -> a
        a == null -> b
        a is Number && b is Number -> if (b.toDouble() > a.toDouble()) b else a
        else -> if (b.toString() > a.toString()) b else a
    }

    /** Merges one server row and returns its id. */
    private fun applyItem(table: JSONObject, item: JSONObject): Any {
        val id = value(item.opt(table.getString("idField")))
        if (id == null || !isUsableId(id)) {
            throw BadAnswer("A row has no usable '${table.getString("idField")}'.")
        }
        val entry = query(
            "SELECT * FROM $ROWS WHERE tbl = ? AND " +
                "${if (table.serverIds) "remote_id" else "local_id"} = ?",
            table.name, id,
        ).firstOrNull()
        if (entry != null && entry["dirty"] != 0L && !keepServer) {
            execute(
                "UPDATE $ROWS SET known = 1, remote_id = ? WHERE tbl = ? AND local_id = ?",
                id, table.name, entry["local_id"],
            )
            return id
        }

        var localId = entry?.get("local_id") ?: if (table.serverIds) null else id
        val deleted = if (table.isNull("deletedField")) {
            null
        } else {
            value(item.opt(table.getString("deletedField")))
        }
        if (deleted != null && deleted != 0L) {
            if (localId != null) {
                deleteRow(table, localId)
                forget(table, localId)
            }
            return id
        }

        val exists = localId != null && query(
            "SELECT 1 FROM ${quote(table.name)} WHERE ${table.key} = ?", localId,
        ).isNotEmpty()
        localId = writeRow(table, item, localId, exists)
        val known = execute(
            "UPDATE $ROWS SET known = 1, remote_id = ?, dirty = 0, seq = NULL, error = NULL " +
                "WHERE tbl = ? AND local_id = ?",
            id, table.name, localId,
        )
        if (known == 0) {
            execute(
                "INSERT INTO $ROWS (tbl, local_id, remote_id, known, change_id) " +
                    "VALUES (?, ?, ?, 1, $NEW_ID)",
                table.name, localId, id,
            )
        }
        return id
    }

    /** Writes the fields present in [item] and returns the local id. */
    private fun writeRow(table: JSONObject, item: JSONObject, localId: Any?, exists: Boolean): Any {
        val values = LinkedHashMap<String, Any?>()
        for (column in table.columns) {
            val field = column.getString("field")
            if (!item.has(field)) continue
            var value = try {
                fromJson(item.get(field), column.getString("type"))
            } catch (error: Exception) {
                // Errors are stored unencrypted and can contain the value.
                if (column.encryptedType == null) throw error
                throw BadAnswer("'$field' has a value that cannot be used.")
            }
            if (value != null && !column.isNull("parent")) {
                value = query(
                    "SELECT local_id FROM $ROWS WHERE tbl = ? AND remote_id = ?",
                    column.getString("parent"), value,
                ).firstOrNull()?.get("local_id")
                    ?: throw BadAnswer("'$field' refers to an unknown row: $value.")
            }
            column.encryptedType?.let {
                value = SharedSqliteManager.Instance.cipher.encrypt(asType(value, it))
            }
            values[column.name] = value
        }
        if (exists) {
            if (values.isNotEmpty()) {
                execute(
                    "UPDATE ${quote(table.name)} SET " +
                        values.keys.joinToString { "${quote(it)} = ?" } +
                        " WHERE ${table.key} = ?",
                    *values.values.toTypedArray(), localId,
                )
            }
            return localId!!
        }
        // With server ids, a null INTEGER PRIMARY KEY gets the next free id.
        values[table.getString("key")] = localId
        val sql = "INSERT INTO ${quote(table.name)} (${values.keys.joinToString { quote(it) }}) " +
            "VALUES (${values.keys.joinToString { "?" }})"
        val rowId = db.compileStatement(sql).use { statement ->
            bind(statement, values.values.toTypedArray())
            statement.executeInsert()
        }
        return localId ?: rowId
    }

    /** Deletes unchanged rows the server didn't list. */
    private fun deleteUnseen(table: JSONObject, seen: Set<String>) = applying(table) {
        val rows = query(
            "SELECT local_id, remote_id FROM $ROWS WHERE tbl = ? AND known = 1 AND dirty = 0",
            table.name,
        )
        for (row in rows) {
            if ((row["remote_id"] ?: row["local_id"]).toString() in seen) continue
            deleteRow(table, row["local_id"])
            forget(table, row["local_id"])
        }
    }

    private fun deleteRow(table: JSONObject, localId: Any?) =
        execute("DELETE FROM ${quote(table.name)} WHERE ${table.key} = ?", localId)

    private fun forget(table: JSONObject, localId: Any?) =
        execute("DELETE FROM $ROWS WHERE tbl = ? AND local_id = ?", table.name, localId)

    /** Runs [action] in one transaction whose changes are not sent back. */
    private fun applying(table: JSONObject, action: () -> Unit) {
        transaction(table.name) {
            // Lets a page contain a child before its parent.
            execute("PRAGMA defer_foreign_keys = ON")
            execute("INSERT INTO $META (key, value) VALUES ('applying', 1)")
            action()
            execute("DELETE FROM $META WHERE key = 'applying'")
        }
    }

    // Values.

    private fun toJson(value: Any?, type: String): Any = when {
        value == null -> JSONObject.NULL
        type == "bool" && value is Number -> value.toDouble() != 0.0
        type == "date" && value is Number ->
            DATE_FORMAT.format(Instant.ofEpochMilli(value.toLong()).atOffset(ZoneOffset.UTC))
        type == "json" && value is String -> JSONTokener(value).nextValue()
        value is ByteArray -> Base64.encodeToString(value, Base64.NO_WRAP)
        else -> value
    }

    private fun fromJson(json: Any?, type: String): Any? = when {
        json == null || json == JSONObject.NULL -> null
        type == "json" -> if (json is String) JSONObject.quote(json) else json.toString()
        type == "blob" && json is String -> Base64.decode(json, Base64.DEFAULT)
        type == "date" && json is String -> parseDate(json)
        else -> value(json)
    }

    /**
     * Converts a value for an encrypted column of [type], as SQLite would for
     * a normal one.
     */
    private fun asType(value: Any?, type: String): Any? = when {
        type == "REAL" && value is Number -> value.toDouble()
        type == "INTEGER" && value is Double && value == value.toLong().toDouble() ->
            value.toLong()
        type == "TEXT" && value is Number -> value.toString()
        else -> value
    }

    private fun parseDate(text: String): Long = when {
        text.length == 10 -> LocalDate.parse(text).atStartOfDay(ZoneOffset.UTC).toInstant()
        // A time without a zone is UTC, not the time of this device.
        ZONE.containsMatchIn(text) -> OffsetDateTime.parse(
            // java.time needs the colon in +00:00.
            text.replace(' ', 'T').replace(Regex("([+-]\\d\\d)(\\d\\d)$"), "$1:$2"),
        ).toInstant()
        else -> LocalDateTime.parse(text.replace(' ', 'T')).toInstant(ZoneOffset.UTC)
    }.toEpochMilli()

    /** A JSON value as SQLite stores it. */
    private fun value(json: Any?): Any? = when (json) {
        null, JSONObject.NULL -> null
        is Boolean -> if (json) 1L else 0L
        is Int -> json.toLong()
        is Long, is Double, is String -> json
        is Number -> json.toDouble()
        else -> json.toString()
    }

    private fun isId(value: Any?) = value is String || value is Number

    /**
     * Addresses with an empty, `.` or `..` part lead to another resource, and
     * encoding does not prevent that.
     */
    private fun isUsableId(id: Any?) = isId(id) && id != "" && id != "." && id != ".."

    private fun hasUsableId(table: JSONObject, entry: Row) =
        entry["remote_id"] == null && table.serverIds || isUsableId(remoteId(entry))

    private fun remoteId(entry: Row): Any = entry["remote_id"] ?: entry["local_id"]!!

    // Database.

    private fun query(sql: String, vararg arguments: Any?): List<Row> = rows(db, sql, arguments)

    private fun execute(sql: String, vararg arguments: Any?): Int =
        db.compileStatement(sql).use { statement ->
            bind(statement, arguments)
            statement.executeUpdateDelete()
        }

    /** Waits for the app's own transactions, then runs [action] in one. */
    private fun transaction(vararg changed: String, action: () -> Unit) {
        val deadline = System.currentTimeMillis() + 30_000
        while (true) {
            try {
                db.beginTransactionNonExclusive()
                break
            } catch (error: SQLiteDatabaseLockedException) {
                if (System.currentTimeMillis() > deadline) throw error
                Thread.sleep(100)
            }
        }
        try {
            action()
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        notify(arrayOf(*changed, ROWS, META))
    }

    private fun meta(key: String): Any? =
        query("SELECT value FROM $META WHERE key = ?", key).firstOrNull()?.get("value")

    private fun setMeta(key: String, value: Any?) = transaction {
        execute("DELETE FROM $META WHERE key = ?", key)
        if (value != null) execute("INSERT INTO $META (key, value) VALUES (?, ?)", key, value)
    }

    // HTTP.

    private fun url(table: JSONObject, id: Any? = null): String {
        val address = "${plan.getString("baseUrl")}/${table.getString("path")}"
        return if (id == null) address else "$address/${Uri.encode(id.toString())}"
    }

    private fun send(
        method: String,
        url: String,
        body: String? = null,
        key: String? = null,
    ): Response {
        var response = request(method, url, body, key)
        if (response.status == 401 && refresh()) response = request(method, url, body, key)
        when (response.status) {
            401 -> throw SyncStopped("The server rejected the login.", retry = false)
            408, 425, 429, in 500..599 -> throw SyncStopped(response.problem)
            // A redirect could send the access token to another server.
            in 300..399 -> throw SyncStopped(response.problem, retry = false)
        }
        return response
    }

    private fun request(method: String, url: String, body: String?, key: String?): Response {
        val headers = LinkedHashMap<String, String>()
        headers["accept"] = "application/json"
        val custom = plan.getJSONObject("headers")
        for (name in custom.keys()) headers[name.lowercase()] = custom.getString(name)
        auth?.let { headers["authorization"] = "Bearer ${it.getString("access")}" }
        key?.let { headers["idempotency-key"] = it }
        return perform(method, url, headers, body)
    }

    private fun perform(
        method: String,
        url: String,
        headers: Map<String, String>,
        body: String?,
    ): Response {
        if (!isActive()) throw SyncStopped("Stopped.", retry = false)
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.connectTimeout = plan.getInt("timeoutMs")
            connection.readTimeout = plan.getInt("timeoutMs")
            headers.forEach(connection::setRequestProperty)
            if (body != null) {
                val bytes = body.toByteArray()
                connection.setRequestProperty("content-type", "application/json")
                connection.doOutput = true
                connection.setFixedLengthStreamingMode(bytes.size)
                connection.outputStream.use { it.write(bytes) }
            }
            val status = connection.responseCode
            val stream = if (status >= 400) connection.errorStream else connection.inputStream
            return Response(status, stream?.use { it.readBytes() }?.toString(Charsets.UTF_8) ?: "")
        } catch (_: SocketTimeoutException) {
            throw SyncStopped("The server took too long to answer.")
        } catch (error: IOException) {
            throw SyncStopped("No connection: ${error.message}")
        } finally {
            connection.disconnect()
        }
    }

    /** Gets a new access token and returns whether that worked. */
    private fun refresh(): Boolean {
        if (auth == null || auth.isNull("refresh") || auth.isNull("url")) return false
        val body = JSONObject(auth.getJSONObject("body").toString())
            .put(auth.getString("refreshField"), auth.getString("refresh"))
        val headers = mapOf("accept" to "application/json")
        val response = perform("POST", auth.getString("url"), headers, body.toString())
        if (response.status == 429 || response.status >= 500) throw SyncStopped(response.problem)
        val json = (if (response.ok) response.json else null) as? JSONObject ?: return false
        val access = json.opt(auth.getString("accessField")) as? String ?: return false
        auth.put("access", access)
        (json.opt(auth.getString("newRefreshField")) as? String)?.let { auth.put("refresh", it) }
        saveTokens()
        return true
    }

    private class Response(val status: Int, private val body: String) {
        val ok get() = status in 200..299
        val isConflict get() = status == 409 || status == 412

        /** The decoded body, or null if it isn't JSON. */
        val json: Any? by lazy {
            try {
                if (body.isBlank()) null else JSONTokener(body).nextValue()
            } catch (_: JSONException) {
                null
            }
        }
        val problem
            get() = body.trim().take(200).let {
                if (it.isEmpty()) "HTTP $status" else "HTTP $status: $it"
            }
    }

    companion object {
        private const val ROWS = "_http_sync_rows"
        private const val META = "_http_sync_meta"
        private val WRAPPERS = listOf("rootProperty", "itemsField")
        private const val NEW_ID = "lower(hex(randomblob(16)))"
        private val ZONE = Regex("(Z|[+-]\\d\\d:?\\d\\d)$", RegexOption.IGNORE_CASE)
        private val DATE_FORMAT = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'")

        /** Whether enough changes wait for an automatic upload. */
        fun hasPending(plan: JSONObject): Boolean = try {
            open(plan)?.use { db ->
                isInstalled(db) && rows(
                    db,
                    "SELECT COUNT(*) AS n FROM $ROWS WHERE dirty > 0 AND error IS NULL",
                    emptyArray(),
                ).single()["n"] as Long >= plan.getLong("minPending")
            } ?: false
        } catch (_: SQLiteDatabaseLockedException) {
            true
        }

        private fun open(plan: JSONObject): SQLiteDatabase? {
            val directory = if (plan.isNull("directory")) null else plan.getString("directory")
            val path = SharedSqliteManager.Instance.getDatabasePath(plan.getString("name"), directory)
            if (!File(path).exists()) return null
            var flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.NO_LOCALIZED_COLLATORS
            if (plan.getBoolean("wal")) flags = flags or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
            // Without this handler, Android deletes a database it finds damaged.
            return SQLiteDatabase.openDatabase(path, null, flags) { }.apply {
                setForeignKeyConstraintsEnabled(plan.getBoolean("foreignKeys"))
            }
        }

        private fun isInstalled(db: SQLiteDatabase) =
            rows(db, "SELECT 1 FROM sqlite_master WHERE name = ?", arrayOf(ROWS)).isNotEmpty()

        /** Unlike `rawQuery`, binds each argument with its own type. */
        private fun rows(db: SQLiteDatabase, sql: String, arguments: Array<out Any?>): List<Row> =
            db.rawQueryWithFactory({ _, driver, table, query ->
                bind(query, arguments)
                SQLiteCursor(driver, table, query).apply {
                    if (Build.VERSION.SDK_INT >= 28) window = CursorWindow("http_sync", WINDOW)
                }
            }, sql, null, "").use { cursor ->
                buildList {
                    while (cursor.moveToNext()) {
                        add(
                            cursor.columnNames.withIndex().associate { (index, name) ->
                                name to when (cursor.getType(index)) {
                                    Cursor.FIELD_TYPE_NULL -> null
                                    Cursor.FIELD_TYPE_INTEGER -> cursor.getLong(index)
                                    Cursor.FIELD_TYPE_FLOAT -> cursor.getDouble(index)
                                    Cursor.FIELD_TYPE_BLOB -> cursor.getBlob(index)
                                    else -> cursor.getString(index)
                                }
                            },
                        )
                    }
                }
            }

        private fun bind(program: SQLiteProgram, arguments: Array<out Any?>) =
            arguments.forEachIndexed { index, value ->
                when (value) {
                    null -> program.bindNull(index + 1)
                    is Double -> program.bindDouble(index + 1, value)
                    is Number -> program.bindLong(index + 1, value.toLong())
                    is ByteArray -> program.bindBlob(index + 1, value)
                    else -> program.bindString(index + 1, value.toString())
                }
            }

        private const val WINDOW = 16L * 1024 * 1024
    }
}

private fun quote(identifier: String) = SharedSqliteManager.quoteIdentifier(identifier)
private val JSONObject.name: String get() = getString("name")
private val JSONObject.key: String get() = quote(getString("key"))
private val JSONObject.serverIds: Boolean get() = getBoolean("serverIds")
private val JSONObject.encryptedType: String?
    get() = if (isNull("encrypted")) null else getString("encrypted")
private val JSONObject.columns: List<JSONObject> get() = getJSONArray("columns").objects()

internal fun JSONArray.objects(): List<JSONObject> = List(length()) { getJSONObject(it) }
