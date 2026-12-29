import Flutter

/// Links the FFI bridge into the app.
///
/// Dart reaches the database through `SharedSqliteBridge` and FFI, so no
/// platform channel is registered. Databases stay open when an engine detaches
/// because other engines and native code may share them.
public class SharedSqlitePlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        // Dart finds the class by name at runtime; this reference keeps the
        // linker from dropping it when the plugin is linked statically.
        _ = SharedSqliteBridge.self
    }
}
