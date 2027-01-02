/// Android implementation of the shared_sqlite platform API.
library;

import 'dart:ffi' show DynamicLibrary, Finalizable, NativeFinalizer, Pointer;
import 'dart:typed_data';

import 'package:jni/jni.dart';
import 'package:shared_sqlite_platform_interface/native_bridge.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

import 'src/shared_sqlite_bridge.g.dart';

/// The Android implementation of [SharedSqlitePlatform].
///
/// Calls the plugin's Kotlin code directly through JNIgen bindings.
class SharedSqliteAndroid extends NativeBridgePlatform {
  /// Registers this class as the default instance of [SharedSqlitePlatform].
  static void registerWith() {
    SharedSqlitePlatform.instance = SharedSqliteAndroid();
  }

  // Closes the pipe when the isolate ends. The references of package:jni would
  // only be released by the next garbage collection.
  static final _isolateFinalizer = NativeFinalizer(
    DynamicLibrary.process().lookup('close'),
  );
  final _isolate = _Isolate();

  late final SharedSqliteBridge _bridge = () {
    final bridge = _createBridge();
    _isolateFinalizer.attach(
      _isolate,
      Pointer.fromAddress(bridge.openIsolatePipe()),
    );
    return bridge;
  }();

  // Replies arrive on the isolate that created the handler.
  SharedSqliteBridge _createBridge() => SharedSqliteBridge(
    SharedSqliteReplyHandler.implement(
      $SharedSqliteReplyHandler(
        onReply: (id, reply) {
          final bytes = reply.getRange(0, reply.length);
          reply.release();
          onReply(id, Uint8List.sublistView(bytes));
        },
        onReply$async: true,
      ),
    ),
  );

  @override
  void sendOpenDatabase(int id, String name, Uint8List config) => using(
    (arena) =>
        _bridge.openDatabase(id, name.toJava(arena), config.toJava(arena)),
  );

  @override
  void sendCloseDatabase(int id, String name) =>
      using((arena) => _bridge.closeDatabase(id, name.toJava(arena)));

  @override
  void sendExecute(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => using(
    (arena) => _bridge.execute(
      id,
      name.toJava(arena),
      sql.toJava(arena),
      arguments?.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendExecuteInsert(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => using(
    (arena) => _bridge.executeInsert(
      id,
      name.toJava(arena),
      sql.toJava(arena),
      arguments?.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendQuery(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => using(
    (arena) => _bridge.query(
      id,
      name.toJava(arena),
      sql.toJava(arena),
      arguments?.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendInsert(
    int id,
    String name,
    String table,
    Uint8List values,
    String? transactionId,
  ) => using(
    (arena) => _bridge.insert(
      id,
      name.toJava(arena),
      table.toJava(arena),
      values.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendUpdate(
    int id,
    String name,
    String table,
    Uint8List values,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  ) => using(
    (arena) => _bridge.update(
      id,
      name.toJava(arena),
      table.toJava(arena),
      values.toJava(arena),
      where?.toJava(arena),
      whereArgs?.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendDelete(
    int id,
    String name,
    String table,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  ) => using(
    (arena) => _bridge.delete(
      id,
      name.toJava(arena),
      table.toJava(arena),
      where?.toJava(arena),
      whereArgs?.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendBeginTransaction(int id, String name, String transactionId) => using(
    (arena) => _bridge.beginTransaction(
      id,
      name.toJava(arena),
      transactionId.toJava(arena),
    ),
  );

  @override
  void sendEndTransaction(
    int id,
    String name,
    String transactionId, {
    required bool commit,
  }) => using(
    (arena) => _bridge.endTransaction(
      id,
      name.toJava(arena),
      transactionId.toJava(arena),
      commit,
    ),
  );

  @override
  void sendBatch(
    int id,
    String name,
    Uint8List operations,
    String? transactionId,
  ) => using(
    (arena) => _bridge.batch(
      id,
      name.toJava(arena),
      operations.toJava(arena),
      transactionId?.toJava(arena),
    ),
  );

  @override
  void sendEncryptValues(int id, String name, Uint8List values) => using(
    (arena) =>
        _bridge.encryptValues(id, name.toJava(arena), values.toJava(arena)),
  );

  @override
  void sendDecryptValues(int id, String name, Uint8List values) => using(
    (arena) =>
        _bridge.decryptValues(id, name.toJava(arena), values.toJava(arena)),
  );

  @override
  void sendGetDatabasePath(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) {
    _rejectAppGroup(iosAppGroup);
    using(
      (arena) => _bridge.getDatabasePath(
        id,
        name.toJava(arena),
        directory?.toJava(arena),
      ),
    );
  }

  @override
  void sendDatabaseExists(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) {
    _rejectAppGroup(iosAppGroup);
    using(
      (arena) => _bridge.databaseExists(
        id,
        name.toJava(arena),
        directory?.toJava(arena),
      ),
    );
  }

  @override
  void sendImportDatabase(
    int id,
    String name,
    Uint8List bytes,
    String? directory,
    String? iosAppGroup, {
    required bool overwrite,
  }) {
    _rejectAppGroup(iosAppGroup);
    using(
      (arena) => _bridge.importDatabase(
        id,
        name.toJava(arena),
        bytes.toJava(arena),
        directory?.toJava(arena),
        overwrite,
      ),
    );
  }

  @override
  void sendExportDatabase(int id, String name) =>
      using((arena) => _bridge.exportDatabase(id, name.toJava(arena)));

  @override
  void sendDeleteDatabase(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) {
    _rejectAppGroup(iosAppGroup);
    using(
      (arena) => _bridge.deleteDatabase(
        id,
        name.toJava(arena),
        directory?.toJava(arena),
      ),
    );
  }

  @override
  Future<String> openDatabase(DatabaseConfig config) async {
    _rejectAppGroup(config.iosAppGroup);
    return super.openDatabase(config);
  }

  static void _rejectAppGroup(String? iosAppGroup) {
    if (iosAppGroup != null) {
      throw UnsupportedError('iosAppGroup is only supported on iOS.');
    }
  }
}

final class _Isolate implements Finalizable {}

extension on String {
  JString toJava(Arena arena) => toJString()..releasedBy(arena);
}

extension on Uint8List {
  // An Int8List view lets the copy into the Java array be a single memcpy.
  JByteArray toJava(Arena arena) =>
      JByteArray.of(Int8List.sublistView(this))..releasedBy(arena);
}
