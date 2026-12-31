package dev.nesmin.shared_sqlite.http_sync

import android.content.Context
import androidx.startup.Initializer
import dev.nesmin.shared_sqlite.SharedSqliteManager
import io.flutter.embedding.engine.plugins.FlutterPlugin

/** Dart reaches the sync through [HttpSyncBridge] and JNI, not a channel. */
class HttpSyncPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) =
        HttpSync.initialize(binding.applicationContext)

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit
}

/** Starts watching for changes whenever Android starts the app's process. */
class HttpSyncInitializer : Initializer<Unit> {
    override fun create(context: Context) {
        SharedSqliteManager.Instance.initialize(context)
        HttpSync.initialize(context)
    }

    override fun dependencies(): List<Class<out Initializer<*>>> = emptyList()
}
