import 'package:objective_c/objective_c.dart';

import '../native_backend.dart';
import 'http_sync_bridge.g.dart';

/// Calls the Swift code directly through FFIgen bindings.
final class IosBackend extends NativeBackend {
  late final HttpSyncBridge _bridge = HttpSyncBridge.alloc().initWithReply(
    ObjCBlock_ffiVoid_Int64_NSString_NSString.listener(
      (id, value, error) =>
          onReply(id, value?.toDartString(), error?.toDartString()),
    ),
  );

  @override
  void sendStart(int id, String name, String plan) =>
      _bridge.startWithId(id, name: name.toNSString(), plan: plan.toNSString());

  @override
  void sendSync(int id, String name, {required bool automatic}) =>
      _bridge.syncWithId(id, name: name.toNSString(), automatic: automatic);

  @override
  void sendStop(int id, String name) =>
      _bridge.stopWithId(id, name: name.toNSString());

  @override
  void sendTokens(int id, String name) =>
      _bridge.tokensWithId(id, name: name.toNSString());
}
