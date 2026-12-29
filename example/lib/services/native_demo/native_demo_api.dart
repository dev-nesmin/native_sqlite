import 'dart:convert';

// JNI and FFI don't exist on the web.
import 'native_demo_io.dart'
    if (dart.library.js_interop) 'native_demo_web.dart';

/// A row created or read by the example's Kotlin and Swift code.
class NativeUser {
  const NativeUser({
    required this.id,
    required this.name,
    required this.email,
    required this.age,
  });

  final int id;
  final String name;
  final String email;
  final int age;
}

/// The example's own Kotlin and Swift code, called directly through JNIgen and
/// FFIgen bindings.
class NativeDemoApi {
  late final NativeDemoCalls _calls = createNativeDemoCalls();

  Future<String> openDatabase() => _run(_calls.openDatabase);

  Future<void> closeDatabase() => _run(_calls.closeDatabase);

  Future<String> testNativeAccess() => _run(_calls.testNativeAccess);

  Future<List<String>> roundTripModelGallery() async =>
      (await _run<List<Object?>>(_calls.roundTripModelGallery)).cast();

  Future<String> scheduleBackgroundSync() =>
      _run(_calls.scheduleBackgroundSync);

  Future<void> enqueueBackgroundSyncNow() =>
      _run(_calls.enqueueBackgroundSyncNow);

  Future<int> runBackgroundSyncNow() => _run(_calls.runBackgroundSyncNow);

  Future<int> createUser(String name, String email) =>
      _run(() => _calls.createUser(name, email));

  Future<List<NativeUser>> getUsers() async => [
    for (final user in await _run<List<Object?>>(_calls.getUsers))
      if (user case {
        'id': final int id,
        'name': final String name,
        'email': final String email,
        'age': final int age,
      })
        NativeUser(id: id, name: name, email: email, age: age),
  ];

  Future<String> createNote(String body) => _run(() => _calls.createNote(body));

  Future<int> stressNativeWrites() => _run(_calls.stressNativeWrites);

  Future<T> _run<T>(Future<String?> Function() call) async {
    final json = await call();
    return (json == null ? null : jsonDecode(json)) as T;
  }
}

/// One platform's native calls; each answers with JSON or throws.
abstract interface class NativeDemoCalls {
  Future<String?> openDatabase();
  Future<String?> closeDatabase();
  Future<String?> testNativeAccess();
  Future<String?> roundTripModelGallery();
  Future<String?> scheduleBackgroundSync();
  Future<String?> enqueueBackgroundSyncNow();
  Future<String?> runBackgroundSyncNow();
  Future<String?> createUser(String name, String email);
  Future<String?> getUsers();
  Future<String?> createNote(String body);
  Future<String?> stressNativeWrites();
}

/// A failure reported by the example's native code.
class NativeDemoException implements Exception {
  const NativeDemoException(this.message);

  final String message;

  @override
  String toString() => message;
}
