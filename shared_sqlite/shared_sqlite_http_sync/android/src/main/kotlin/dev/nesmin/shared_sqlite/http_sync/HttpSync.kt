package dev.nesmin.shared_sqlite.http_sync

import android.annotation.SuppressLint
import android.content.Context
import android.net.ConnectivityManager
import androidx.annotation.Keep
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import dev.nesmin.shared_sqlite.SharedSqliteChangeListener
import dev.nesmin.shared_sqlite.SharedSqliteManager
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Runs the syncs that Dart's `HttpSync.start` set up, with or without Flutter.
 *
 * Changes made through the generated helpers or [SharedSqliteManager] are sent
 * automatically. After raw writes, call [SharedSqliteManager.notifyChanges].
 */
@SuppressLint("StaticFieldLeak") // Only ever the application context.
object HttpSync {
    private lateinit var context: Context
    private lateinit var store: HttpSyncStore
    private val plans = ConcurrentHashMap<String, JSONObject>()
    private val locks = ConcurrentHashMap<String, Any>()
    private val scheduled: MutableSet<String> = ConcurrentHashMap.newKeySet()

    /** Guards [plans] and [store], so a stopped sync can't store tokens again. */
    private val planLock = Any()

    /** True while a sync reports the changes it made itself. */
    private val isOwnChange = ThreadLocal<Boolean>()

    private val background = Executors.newSingleThreadScheduledExecutor { runnable ->
        Thread(runnable, "shared-sqlite-http-sync").apply { isDaemon = true }
    }

    // The manager holds listeners weakly, so this field keeps it alive.
    private val listener = SharedSqliteChangeListener { name, tables ->
        if (isOwnChange.get() != true) background.execute { onChange(name, tables) }
    }

    @Synchronized
    internal fun initialize(context: Context) {
        if (this::context.isInitialized) return
        this.context = context.applicationContext
        store = HttpSyncStore(this.context)
        background.execute {
            store.names().forEach(::plan)
        }
        SharedSqliteManager.Instance.addChangeListener(listener)
    }

    /**
     * Sends the waiting changes of the database [name] and, if [pull], fetches
     * the server's. Blocks until done, so call it from a background thread.
     *
     * Returns the problem that ended it early, or null. Does nothing if
     * `HttpSync.start` never ran for this database.
     */
    @JvmStatic
    @JvmOverloads
    fun sync(context: Context, name: String, pull: Boolean = true): String? {
        initialize(context)
        return run(name, pull)?.message
    }

    internal fun run(name: String, pull: Boolean): SyncStopped? =
        synchronized(locks.getOrPut(name) { Any() }) {
            val plan = plan(name) ?: return null
            HttpSyncEngine(
                plan,
                saveTokens = { saveTokens(name, plan) },
                notify = { tables ->
                    isOwnChange.set(true)
                    try {
                        SharedSqliteManager.Instance.notifyChanges(name, *tables)
                    } finally {
                        isOwnChange.set(false)
                    }
                },
                isActive = { plans[name] === plan },
            ).run(pull)
        }

    internal fun start(name: String, plan: JSONObject) {
        val configured = plan.optJSONObject("auth")?.toString()
        plan.put("configuredAuth", configured)
        synchronized(planLock) {
            // Keeps renewed tokens if the app starts again with the same old ones.
            plan(name)?.let { previous ->
                if (configured != null && previous.optString("configuredAuth") == configured) {
                    plan.put("auth", JSONObject(previous.getJSONObject("auth").toString()))
                }
            }
            store.write(name, plan)
            plans[name] = plan
        }

        val periodic = "$WORK$name:interval"
        if (plan.isNull("intervalSeconds")) {
            WorkManager.getInstance(context).cancelUniqueWork(periodic)
        } else {
            val request = PeriodicWorkRequestBuilder<HttpSyncWorker>(
                maxOf(plan.getLong("intervalSeconds"), 15 * 60L), TimeUnit.SECONDS,
            )
                .setConstraints(constraints(plan))
                .setInputData(workDataOf("name" to name, "pull" to true))
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                periodic, ExistingPeriodicWorkPolicy.UPDATE, request,
            )
        }
    }

    internal fun stop(name: String) {
        synchronized(planLock) {
            plans.remove(name)
            store.remove(name)
        }
        WorkManager.getInstance(context).run {
            cancelUniqueWork("$WORK$name")
            cancelUniqueWork("$WORK$name:interval")
        }
        // A running sync notices that its plan is gone before its next request.
        synchronized(locks.getOrPut(name) { Any() }) { }
    }

    internal fun plan(name: String): JSONObject? = plans[name] ?: synchronized(planLock) {
        plans[name] ?: store.read(name)?.also { plans[name] = it }
    }

    /** Stores the tokens that [plan] renewed, unless its sync was stopped. */
    private fun saveTokens(name: String, plan: JSONObject) = synchronized(planLock) {
        val current = plans[name] ?: return@synchronized
        if (current !== plan) {
            // Started again meanwhile; other configured tokens win.
            val configured = plan.optString("configuredAuth")
            if (current.optString("configuredAuth") != configured) return@synchronized
            current.put("auth", JSONObject(plan.getJSONObject("auth").toString()))
        }
        store.write(name, current)
    }

    internal fun workStarted(name: String) = scheduled.remove(name)

    private fun onChange(name: String, tables: Set<String>) {
        val plan = plans[name] ?: return
        if (!plan.getBoolean("autoSync")) return
        val synced = plan.getJSONArray("tables").objects().filter { it.getBoolean("push") }
        if (tables.isNotEmpty() && synced.none { it.getString("name") in tables }) return
        schedule(name, plan)
    }

    /**
     * Sends changes once there is a connection, even if the app is closed
     * before. The short delay lets a burst of writes share one run.
     */
    internal fun schedule(name: String, plan: JSONObject) {
        if (!scheduled.add(name)) return
        background.schedule({
            val request = OneTimeWorkRequestBuilder<HttpSyncWorker>()
                .setConstraints(constraints(plan))
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 10, TimeUnit.SECONDS)
                .setInputData(workDataOf("name" to name, "pull" to false))
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(
                "$WORK$name", ExistingWorkPolicy.APPEND_OR_REPLACE, request,
            )
        }, 300, TimeUnit.MILLISECONDS)
    }

    internal fun mustWaitForWifi(plan: JSONObject) = plan.getBoolean("wifiOnly") &&
        context.getSystemService(ConnectivityManager::class.java).isActiveNetworkMetered

    private fun constraints(plan: JSONObject) = Constraints.Builder()
        .setRequiredNetworkType(
            if (plan.getBoolean("wifiOnly")) NetworkType.UNMETERED else NetworkType.CONNECTED,
        )
        .build()

    private const val WORK = "dev.nesmin.shared_sqlite.http_sync:"
}

/** Syncs in the background; Android starts the app's process if needed. */
@Keep
internal class HttpSyncWorker(context: Context, parameters: WorkerParameters) :
    Worker(context, parameters) {
    override fun doWork(): Result {
        val name = inputData.getString("name") ?: return Result.success()
        HttpSync.initialize(applicationContext)
        HttpSync.workStarted(name)
        val pull = inputData.getBoolean("pull", false)
        val plan = HttpSync.plan(name) ?: return Result.success()
        if (!pull && !HttpSyncEngine.hasPending(plan)) return Result.success()
        // Every other end is final: new work starts with the next change.
        return if (HttpSync.run(name, pull)?.retry == true) Result.retry() else Result.success()
    }
}
