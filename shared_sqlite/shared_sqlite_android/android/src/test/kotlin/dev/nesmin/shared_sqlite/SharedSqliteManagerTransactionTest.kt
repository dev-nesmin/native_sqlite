package dev.nesmin.shared_sqlite

import android.database.sqlite.SQLiteException
import java.util.concurrent.Callable
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Transactions shared by Flutter and several native threads. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class SharedSqliteManagerTransactionTest {
    private val manager = SharedSqliteManager.Instance
    private val owner = Executors.newSingleThreadExecutor()
    private val other = Executors.newSingleThreadExecutor()
    private val name = "manager_transaction_test"

    @Before
    fun setUp() {
        manager.initialize(RuntimeEnvironment.getApplication())
        on(owner) {
            manager.deleteDatabase(name)
            manager.openDatabase(config())
        }
    }

    @After
    fun tearDown() {
        on(owner) { manager.deleteDatabase(name) }
        owner.shutdownNow()
        other.shutdownNow()
    }

    private fun config(busyTimeout: Int = 5000) = DatabaseConfig(
        name = name,
        onCreate = listOf(
            "CREATE TABLE a (id INTEGER PRIMARY KEY)",
            "CREATE TABLE child (id INTEGER PRIMARY KEY, a_id INTEGER " +
                "REFERENCES a(id) DEFERRABLE INITIALLY DEFERRED)",
        ),
        busyTimeout = busyTimeout,
    )

    private fun <T> on(executor: java.util.concurrent.ExecutorService, action: () -> T): T =
        try {
            executor.submit(Callable(action)).get(20, TimeUnit.SECONDS)
        } catch (error: java.util.concurrent.ExecutionException) {
            throw error.cause!!
        }

    private fun count(table: String = "a") = on(other) {
        ((manager.query(name, "SELECT COUNT(*) FROM $table")["rows"] as List<*>)
            .single() as List<*>).single()
    }

    @Test
    fun writesWaitForAnotherThreadsTransaction() {
        on(owner) { manager.beginTransaction(name, "flutter") }
        val write = other.submit(Callable { manager.insert(name, "a", mapOf("id" to 1)) })
        Thread.sleep(200)
        on(owner) {
            manager.insert(name, "a", mapOf("id" to 2), "flutter")
            manager.endTransaction(name, "flutter", commit = true)
        }
        assertEquals(1L, write.get(5, TimeUnit.SECONDS))
        assertEquals(2L, count())
    }

    @Test
    fun transactionsOfDifferentThreadsQueueUp() {
        val inside = CountDownLatch(1)
        val first = owner.submit(Callable {
            manager.transaction(name) { transaction ->
                inside.countDown()
                Thread.sleep(200)
                transaction.insert("a", mapOf("id" to 1))
            }
        })
        inside.await()
        on(other) { manager.transaction(name) { it.insert("a", mapOf("id" to 2)) } }
        first.get(5, TimeUnit.SECONDS)
        assertEquals(2L, count())
    }

    @Test
    fun rawTransactionSurvivesAnotherThreadsBegin() {
        val database = on(owner) { manager.getDatabase(name) }
        on(owner) { database.beginTransaction() }
        val begin = other.submit(Callable {
            manager.transaction(name) { it.insert("a", mapOf("id" to 9)) }
        })
        Thread.sleep(200)
        on(owner) {
            manager.insert(name, "a", mapOf("id" to 1))
            database.setTransactionSuccessful()
            database.endTransaction()
        }
        begin.get(5, TimeUnit.SECONDS)
        assertEquals(2L, count())
    }

    @Test
    fun waitingGivesUpAfterTheBusyTimeout() {
        on(owner) {
            manager.closeDatabase(name)
            manager.openDatabase(config(busyTimeout = 100))
            manager.beginTransaction(name, "flutter")
        }
        val error = assertThrows(SQLiteException::class.java) {
            on(other) { manager.insert(name, "a", mapOf("id" to 1)) }
        }
        assertTrue(error.message!!.contains("code 5"))
        on(owner) { manager.endTransaction(name, "flutter", commit = false) }
    }

    @Test
    fun aFailedCommitLeavesAUsableDatabase() {
        assertThrows(SQLiteException::class.java) {
            on(owner) {
                manager.transaction(name) { it.insert("child", mapOf("id" to 1, "a_id" to 404)) }
            }
        }
        on(owner) { manager.insert(name, "a", mapOf("id" to 1)) }
        on(owner) { manager.transaction(name) { it.insert("a", mapOf("id" to 2)) } }
        on(owner) {
            manager.closeDatabase(name)
            manager.openDatabase(config())
        }
        assertEquals(2L, count())
        assertEquals(0L, count("child"))
    }

    @Test
    fun releasingOneReferenceIsAllowedDuringATransaction() {
        on(other) { manager.openDatabase(config()) }
        on(owner) { manager.beginTransaction(name, "flutter") }
        on(other) { manager.closeDatabase(name) }
        on(owner) { manager.endTransaction(name, "flutter", commit = true) }
        assertEquals(0L, count())
    }

    private class Isolate {
        val replies = java.util.concurrent.LinkedBlockingQueue<Long>()
        val bridge = SharedSqliteBridge(
            object : SharedSqliteReplyHandler {
                override fun onReply(id: Long, reply: ByteArray) {
                    if (id >= 0) replies.add(id)
                }
            }
        )

        fun next(seconds: Long = 5) = replies.poll(seconds * 1000, TimeUnit.MILLISECONDS)
    }

    @Test
    fun isolatesTakeTurns() {
        val first = Isolate()
        val second = Isolate()
        first.bridge.beginTransaction(1, name, "one")
        second.bridge.execute(1, name, "INSERT INTO a VALUES (2)", null, null)
        first.bridge.execute(2, name, "INSERT INTO a VALUES (1)", null, "one")
        assertEquals(1L, first.next())
        assertEquals(2L, first.next())
        assertEquals(null, second.replies.poll(200, TimeUnit.MILLISECONDS))
        first.bridge.endTransaction(3, name, "one", true)
        assertEquals(1L, second.next())
        assertEquals(2L, count())
    }

    @Test
    fun theTransactionOfAnEndedIsolateIsRolledBack() {
        val ended = Isolate()
        ended.bridge.beginTransaction(1, name, "one")
        ended.bridge.execute(2, name, "INSERT INTO a VALUES (1)", null, "one")
        assertEquals(1L, ended.next())
        assertEquals(2L, ended.next())
        manager.setTransactionOwner(name) { false }
        on(other) { manager.insert(name, "a", mapOf("id" to 2)) }
        assertEquals(1L, count())
    }
}
