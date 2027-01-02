/// iOS implementation of the shared_sqlite platform API.
library;

import 'dart:ffi' show DynamicLibrary, Finalizable, NativeFinalizer;
import 'dart:typed_data';

import 'package:shared_sqlite_platform_interface/native_bridge.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';
import 'package:objective_c/objective_c.dart';

import 'src/shared_sqlite_bridge.g.dart';

/// The iOS implementation of [SharedSqlitePlatform].
///
/// Calls the plugin's Swift code directly through FFIgen bindings.
class SharedSqliteIOS extends NativeBridgePlatform {
  /// Registers this class as the default instance of [SharedSqlitePlatform].
  static void registerWith() {
    SharedSqlitePlatform.instance = SharedSqliteIOS();
  }

  // Runs when the isolate ends. The references of package:objective_c would
  // only be released by the next garbage collection.
  static final _isolateFinalizer = NativeFinalizer(
    DynamicLibrary.process().lookup('objc_release'),
  );
  final _isolate = _Isolate();

  late final SharedSqliteBridge _bridge = () {
    final bridge = _createBridge();
    // Both references count, so both are given up for the finalizer's own.
    final allocated = SharedSqliteOwner.alloc();
    final owner = allocated.initWithBridge(bridge);
    _isolateFinalizer.attach(
      _isolate,
      owner.ref.retainAndReturnPointer().cast(),
    );
    owner.ref.release();
    allocated.ref.release();
    return bridge;
  }();

  // Replies arrive on the isolate that created the listener block.
  SharedSqliteBridge _createBridge() =>
      SharedSqliteBridge.alloc().initWithReply(
        ObjCBlock_ffiVoid_Int64_NSData.listener(
          (id, reply) => onReply(id, reply.toList()),
        ),
      );

  @override
  void sendOpenDatabase(int id, String name, Uint8List config) =>
      _bridge.openDatabaseWithId(
        id,
        name: name.toNSString(),
        config: config.toNSData(),
      );

  @override
  void sendCloseDatabase(int id, String name) =>
      _bridge.closeDatabaseWithId(id, name: name.toNSString());

  @override
  void sendExecute(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _bridge.executeWithId(
    id,
    name: name.toNSString(),
    sql: sql.toNSString(),
    arguments: arguments?.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendExecuteInsert(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _bridge.executeInsertWithId(
    id,
    name: name.toNSString(),
    sql: sql.toNSString(),
    arguments: arguments?.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendQuery(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _bridge.queryWithId(
    id,
    name: name.toNSString(),
    sql: sql.toNSString(),
    arguments: arguments?.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendInsert(
    int id,
    String name,
    String table,
    Uint8List values,
    String? transactionId,
  ) => _bridge.insertWithId(
    id,
    name: name.toNSString(),
    table: table.toNSString(),
    values: values.toNSData(),
    transactionId: transactionId?.toNSString(),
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
  ) => _bridge.updateWithId(
    id,
    name: name.toNSString(),
    table: table.toNSString(),
    values: values.toNSData(),
    whereClause: where?.toNSString(),
    whereArgs: whereArgs?.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendDelete(
    int id,
    String name,
    String table,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  ) => _bridge.deleteWithId(
    id,
    name: name.toNSString(),
    table: table.toNSString(),
    whereClause: where?.toNSString(),
    whereArgs: whereArgs?.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendBeginTransaction(int id, String name, String transactionId) =>
      _bridge.beginTransactionWithId(
        id,
        name: name.toNSString(),
        transactionId: transactionId.toNSString(),
      );

  @override
  void sendEndTransaction(
    int id,
    String name,
    String transactionId, {
    required bool commit,
  }) => _bridge.endTransactionWithId(
    id,
    name: name.toNSString(),
    transactionId: transactionId.toNSString(),
    commit: commit,
  );

  @override
  void sendBatch(
    int id,
    String name,
    Uint8List operations,
    String? transactionId,
  ) => _bridge.batchWithId(
    id,
    name: name.toNSString(),
    operations: operations.toNSData(),
    transactionId: transactionId?.toNSString(),
  );

  @override
  void sendEncryptValues(int id, String name, Uint8List values) =>
      _bridge.encryptValuesWithId(
        id,
        name: name.toNSString(),
        values: values.toNSData(),
      );

  @override
  void sendDecryptValues(int id, String name, Uint8List values) =>
      _bridge.decryptValuesWithId(
        id,
        name: name.toNSString(),
        values: values.toNSData(),
      );

  @override
  void sendGetDatabasePath(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _bridge.getDatabasePathWithId(
    id,
    name: name.toNSString(),
    directory: directory?.toNSString(),
    iosAppGroup: iosAppGroup?.toNSString(),
  );

  @override
  void sendDatabaseExists(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _bridge.databaseExistsWithId(
    id,
    name: name.toNSString(),
    directory: directory?.toNSString(),
    iosAppGroup: iosAppGroup?.toNSString(),
  );

  @override
  void sendImportDatabase(
    int id,
    String name,
    Uint8List bytes,
    String? directory,
    String? iosAppGroup, {
    required bool overwrite,
  }) => _bridge.importDatabaseWithId(
    id,
    name: name.toNSString(),
    bytes: bytes.toNSData(),
    directory: directory?.toNSString(),
    iosAppGroup: iosAppGroup?.toNSString(),
    overwrite: overwrite,
  );

  @override
  void sendExportDatabase(int id, String name) =>
      _bridge.exportDatabaseWithId(id, name: name.toNSString());

  @override
  void sendDeleteDatabase(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _bridge.deleteDatabaseWithId(
    id,
    name: name.toNSString(),
    directory: directory?.toNSString(),
    iosAppGroup: iosAppGroup?.toNSString(),
  );
}

final class _Isolate implements Finalizable {}
