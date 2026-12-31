import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_sqlite/shared_sqlite.dart';

import 'android/android_backend.dart';
import 'backend.dart';
import 'dart_backend.dart';
import 'ios/ios_backend.dart';

/// Returns the backend for this platform.
SyncBackend createBackend() => Platform.isAndroid
    ? AndroidBackend()
    : Platform.isIOS
    ? IosBackend()
    : DartBackend();

/// Leaves the syncs to Kotlin or Swift, which go on without Flutter.
///
/// Subclasses start a native call and pass its answer to [onReply].
abstract base class NativeBackend implements SyncBackend {
  final Map<int, Completer<String?>> _pending = {};
  int _nextId = 0;

  /// Completes the call [id] with its [value] or [error].
  void onReply(int id, String? value, String? error) {
    final completer = _pending.remove(id);
    if (error != null) {
      completer?.completeError(StateError(error));
    } else {
      completer?.complete(value);
    }
  }

  Future<String?> _call(void Function(int id) send) {
    final id = _nextId++;
    final completer = _pending[id] = Completer();
    send(id);
    return completer.future;
  }

  /// Starts syncing with the JSON-encoded [plan].
  void sendStart(int id, String name, String plan);

  /// Syncs once in both directions.
  void sendSync(int id, String name, {required bool automatic});

  /// Stops syncing and deletes the plan.
  void sendStop(int id, String name);

  /// Answers with the JSON-encoded tokens.
  void sendTokens(int id, String name);

  @override
  Future<void> start(
    SharedSqliteDatabase database,
    Map<String, Object?> plan,
  ) => _call((id) => sendStart(id, database.name, jsonEncode(plan)));

  @override
  Future<void> sync(String name, {required bool automatic}) =>
      _call((id) => sendSync(id, name, automatic: automatic));

  @override
  Future<void> stop(String name) => _call((id) => sendStop(id, name));

  @override
  Future<(String, String?)?> tokens(String name) async {
    final json = await _call((id) => sendTokens(id, name));
    if (json == null) return null;
    final auth = jsonDecode(json) as Map<String, Object?>;
    return (auth['access']! as String, auth['refresh'] as String?);
  }
}
