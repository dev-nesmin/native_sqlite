import Flutter

/// Dart reaches the sync through `HttpSyncBridge` and FFI, not a channel.
public class HttpSyncPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        // Dart finds the class by name at runtime; this reference keeps the
        // linker from dropping it when the plugin is linked statically.
        _ = HttpSyncBridge.self
        HttpSync.shared.activate()
    }
}
