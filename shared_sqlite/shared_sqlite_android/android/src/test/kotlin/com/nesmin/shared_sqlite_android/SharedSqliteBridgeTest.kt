package dev.nesmin.shared_sqlite

import android.database.sqlite.SQLiteConstraintException
import io.flutter.plugin.common.StandardMessageCodec
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.mockito.Mock
import org.mockito.Mockito.`when`
import org.mockito.Mockito.verify
import org.mockito.ArgumentMatchers.any
import org.mockito.ArgumentMatchers.anyMap
import org.mockito.ArgumentMatchers.anyString
import org.mockito.Mockito.never
import org.mockito.MockitoAnnotations

class SharedSqliteBridgeTest {
    @Mock
    lateinit var manager: SharedSqliteManager

    private val replies = mutableMapOf<Long, Any?>()
    private lateinit var bridge: SharedSqliteBridge

    @Before
    fun setUp() {
        MockitoAnnotations.openMocks(this)
        bridge = createBridge()
    }

    @Test
    fun `openDatabase converts the encoded configuration`() {
        val expected = DatabaseConfig(
            name = "test_db",
            version = 2,
            onCreate = listOf("CREATE TABLE t (id)"),
            migrations = mapOf(2 to listOf("ALTER TABLE t ADD COLUMN name TEXT")),
            busyTimeout = 100,
            directory = "/data",
        )
        `when`(manager.openDatabase(expected)).thenReturn("/data/test_db.db")

        bridge.openDatabase(
            1,
            "test_db",
            encode(
                mapOf(
                    "name" to "test_db",
                    "version" to 2,
                    "onCreate" to listOf("CREATE TABLE t (id)"),
                    "onUpgrade" to null,
                    "onConfigure" to null,
                    "migrations" to mapOf(2 to listOf("ALTER TABLE t ADD COLUMN name TEXT")),
                    "enableWAL" to true,
                    "enableForeignKeys" to true,
                    "busyTimeout" to 100,
                    "readOnly" to false,
                    "directory" to "/data",
                    "iosAppGroup" to null,
                )
            ),
        )

        assertEquals(listOf(true, "/data/test_db.db"), replies[1])
    }

    @Test
    fun `replies carry the id and the result of their call`() {
        val values = mapOf("name" to "John", "age" to 30)
        `when`(manager.insert("db", "users", values, null)).thenReturn(123L)
        `when`(manager.execute("db", "DELETE FROM users", listOf(1), "tx")).thenReturn(4)

        bridge.insert(7, "db", "users", encode(values), null)
        bridge.execute(8, "db", "DELETE FROM users", encode(listOf(1)), "tx")
        bridge.closeDatabase(9, "db")

        assertEquals(listOf(true, 123L), replies[7])
        assertEquals(listOf(true, 4), replies[8])
        assertEquals(listOf(true, null), replies[9])
    }

    @Test
    fun `batch passes operations through and returns mixed results`() {
        val operations = listOf(
            mapOf("type" to "delete", "table" to "users", "where" to null, "whereArgs" to null),
            mapOf("type" to "query", "sql" to "SELECT 1", "arguments" to null),
        )
        val selected = mapOf("columns" to listOf("value"), "rows" to listOf(listOf(1L)))
        `when`(manager.batch("db", operations, null)).thenReturn(listOf(1, selected))

        bridge.batch(1, "db", encode(operations), null)

        assertEquals(listOf(true, listOf(1, selected)), replies[1])
    }

    @Test
    fun `sqlite failures carry codes and the statement shape without values`() {
        val values = mapOf("email" to "secret@example.com")
        val message = "UNIQUE constraint failed: users.email (code 2067)"
        `when`(manager.insert("db", "users", values, null)).thenThrow(
            // Android's stubbed exceptions drop the message outside Robolectric.
            object : SQLiteConstraintException() {
                override val message = message
            },
        )

        bridge.insert(1, "db", "users", encode(values), null)

        assertEquals(
            listOf(false, message, 19, 2067, "INSERT INTO \"users\" (\"email\") VALUES (?)"),
            replies[1],
        )
    }

    @Test
    fun `malformed payloads are reported instead of thrown`() {
        bridge.insert(1, "db", "users", encode(null), null)

        assertEquals(false, (replies[1] as List<*>)[0])
        verify(manager, never()).insert(anyString(), anyString(), anyMap(), any())
    }

    @Test
    fun `database work runs on the worker of its database`() {
        val tasks = mutableListOf<() -> Unit>()
        val queued = createBridge { name, action ->
            assertEquals("worker_db", name)
            tasks += action
        }

        queued.beginTransaction(1, "worker_db", "tx")
        verify(manager, never()).insert(anyString(), anyString(), anyMap(), any())
        assertTrue(replies.isEmpty())

        tasks.single().invoke()
        verify(manager).beginTransaction("worker_db", "tx")
        assertEquals(listOf(true, null), replies[1])
    }

    private fun createBridge(
        dispatcher: (String, () -> Unit) -> Unit = { _, action -> action() },
    ): SharedSqliteBridge {
        val handler = object : SharedSqliteReplyHandler {
            override fun onReply(id: Long, reply: ByteArray) {
                replies[id] = StandardMessageCodec.INSTANCE.decodeMessage(ByteBuffer.wrap(reply))
            }
        }
        return SharedSqliteBridge(handler).also {
            it.manager = manager
            it.dispatcher = dispatcher
        }
    }

    private fun encode(value: Any?): ByteArray {
        val buffer = StandardMessageCodec.INSTANCE.encodeMessage(value)
            ?: return ByteArray(1) // A lone null is encoded as one zero byte.
        buffer.flip()
        return ByteArray(buffer.remaining()).also(buffer::get)
    }
}
