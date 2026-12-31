import 'package:jni/jni.dart';

import '../native_backend.dart';
import 'http_sync_bridge.g.dart';

/// Calls the Kotlin code directly through JNIgen bindings.
final class AndroidBackend extends NativeBackend {
  late final HttpSyncBridge _bridge = HttpSyncBridge(
    HttpSyncReplyHandler.implement(
      $HttpSyncReplyHandler(
        onReply: (id, value, error) => onReply(
          id,
          value?.toDartString(releaseOriginal: true),
          error?.toDartString(releaseOriginal: true),
        ),
        onReply$async: true,
      ),
    ),
  );

  @override
  void sendStart(int id, String name, String plan) => using(
    (arena) => _bridge.start(id, name.toJava(arena), plan.toJava(arena)),
  );

  @override
  void sendSync(int id, String name, {required bool automatic}) =>
      using((arena) => _bridge.sync(id, name.toJava(arena), automatic));

  @override
  void sendStop(int id, String name) =>
      using((arena) => _bridge.stop(id, name.toJava(arena)));

  @override
  void sendTokens(int id, String name) =>
      using((arena) => _bridge.tokens(id, name.toJava(arena)));
}

extension on String {
  JString toJava(Arena arena) => toJString()..releasedBy(arena);
}
