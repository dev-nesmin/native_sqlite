import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_sqlite/shared_sqlite.dart';

import 'backend.dart';
import 'config.dart';
import 'dart_backend.dart' if (dart.library.ffi) 'native_backend.dart';
import 'plan.dart';

final SyncBackend _backend = createBackend();

/// What a sync is doing and what still waits.
final class HttpSyncStatus {
  /// Creates a status.
  const HttpSyncStatus({
    required this.isSyncing,
    required this.pending,
    required this.failed,
    this.lastSyncedAt,
    this.lastError,
  });

  /// Whether a sync is running.
  final bool isSyncing;

  /// Local changes that wait to be sent.
  final int pending;

  /// Local changes the server rejected, see [HttpSync.failures].
  final int failed;

  /// When a sync last completed.
  final DateTime? lastSyncedAt;

  /// Why the last sync ended early, or null if it completed.
  final String? lastError;

  @override
  String toString() =>
      'HttpSyncStatus(isSyncing: $isSyncing, pending: $pending, '
      'failed: $failed, lastSyncedAt: $lastSyncedAt, lastError: $lastError)';
}

/// A local change the server rejected.
final class HttpSyncFailure {
  /// Creates a failure.
  const HttpSyncFailure(this.table, this.id, this.error);

  /// The table's name.
  final String table;

  /// The row's local primary key.
  final Object id;

  /// The status and the start of the server's answer.
  final String error;

  @override
  String toString() => 'HttpSyncFailure($table $id: $error)';
}

/// Keeps the tables of one database in sync with a REST API.
final class HttpSync {
  HttpSync._(this._database);

  final SharedSqliteDatabase _database;
  AppLifecycleListener? _lifecycle;

  static final Map<String, HttpSync> _active = {};

  /// Starts syncing [database] as described by [config], and syncs once.
  ///
  /// Call it on every start of the app, after opening the database. From then
  /// on every change to the listed tables is sent, whether Dart, Kotlin or
  /// Swift makes it.
  static Future<HttpSync> start(
    SharedSqliteDatabase database,
    HttpSyncConfig config,
  ) async {
    final previous = _active.remove(database.name);
    previous?._stopListening();
    final plan = await install(database, config);
    await _backend.start(database, plan);
    final sync = HttpSync._(database);
    _active[database.name] = sync;
    // Background isolates have no app to resume.
    if (kIsWeb || RootIsolateToken.instance != null) {
      WidgetsFlutterBinding.ensureInitialized();
      sync._lifecycle = AppLifecycleListener(
        onResume: () => unawaited(sync._syncQuietly()),
      );
    }
    unawaited(sync._syncQuietly());
    return sync;
  }

  void _stopListening() {
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  Future<void> _syncQuietly() async {
    try {
      await _backend.sync(_database.name, automatic: true);
    } catch (_) {
      // The status has the error.
    }
  }

  /// Sends all waiting changes, fetches the server's, and returns the result.
  ///
  /// Problems don't throw; see [HttpSyncStatus.lastError].
  Future<HttpSyncStatus> sync() async {
    await _backend.sync(_database.name, automatic: false);
    return _status((await _database.query(_statusSql)));
  }

  /// The current status, and again whenever it changes.
  Stream<HttpSyncStatus> get status =>
      _database.watch(_statusSql, const [rowsTable, metaTable]).map(_status);

  static const _statusSql =
      'SELECT '
      '(SELECT COUNT(*) FROM $rowsTable WHERE dirty > 0 AND error IS NULL), '
      '(SELECT COUNT(*) FROM $rowsTable WHERE error IS NOT NULL), '
      "(SELECT value FROM $metaTable WHERE key = 'running'), "
      "(SELECT value FROM $metaTable WHERE key = 'synced_at'), "
      "(SELECT value FROM $metaTable WHERE key = 'error')";

  static HttpSyncStatus _status(QueryResult result) {
    final [pending, failed, running, syncedAt, error] = result.rows.single;
    return HttpSyncStatus(
      pending: (pending! as num).toInt(),
      failed: (failed! as num).toInt(),
      isSyncing: running != null,
      lastSyncedAt: syncedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch((syncedAt as num).toInt()),
      lastError: error as String?,
    );
  }

  /// The changes the server rejected. Each is tried again once its row changes
  /// or [retryFailed] is called.
  Future<List<HttpSyncFailure>> failures() async => [
    for (final [table, id, error] in (await _database.query(
      'SELECT tbl, local_id, error FROM $rowsTable '
      'WHERE error IS NOT NULL ORDER BY seq',
    )).rows)
      HttpSyncFailure(table! as String, id!, error! as String),
  ];

  /// Sends the rejected changes again.
  Future<HttpSyncStatus> retryFailed() async {
    await _database.execute(
      'UPDATE $rowsTable SET error = NULL WHERE error IS NOT NULL',
    );
    return sync();
  }

  /// The tokens in use, which differ from the configured ones after a refresh.
  Future<({String accessToken, String? refreshToken})?> tokens() async =>
      switch (await _backend.tokens(_database.name)) {
        (final access, final refresh) => (
          accessToken: access,
          refreshToken: refresh,
        ),
        null => null,
      };

  /// Stops syncing and deletes the stored tokens. Changes are still recorded
  /// and sent after the next [start].
  Future<void> stop() {
    _stopListening();
    return stopDatabase(_database);
  }

  /// Like [stop], for a [database] that this run of the app didn't [start]
  /// syncing, as Android and iOS go on with the sync of an earlier run.
  static Future<void> stopDatabase(SharedSqliteDatabase database) async {
    _active.remove(database.name)?._stopListening();
    await _backend.stop(database.name);
  }

  /// Stops syncing and forgets everything about it, including unsent changes.
  /// The rows of your tables stay.
  ///
  /// Use it when a user signs out, together with clearing the tables.
  Future<void> reset() {
    _stopListening();
    return resetDatabase(_database);
  }

  /// Like [reset], for a [database] that this run of the app didn't [start]
  /// syncing.
  ///
  /// An earlier run may have: Android and iOS go on syncing by themselves, and
  /// the tokens and unsent changes stay stored. Does nothing if [database] was
  /// never synced.
  static Future<void> resetDatabase(SharedSqliteDatabase database) async {
    await stopDatabase(database);
    await database.transaction((txn) async {
      await dropTriggers(txn);
      await txn.execute('DROP TABLE IF EXISTS $rowsTable');
      await txn.execute('DROP TABLE IF EXISTS $metaTable');
    });
  }
}
