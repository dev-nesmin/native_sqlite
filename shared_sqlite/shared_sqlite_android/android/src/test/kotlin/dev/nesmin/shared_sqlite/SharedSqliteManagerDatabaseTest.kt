package dev.nesmin.shared_sqlite

import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.util.concurrent.Callable
import java.util.concurrent.Executors

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class SharedSqliteManagerDatabaseTest {
    private val manager = SharedSqliteManager.Instance
    private val executor = Executors.newSingleThreadExecutor()
    private val name = "manager_robolectric_test"

    @Before
    fun setUp() {
        manager.initialize(RuntimeEnvironment.getApplication())
        background { manager.deleteDatabase(name) }
    }

    @After
    fun tearDown() {
        background { manager.deleteDatabase(name) }
        executor.shutdownNow()
    }

    @Test
    fun committedWritesAreReportedToListeners() {
        val changes = mutableListOf<Set<String>>()
        val listener = SharedSqliteChangeListener { database, tables ->
            if (database == name) changes.add(tables)
        }
        val failing = SharedSqliteChangeListener { _, _ -> error("listener failed") }
        manager.addChangeListener(failing)
        manager.addChangeListener(listener)
        fun reported() = changes.toList().also { changes.clear() }
        background {
            manager.openDatabase(
                DatabaseConfig(
                    name = name,
                    onCreate = listOf(
                        "CREATE TABLE a (id INTEGER PRIMARY KEY)",
                        "CREATE TABLE b (id INTEGER PRIMARY KEY)",
                    ),
                )
            )
            manager.insert(name, "a", mapOf("id" to 1))
            assertEquals(listOf(setOf("a")), reported())
            manager.update(name, "a", mapOf("id" to 2), "id = ?", listOf(1))
            assertEquals(listOf(setOf("a")), reported())
            manager.delete(name, "a", "id = ?", listOf(99))
            manager.query(name, "SELECT * FROM a")
            manager.execute(name, "PRAGMA cache_size = -1000")
            assertEquals(emptyList<Set<String>>(), reported())
            manager.execute(name, "INSERT INTO b VALUES (1)")
            assertEquals(listOf(emptySet<String>()), reported())

            manager.transaction(name) { transaction ->
                transaction.insert("a", mapOf("id" to 3))
                transaction.insert("b", mapOf("id" to 3))
                assertEquals(emptyList<Set<String>>(), reported())
            }
            assertEquals(listOf(setOf("a", "b")), reported())
            assertThrows(IllegalStateException::class.java) {
                manager.transaction(name) { transaction ->
                    transaction.insert("a", mapOf("id" to 4))
                    error("roll back")
                }
            }
            assertEquals(emptyList<Set<String>>(), reported())

            // A transaction on the raw database reports itself after its commit.
            val database = manager.getDatabase(name)
            database.beginTransaction()
            manager.insert(name, "a", mapOf("id" to 5))
            database.setTransactionSuccessful()
            database.endTransaction()
            assertEquals(emptyList<Set<String>>(), reported())
            manager.notifyChanges(name, "a")
            assertEquals(listOf(setOf("a")), reported())
        }
        // The manager holds listeners weakly; keep them until here.
        assertEquals(2, listOf(listener, failing).size)
    }

    @Test
    fun bridgesReportOnlyChangesMadeElsewhere() {
        val events = java.util.concurrent.LinkedBlockingQueue<Pair<String, Long>>()
        fun bridge(label: String) = SharedSqliteBridge(
            object : SharedSqliteReplyHandler {
                override fun onReply(id: Long, reply: ByteArray) {
                    events.add(label to id)
                }
            }
        )
        fun next(count: Int) = List(count) {
            events.poll(5, java.util.concurrent.TimeUnit.SECONDS)
        }.toSet()
        val first = bridge("first")
        val second = bridge("second")
        val change = CHANGE_EVENT
        background {
            manager.openDatabase(
                DatabaseConfig(name = name, onCreate = listOf("CREATE TABLE a (id INTEGER)"))
            )
            manager.insert(name, "a", mapOf("id" to 1))
        }
        assertEquals(setOf("first" to change, "second" to change), next(2))

        first.execute(7, name, "INSERT INTO a VALUES (2)", null, null)
        assertEquals(setOf("first" to 7L, "second" to change), next(2))
        second.query(8, name, "SELECT 1", null, null)
        assertEquals(setOf("second" to 8L), next(1))
        assertEquals(0, events.size)
    }

    @Test
    fun realDatabaseCoversOpenMigrateBindQueryAndErrors() {
        background {
            manager.openDatabase(
                DatabaseConfig(
                    name = name,
                    onCreate = listOf(
                        "CREATE TABLE values_test (" +
                            "id INTEGER PRIMARY KEY, text_value TEXT, payload BLOB)"
                    ),
                )
            )

            assertEquals(
                1,
                manager.execute(
                    name,
                    "INSERT INTO values_test (id, text_value, payload) VALUES (?, ?, ?)",
                    listOf(1, "before\u0000after", byteArrayOf()),
                )
            )
            val row = manager.query(
                name,
                "SELECT text_value, payload FROM values_test WHERE id = ?",
                listOf(1),
            )["rows"] as List<*>
            val values = row.single() as List<*>
            assertEquals("before\u0000after", values[0])
            assertArrayEquals(byteArrayOf(), values[1] as ByteArray)

            assertEquals(0, manager.execute(name, "SELECT 1"))
            assertEquals(0, manager.execute(name, "PRAGMA cache_size = -1000"))
            assertThrows(android.database.sqlite.SQLiteException::class.java) {
                manager.execute(name, "SELEC broken")
            }
            manager.closeDatabase(name)

            manager.openDatabase(
                DatabaseConfig(
                    name = name,
                    version = 2,
                    onCreate = listOf(
                        "CREATE TABLE values_test (" +
                            "id INTEGER PRIMARY KEY, text_value TEXT, payload BLOB)"
                    ),
                    migrations = mapOf(
                        2 to listOf("ALTER TABLE values_test ADD COLUMN added INTEGER")
                    ),
                )
            )
            assertEquals(
                2L,
                (manager.query(name, "PRAGMA user_version")["rows"] as List<*>)
                    .let { (it.single() as List<*>).single() },
            )
        }
    }

    @Test
    @Config(sdk = [26, 28])
    fun readsRowsLargerThanTheDefaultCursorWindowAndNormalizesEmptyWhere() {
        background {
            manager.openDatabase(
                DatabaseConfig(
                    name = name,
                    onCreate = listOf(
                        "CREATE TABLE values_test (id INTEGER PRIMARY KEY, payload BLOB)"
                    ),
                )
            )
            val payload = ByteArray(3 * 1024 * 1024) { index -> (index % 251).toByte() }
            manager.insert(name, "values_test", mapOf("id" to 1, "payload" to payload))
            val rows = manager.query(
                name,
                "SELECT payload FROM values_test WHERE id = 1",
            )["rows"] as List<*>
            assertArrayEquals(payload, (rows.single() as List<*>).single() as ByteArray)

            manager.insert(name, "values_test", mapOf("id" to 2))
            assertEquals(2, manager.delete(name, "values_test", where = ""))
            assertThrows(IllegalArgumentException::class.java) {
                manager.delete(name, "values_test", whereArgs = listOf(1))
            }
        }
    }

    @Test
    @Config(sdk = [26, 28])
    fun reportsRowsThatDoNotFitInsteadOfReturningNull() {
        background {
            manager.openDatabase(DatabaseConfig(name = name))
            assertThrows(android.database.sqlite.SQLiteException::class.java) {
                manager.query(name, "SELECT zeroblob(17000000)")
            }
        }
    }

    @Test
    fun rejectsNegativeDatabaseVersions() {
        background {
            manager.openDatabase(DatabaseConfig(name = name))
            manager.execute(name, "PRAGMA user_version = -2147483648")
            manager.closeDatabase(name)

            assertThrows(IllegalStateException::class.java) {
                manager.openDatabase(DatabaseConfig(name = name))
            }
        }
    }

    @Test
    fun deleteDatabaseRejectsPaths() {
        background {
            val victim = java.io.File(RuntimeEnvironment.getApplication().filesDir, "victim.db")
            victim.writeText("keep")
            assertThrows(IllegalArgumentException::class.java) {
                manager.deleteDatabase(victim.absolutePath.removeSuffix(".db"))
            }
            assertEquals("keep", victim.readText())
        }
    }

    private fun <T> background(action: () -> T): T =
        executor.submit(Callable { action() }).get()
}
