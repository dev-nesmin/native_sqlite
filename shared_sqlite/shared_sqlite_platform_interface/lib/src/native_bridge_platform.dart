import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models/database_config.dart';
import 'models/shared_sqlite_exception.dart';
import 'models/unreadable_value_exception.dart';
import 'models/query_result.dart';
import 'shared_sqlite_platform_interface.dart';

/// A [SharedSqlitePlatform] whose native side is called directly through
/// generated FFI or JNI bindings.
///
/// Subclasses implement the `send` methods by starting the native operation and
/// returning immediately. The native side runs the operation off the calling
/// thread and answers with the same id, which subclasses pass to [onReply].
///
/// SQL values and results cross the bridge as [StandardMessageCodec] bytes. A
/// reply is `[true, result]` or `[false, message, code, extendedCode, sql]`.
///
/// The native side also reports changes made outside this isolate, as
/// `[name, tables]` with the id [changeEvent].
abstract class NativeBridgePlatform extends SharedSqlitePlatform {
  static const _codec = StandardMessageCodec();

  final Map<int, Completer<Object?>> _pending = {};
  int _nextId = 0;

  /// The reply id of change events, which no operation uses.
  static const changeEvent = -1;

  final StreamController<({String databaseName, Set<String> tables})>
  _externalChanges = StreamController.broadcast();

  @override
  Stream<({String databaseName, Set<String> tables})> get externalChanges =>
      _externalChanges.stream;

  /// Completes the operation [id] with the encoded [reply], or announces a
  /// change when [id] is [changeEvent].
  @protected
  void onReply(int id, Uint8List reply) {
    if (id == changeEvent) {
      final [name as String, tables as List<Object?>] =
          _decode(reply)! as List<Object?>;
      _externalChanges.add((
        databaseName: name,
        tables: tables.cast<String>().toSet(),
      ));
      return;
    }
    final completer = _pending.remove(id);
    if (completer == null) return;
    try {
      final message = _decode(reply)! as List<Object?>;
      if (message[0]! as bool) {
        completer.complete(message[1]);
      } else {
        completer.completeError(_error(message));
      }
    } catch (error, stackTrace) {
      completer.completeError(error, stackTrace);
    }
  }

  /// Opens a database described by the encoded [config] map.
  @protected
  void sendOpenDatabase(int id, String name, Uint8List config);

  /// Closes the database [name].
  @protected
  void sendCloseDatabase(int id, String name);

  /// Runs [sql] and answers with the number of affected rows.
  @protected
  void sendExecute(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  );

  /// Runs an INSERT and answers with the new row id.
  @protected
  void sendExecuteInsert(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  );

  /// Runs a query and answers with a result map.
  @protected
  void sendQuery(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  );

  /// Inserts the encoded [values] and answers with the new row id.
  @protected
  void sendInsert(
    int id,
    String name,
    String table,
    Uint8List values,
    String? transactionId,
  );

  /// Updates rows and answers with their number.
  @protected
  void sendUpdate(
    int id,
    String name,
    String table,
    Uint8List values,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  );

  /// Deletes rows and answers with their number.
  @protected
  void sendDelete(
    int id,
    String name,
    String table,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  );

  /// Starts the transaction [transactionId].
  @protected
  void sendBeginTransaction(int id, String name, String transactionId);

  /// Commits or rolls back the transaction [transactionId].
  @protected
  void sendEndTransaction(
    int id,
    String name,
    String transactionId, {
    required bool commit,
  });

  /// Runs the encoded [operations] in the transaction [transactionId], or in
  /// one of their own.
  @protected
  void sendBatch(
    int id,
    String name,
    Uint8List operations,
    String? transactionId,
  );

  /// Answers with the encrypted form of each of the encoded [values].
  @protected
  void sendEncryptValues(int id, String name, Uint8List values);

  /// Answers with a result map whose only row are the decrypted [values].
  @protected
  void sendDecryptValues(int id, String name, Uint8List values);

  /// Answers with the path of the database [name].
  @protected
  void sendGetDatabasePath(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  );

  /// Answers whether the database [name] exists.
  @protected
  void sendDatabaseExists(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  );

  /// Writes [bytes] as the file of the database [name].
  @protected
  void sendImportDatabase(
    int id,
    String name,
    Uint8List bytes,
    String? directory,
    String? iosAppGroup, {
    required bool overwrite,
  });

  /// Answers with the bytes of the open database [name].
  @protected
  void sendExportDatabase(int id, String name);

  /// Deletes the database [name].
  @protected
  void sendDeleteDatabase(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  );

  @override
  Future<String> openDatabase(DatabaseConfig config) =>
      _call((id) => sendOpenDatabase(id, config.name, _encode(config.toMap())));

  @override
  Future<void> closeDatabase(String databaseName) =>
      _call((id) => sendCloseDatabase(id, databaseName));

  @override
  Future<int> execute(
    String databaseName,
    String sql,
    List<Object?>? arguments,
  ) => _call(
    (id) => sendExecute(id, databaseName, sql, _encodeArgs(arguments), null),
  );

  @override
  Future<int> executeInsert(
    String databaseName,
    String sql,
    List<Object?>? arguments,
  ) => _call(
    (id) =>
        sendExecuteInsert(id, databaseName, sql, _encodeArgs(arguments), null),
  );

  @override
  Future<QueryResult> query(
    String databaseName,
    String sql,
    List<Object?>? arguments,
  ) => _query(databaseName, sql, arguments, null);

  @override
  Future<int> insert(
    String databaseName,
    String table,
    Map<String, Object?> values,
  ) =>
      _call((id) => sendInsert(id, databaseName, table, _encode(values), null));

  @override
  Future<int> update(
    String databaseName,
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) => _update(databaseName, table, values, where, whereArgs, null);

  @override
  Future<int> delete(
    String databaseName,
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) => _delete(databaseName, table, where, whereArgs, null);

  @override
  Future<void> beginTransaction(String databaseName, String transactionId) =>
      _call((id) => sendBeginTransaction(id, databaseName, transactionId));

  @override
  Future<void> endTransaction(
    String databaseName,
    String transactionId, {
    required bool commit,
  }) => _call(
    (id) => sendEndTransaction(id, databaseName, transactionId, commit: commit),
  );

  @override
  Future<int> transactionExecute(
    String databaseName,
    String transactionId,
    String sql,
    List<Object?>? arguments,
  ) => _call(
    (id) => sendExecute(
      id,
      databaseName,
      sql,
      _encodeArgs(arguments),
      transactionId,
    ),
  );

  @override
  Future<int> transactionExecuteInsert(
    String databaseName,
    String transactionId,
    String sql,
    List<Object?>? arguments,
  ) => _call(
    (id) => sendExecuteInsert(
      id,
      databaseName,
      sql,
      _encodeArgs(arguments),
      transactionId,
    ),
  );

  @override
  Future<QueryResult> transactionQuery(
    String databaseName,
    String transactionId,
    String sql,
    List<Object?>? arguments,
  ) => _query(databaseName, sql, arguments, transactionId);

  @override
  Future<int> transactionInsert(
    String databaseName,
    String transactionId,
    String table,
    Map<String, Object?> values,
  ) => _call(
    (id) => sendInsert(id, databaseName, table, _encode(values), transactionId),
  );

  @override
  Future<int> transactionUpdate(
    String databaseName,
    String transactionId,
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) => _update(databaseName, table, values, where, whereArgs, transactionId);

  @override
  Future<int> transactionDelete(
    String databaseName,
    String transactionId,
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) => _delete(databaseName, table, where, whereArgs, transactionId);

  @override
  Future<List<Object?>> executeBatch(
    String databaseName,
    List<Map<String, Object?>> operations,
  ) => _batch(databaseName, operations, null);

  @override
  Future<List<Object?>> transactionBatch(
    String databaseName,
    String transactionId,
    List<Map<String, Object?>> operations,
  ) => _batch(databaseName, operations, transactionId);

  Future<List<Object?>> _batch(
    String name,
    List<Map<String, Object?>> operations,
    String? transactionId,
  ) async {
    final results = await _call<List<Object?>>(
      (id) => sendBatch(id, name, _encode(operations), transactionId),
    );
    return [
      for (final result in results)
        if (result is Map) _queryResult(result).toMap() else result,
    ];
  }

  @override
  Future<List<Object?>> encryptValues(
    String databaseName,
    List<Object?> values,
  ) => _call((id) => sendEncryptValues(id, databaseName, _encode(values)));

  @override
  Future<List<Object?>> decryptValues(
    String databaseName,
    List<Object?> values,
  ) async => _queryResult(
    await _call<Map<Object?, Object?>>(
      (id) => sendDecryptValues(id, databaseName, _encode(values)),
    ),
  ).rows.single;

  @override
  Future<String> getDatabasePath(
    String databaseName, {
    String? directory,
    String? iosAppGroup,
  }) => _call(
    (id) => sendGetDatabasePath(id, databaseName, directory, iosAppGroup),
  );

  @override
  Future<bool> databaseExists(
    String databaseName, {
    String? directory,
    String? iosAppGroup,
  }) => _call(
    (id) => sendDatabaseExists(id, databaseName, directory, iosAppGroup),
  );

  @override
  Future<void> importDatabase(
    String databaseName,
    Uint8List bytes, {
    String? directory,
    String? iosAppGroup,
    bool overwrite = false,
  }) => _call(
    (id) => sendImportDatabase(
      id,
      databaseName,
      bytes,
      directory,
      iosAppGroup,
      overwrite: overwrite,
    ),
  );

  @override
  Future<Uint8List> exportDatabase(String databaseName) =>
      _call((id) => sendExportDatabase(id, databaseName));

  @override
  Future<void> deleteDatabase(
    String databaseName, {
    String? directory,
    String? iosAppGroup,
  }) => _call(
    (id) => sendDeleteDatabase(id, databaseName, directory, iosAppGroup),
  );

  Future<QueryResult> _query(
    String name,
    String sql,
    List<Object?>? arguments,
    String? transactionId,
  ) async => _queryResult(
    await _call<Map<Object?, Object?>>(
      (id) => sendQuery(id, name, sql, _encodeArgs(arguments), transactionId),
    ),
  );

  Future<int> _update(
    String name,
    String table,
    Map<String, Object?> values,
    String? where,
    List<Object?>? whereArgs,
    String? transactionId,
  ) => _call(
    (id) => sendUpdate(
      id,
      name,
      table,
      _encode(values),
      where,
      _encodeArgs(whereArgs),
      transactionId,
    ),
  );

  Future<int> _delete(
    String name,
    String table,
    String? where,
    List<Object?>? whereArgs,
    String? transactionId,
  ) => _call(
    (id) => sendDelete(
      id,
      name,
      table,
      where,
      _encodeArgs(whereArgs),
      transactionId,
    ),
  );

  Future<T> _call<T>(void Function(int id) send) async {
    final id = _nextId++;
    final completer = _pending[id] = Completer<Object?>();
    try {
      send(id);
    } catch (_) {
      _pending.remove(id);
      rethrow;
    }
    return await completer.future as T;
  }

  static Uint8List _encode(Object? value) {
    final data = _codec.encodeMessage(value)!;
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  static Uint8List? _encodeArgs(List<Object?>? arguments) =>
      arguments == null ? null : _encode(arguments);

  static Object? _decode(Uint8List bytes) =>
      _codec.decodeMessage(ByteData.sublistView(bytes));

  static Exception _error(List<Object?> reply) {
    final [_, message as String?, code as int?, extendedCode as int?, sql] =
        reply;
    if (code == null) {
      return PlatformException(code: 'SHARED_SQLITE_ERROR', message: message);
    }
    if (code == UnreadableValueException.nativeCode) {
      return UnreadableValueException(
        message ?? 'An encrypted value cannot be decrypted.',
      );
    }
    return SharedSqliteException(
      resultCode: code,
      extendedResultCode: extendedCode ?? code,
      message: message ?? 'SQLite operation failed',
      sql: sql as String?,
    );
  }

  static QueryResult _queryResult(Map<Object?, Object?> map) {
    final result = QueryResult.fromMap(map.cast());
    // The iOS codec would truncate text at an embedded NUL, so that side sends
    // such cells separately as [row, column, UTF-8 bytes].
    for (final cell in map['nulTexts'] as List<Object?>? ?? const []) {
      final [row as int, column as int, text as Uint8List] =
          cell! as List<Object?>;
      result.rows[row][column] = utf8.decode(text);
    }
    return result;
  }
}
