package dev.nesmin.shared_sqlite

import io.flutter.embedding.engine.plugins.FlutterPlugin

/**
 * Gives [SharedSqliteManager] the application context.
 *
 * Dart reaches the database through [SharedSqliteBridge] and JNI, so no
 * platform channel is registered. Databases stay open when an engine detaches
 * because other engines and native code may share them.
 */
class SharedSqlitePlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        SharedSqliteManager.Instance.initialize(binding.applicationContext)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit
}
