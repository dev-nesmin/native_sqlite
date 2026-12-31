package dev.nesmin.shared_sqlite.http_sync

import androidx.annotation.Keep
import org.json.JSONObject
import java.util.concurrent.Executors

/** Receives the result of one [HttpSyncBridge] call. */
@Keep
interface HttpSyncReplyHandler {
    fun onReply(id: Long, value: String?, error: String?)
}

/**
 * The Kotlin API that Dart calls directly through JNIgen bindings.
 *
 * Every method returns immediately and answers with the caller's `id`. This is
 * an implementation detail of the plugin. Native code should use [HttpSync].
 */
@Keep
class HttpSyncBridge(private val handler: HttpSyncReplyHandler) {
    fun start(id: Long, name: String, plan: String) =
        reply(id) { HttpSync.start(name, JSONObject(plan)); null }

    fun sync(id: Long, name: String, automatic: Boolean) =
        reply(id) {
            HttpSync.plan(name)?.takeUnless { automatic && HttpSync.mustWaitForWifi(it) }?.let { plan ->
                // The app may be closed before the connection is back.
                if (HttpSync.run(name, pull = true)?.retry == true && plan.getBoolean("autoSync")) {
                    HttpSync.schedule(name, plan)
                }
            }
            null
        }

    fun stop(id: Long, name: String) = reply(id) { HttpSync.stop(name); null }

    fun tokens(id: Long, name: String) =
        reply(id) { HttpSync.plan(name)?.optJSONObject("auth")?.toString() }

    private fun reply(id: Long, action: () -> String?) = executor.execute {
        try {
            handler.onReply(id, action(), null)
        } catch (error: Exception) {
            handler.onReply(id, null, error.message ?: error.toString())
        }
    }

    private companion object {
        val executor = Executors.newCachedThreadPool { runnable ->
            Thread(runnable, "shared-sqlite-http-sync-call").apply { isDaemon = true }
        }
    }
}
