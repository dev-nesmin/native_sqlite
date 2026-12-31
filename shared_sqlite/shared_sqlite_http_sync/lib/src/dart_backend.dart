import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_sqlite/shared_sqlite.dart';

import 'backend.dart';
import 'engine.dart';
import 'plan.dart';

/// Returns the backend for this platform.
SyncBackend createBackend() => DartBackend();

/// Syncs from Dart while the app is open.
final class DartBackend implements SyncBackend {
  final Map<String, _Session> _sessions = {};

  @override
  Future<void> start(
    SharedSqliteDatabase database,
    Map<String, Object?> plan,
  ) async {
    final previous = _sessions[database.name];
    await stop(database.name);
    previous?.passTokensTo(plan);
    _sessions[database.name] = _Session(database, plan)..listen();
  }

  @override
  Future<void> sync(String name, {required bool automatic}) async =>
      _sessions[name]?.sync(pull: true);

  @override
  Future<void> stop(String name) async => _sessions.remove(name)?.close();

  @override
  Future<(String, String?)?> tokens(String name) async {
    final auth = _sessions[name]?.plan['auth'] as Map<String, Object?>?;
    return auth == null
        ? null
        : (auth['access']! as String, auth['refresh'] as String?);
  }
}

final class _Session {
  _Session(this.database, this.plan) : _configured = jsonEncode(plan['auth']);

  final SharedSqliteDatabase database;
  final Map<String, Object?> plan;

  /// The tokens as the app passed them, before any refresh.
  final String _configured;
  final http.Client _client = http.Client();
  late final SyncEngine _engine = SyncEngine(database, plan, _client);
  StreamSubscription<QueryResult>? _changes;
  Timer? _interval;
  Timer? _retry;
  int _failures = 0;
  bool _closed = false;
  Future<void> _tail = Future.value();

  /// Keeps renewed tokens if the app starts again with the same old ones.
  void passTokensTo(Map<String, Object?> next) {
    if (jsonEncode(next['auth']) == _configured) next['auth'] = plan['auth'];
  }

  void listen() {
    if (plan['autoSync']! as bool) {
      _changes = database
          .watch(
            'SELECT COUNT(*), SUM(rev) FROM $rowsTable '
            'WHERE dirty > 0 AND error IS NULL',
            [
              for (final table in plan['tables']! as List<Object?>)
                (table! as Map<String, Object?>)['name']! as String,
            ],
          )
          .listen((result) {
            final waiting = result.rows.single.first! as num;
            // While a retry is planned, the server or connection is down.
            if (waiting >= (plan['minPending']! as num) && _retry == null) {
              unawaited(sync(pull: false));
            }
          }, onError: (_) {});
    }
    if (plan['intervalSeconds'] case final num seconds) {
      _interval = Timer.periodic(
        Duration(seconds: max(1, seconds.toInt())),
        (_) => unawaited(sync(pull: true)),
      );
    }
  }

  /// Syncs never overlap, so one waits for the one before.
  Future<void> sync({required bool pull}) => _tail = _tail.then((_) async {
    if (_closed || !SharedSqlite.isOpen(database.name)) return;
    _retry?.cancel();
    _retry = null;
    try {
      final stopped = await _engine.run(pull: pull);
      if (stopped == null || !stopped.retry) {
        _failures = 0;
        return;
      }
      final delay =
          stopped.retryAfter ??
          Duration(seconds: min(300, 5 * pow(2, _failures).toInt()));
      _failures = min(_failures + 1, 6);
      if (!_closed) {
        _retry = Timer(delay, () => unawaited(sync(pull: pull)));
      }
    } catch (_) {
      // The database was closed meanwhile; its changes stay queued.
    }
  });

  Future<void> close() async {
    _closed = true;
    _interval?.cancel();
    _retry?.cancel();
    await _changes?.cancel();
    // Ends a request in progress, whose change stays queued.
    _client.close();
    await _tail;
  }
}
