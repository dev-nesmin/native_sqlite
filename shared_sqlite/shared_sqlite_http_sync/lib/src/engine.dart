import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_sqlite/shared_sqlite.dart';

import 'plan.dart';

typedef _Json = Map<String, Object?>;

/// Ends a sync that can't continue, such as without a connection.
final class SyncStopped implements Exception {
  /// Ends the sync because of [message].
  const SyncStopped(this.message, {this.retry = true, this.retryAfter});

  /// What went wrong.
  final String message;

  /// Whether trying again later can help.
  final bool retry;

  /// How long the server asked to wait.
  final Duration? retryAfter;

  @override
  String toString() => message;
}

/// Runs a plan over HTTP. Used where there is no native engine: on the web, on
/// macOS, Windows and Linux, and in host tests.
///
/// `HttpSyncEngine.kt` and `HttpSyncEngine.swift` follow the same steps; keep
/// the three alike.
final class SyncEngine {
  /// Syncs [_db] by the plan of `install`.
  SyncEngine(this._db, this._plan, this._client)
    : _tables = [
        for (final table in _plan['tables']! as List<Object?>) table! as _Json,
      ],
      _auth = _plan['auth'] as _Json?;

  final SharedSqliteDatabase _db;
  final _Json _plan;
  final http.Client _client;
  final List<_Json> _tables;
  final _Json? _auth;

  /// Sends local changes and, if [pull], fetches server changes. Returns the
  /// error that ended it early, if any.
  Future<SyncStopped?> run({required bool pull}) async {
    await _setMeta('running', 1);
    SyncStopped? stopped;
    String? problem;
    try {
      final pulled = <String>{};
      if (pull) {
        // Learns which rows the server already has before sending the others.
        for (final table in _tables) {
          final isFirst =
              await _meta('pulled:${table['name']}') == null &&
              table['serverIds'] == false;
          if (table['push']! as bool && table['pull']! as bool && isFirst) {
            problem = await _tryPull(table) ?? problem;
            pulled.add(table['name']! as String);
          }
        }
      }
      await _push();
      if (pull) {
        for (final table in _tables) {
          if (table['pull']! as bool && !pulled.contains(table['name'])) {
            problem = await _tryPull(table) ?? problem;
          }
        }
      }
    } on SyncStopped catch (error) {
      stopped = error;
    } catch (error) {
      stopped = SyncStopped('$error');
    }
    await _setMeta('error', stopped?.message ?? problem);
    if (stopped == null && problem == null) {
      await _setMeta('synced_at', DateTime.now().millisecondsSinceEpoch);
    }
    await _setMeta('running', null);
    return stopped;
  }

  // Sending.

  Future<void> _push() async {
    var progress = true;
    // Rows that wait for their parent get another turn after it.
    while (progress) {
      progress = false;
      num last = -1;
      while (true) {
        final rows = (await _db.query(
          'SELECT * FROM $rowsTable WHERE dirty > 0 AND error IS NULL '
          'AND seq > ? ORDER BY seq LIMIT 1',
          [last],
        )).toMapList();
        if (rows.isEmpty) break;
        last = rows.single['seq']! as num;
        final table = _tables
            .where(
              (table) =>
                  table['name'] == rows.single['tbl'] && _is(table, 'push'),
            )
            .firstOrNull;
        if (table != null && await _pushRow(table, rows.single)) {
          progress = true;
        }
      }
    }
  }

  /// Returns whether anything was settled, so the caller doesn't loop forever.
  Future<bool> _pushRow(_Json table, _Json entry) async {
    if (!_hasUsableId(table, entry)) {
      await _fail(entry, 'This id cannot be used in an address.');
      return true;
    }
    if (entry['dirty'] == 2) return _pushDelete(table, entry);
    if (entry['known'] == 1) return _pushUpdate(table, entry);

    final entries = _int(table, 'batch') == 1
        ? [entry]
        : (await _db.query(
            'SELECT * FROM $rowsTable WHERE tbl = ? AND dirty = 1 '
            'AND known = 0 AND error IS NULL AND seq >= ? '
            'ORDER BY seq LIMIT ?',
            [table['name'], entry['seq'], table['batch']],
          )).toMapList();
    final bodies = <(_Json, _Json)>[];
    for (final entry in entries) {
      if (!_hasUsableId(table, entry)) continue;
      if (await _body(table, entry) case final body?) {
        bodies.add((entry, body));
      }
    }
    if (bodies.isEmpty) return false;
    // From here on, deleting a row is recorded. One deleted since it was read
    // must not be sent, as nothing would delete it on the server.
    final marked = await _db.transaction(
      (txn) async => [
        for (final row in bodies)
          if (await txn.execute(
                'UPDATE $rowsTable '
                'SET sent_rev = CASE sent_rev WHEN 0 THEN rev ELSE sent_rev END '
                'WHERE tbl = ? AND local_id = ? AND change_id = ? AND dirty = 1',
                [table['name'], row.$1['local_id'], row.$1['change_id']],
              ) ==
              1)
            row,
      ],
    );
    if (marked.length > 1 && await _createMany(table, marked)) return true;
    for (final (entry, body) in marked) {
      await _create(table, entry, body);
    }
    return true;
  }

  /// Returns false if the rows should be tried one by one.
  Future<bool> _createMany(_Json table, List<(_Json, _Json)> rows) async {
    final response = await _send(
      table['createMethod']! as String,
      _url(table),
      body: _payload(table, [for (final (_, body) in rows) body]),
      key: rows.first.$1['change_id']! as String,
    );
    if (!response.ok) return false;
    final json = response.json;
    final answers = switch (json) {
      final List<Object?> list => list,
      final _Json map =>
        [
              map[table['rootProperty']],
              map[table['itemsField']],
            ].whereType<List<Object?>>().firstOrNull ??
            const <Object?>[],
      _ => const <Object?>[],
    };
    final matches = answers.length == rows.length;
    if (_is(table, 'serverIds') &&
        !matches &&
        !_is(table, 'deleteAfterUpload')) {
      for (final (entry, _) in rows) {
        await _fail(entry, 'The batch answer does not list the created rows.');
      }
      return true;
    }
    for (final (index, (entry, _)) in rows.indexed) {
      final answer = matches ? answers[index] : null;
      await _settle(table, entry, answer is _Json ? answer : null);
    }
    return true;
  }

  Future<void> _create(_Json table, _Json entry, _Json body) async {
    final method = table['createMethod']! as String;
    final hasAddress = method != 'POST' && !_is(table, 'serverIds');
    final response = await _send(
      method,
      hasAddress ? _url(table, id: _remoteId(entry)) : _url(table),
      body: _payload(table, body),
      key: entry['change_id']! as String,
    );
    if (response.ok) {
      await _settle(table, entry, _answer(table, response.json));
    } else if (response.isConflict && !_is(table, 'serverIds')) {
      // The server has this id already.
      await _db.execute(
        'UPDATE $rowsTable SET known = 1, remote_id = local_id '
        'WHERE tbl = ? AND local_id = ?',
        [table['name'], entry['local_id']],
      );
      if (_is(_plan, 'keepServer')) await _takeServerRow(table, entry);
    } else {
      await _fail(entry, response.problem);
    }
  }

  Future<bool> _pushUpdate(_Json table, _Json entry) async {
    final body = await _body(table, entry);
    if (body == null) return false;
    final response = await _send(
      table['updateMethod']! as String,
      _url(table, id: _remoteId(entry)),
      body: _payload(table, body),
    );
    if (response.ok) {
      await _settle(table, entry, _answer(table, response.json));
    } else if (response.isConflict && _is(_plan, 'keepServer')) {
      await _takeServerRow(table, entry);
    } else {
      await _fail(entry, response.problem);
    }
    return true;
  }

  Future<bool> _pushDelete(_Json table, _Json entry) async {
    final id =
        entry['remote_id'] ??
        (_is(table, 'serverIds') ? null : entry['local_id']);
    // Without an id, the server's answer to its creation never arrived.
    if (id != null) {
      final response = await _send('DELETE', _url(table, id: id));
      if (!response.ok && response.status != 404 && response.status != 410) {
        await _fail(entry, response.problem);
        return true;
      }
    }
    await _db.transaction((txn) async {
      final removed = await txn.delete(
        rowsTable,
        where: 'tbl = ? AND local_id = ? AND rev = ?',
        whereArgs: [entry['tbl'], entry['local_id'], entry['rev']],
      );
      if (removed == 0) {
        // Created again meanwhile, which makes it a new row for the server.
        await txn.execute(
          'UPDATE $rowsTable SET known = 0, sent_rev = 0, remote_id = NULL, '
          'change_id = lower(hex(randomblob(16))) '
          'WHERE tbl = ? AND local_id = ?',
          [entry['tbl'], entry['local_id']],
        );
      }
    });
    return true;
  }

  /// The request body for one row or a list of them.
  Object _payload(_Json table, Object rows) {
    final params = _plan['params']! as _Json;
    if (table['rootProperty'] case final String root) {
      return {...params, root: rows};
    }
    return rows is List<_Json>
        ? [
            for (final row in rows) {...params, ...row},
          ]
        : {...params, ...rows as _Json};
  }

  /// The row in an answer, which may be inside `rootProperty` or `itemsField`.
  _Json? _answer(_Json table, Object? json) {
    if (json is! _Json || json.containsKey(table['idField'])) {
      return json is _Json ? json : null;
    }
    for (final field in [table['rootProperty'], table['itemsField']]) {
      if (json[field] case final _Json row) return row;
    }
    return json;
  }

  /// Records that the server has the revision in [entry].
  Future<void> _settle(_Json table, _Json entry, _Json? answer) async {
    final serverIds = _is(table, 'serverIds');
    final answerId = answer?[table['idField']];
    final id = entry['remote_id'] ?? (serverIds ? answerId : entry['local_id']);
    if (_is(table, 'deleteAfterUpload')) {
      await _applying((txn) async {
        final removed = await txn.delete(
          rowsTable,
          where: 'tbl = ? AND local_id = ? AND rev = ?',
          whereArgs: [entry['tbl'], entry['local_id'], entry['rev']],
        );
        if (removed == 1) await _deleteRow(txn, table, entry['local_id']);
      });
      return;
    }
    if (!_isId(id)) {
      await _fail(entry, "The answer has no usable '${table['idField']}'.");
      return;
    }
    await _applying((txn) async {
      await txn.execute(
        'UPDATE $rowsTable SET known = 1, remote_id = ? '
        'WHERE tbl = ? AND local_id = ?',
        [id, entry['tbl'], entry['local_id']],
      );
      // An earlier attempt may have created the row with older values, and the
      // server then ignores this one, so changed rows are sent once more.
      final cleared = await txn.update(
        rowsTable,
        {'dirty': 0, 'seq': null},
        where:
            'tbl = ? AND local_id = ? AND rev = ? '
            'AND (? = 1 OR sent_rev IN (0, rev))',
        whereArgs: [
          entry['tbl'],
          entry['local_id'],
          entry['rev'],
          entry['known'],
        ],
      );
      if (cleared == 1 && answer != null && answerId == id) {
        await _write(txn, table, answer, entry['local_id'], exists: true);
      }
    });
  }

  /// Replaces a rejected local change by the server's version.
  Future<void> _takeServerRow(_Json table, _Json entry) async {
    final id = _remoteId(entry);
    final response = await _send('GET', _url(table, id: id));
    final json = _answer(table, response.json);
    if (!response.ok || json == null) {
      await _fail(entry, response.ok ? 'Not a JSON object.' : response.problem);
      return;
    }
    await _applying((txn) async {
      await _applyItem(txn, table, {...json, table['idField']! as String: id});
    });
  }

  /// The row as JSON, or null if it can't be sent now.
  Future<_Json?> _body(_Json table, _Json entry) async {
    final rows = (await _db.query(
      'SELECT * FROM ${_name(table)} WHERE ${_key(table)} = ?',
      [entry['local_id']],
    )).toMapList();
    if (rows.isEmpty) {
      await _db.delete(
        rowsTable,
        where: 'tbl = ? AND local_id = ? AND rev = ?',
        whereArgs: [entry['tbl'], entry['local_id'], entry['rev']],
      );
      return null;
    }
    final _Json row;
    try {
      row = (await _db.decryptRows(rows, _encryptedColumns(table))).single;
    } on StateError catch (error) {
      await _fail(entry, error.message);
      return null;
    }
    final body = <String, Object?>{
      if (!_is(table, 'serverIds'))
        table['idField']! as String: entry['local_id'],
    };
    for (final column in _columns(table)) {
      var value = row[column['name']];
      if (value != null && column['parent'] != null) {
        final parent = (await _db.query(
          'SELECT remote_id FROM $rowsTable WHERE tbl = ? AND local_id = ?',
          [column['parent'], value],
        )).rows;
        value = parent.isEmpty ? null : parent.single.single;
        if (value == null) return null;
      }
      final field = column['field']! as String;
      try {
        body[field] = _toJson(value, column['type']);
      } catch (_) {
        // Errors are stored unencrypted and can contain the value.
        if (column['encrypted'] == null) rethrow;
        await _fail(entry, "'$field' cannot be converted to JSON.");
        return null;
      }
    }
    return body;
  }

  Future<void> _fail(_Json entry, String problem) => _db.execute(
    'UPDATE $rowsTable SET error = ? '
    'WHERE tbl = ? AND local_id = ? AND rev = ?',
    [problem, entry['tbl'], entry['local_id'], entry['rev']],
  );

  // Fetching.

  /// Fetches [table] and returns the problem if its answer can't be used.
  Future<String?> _tryPull(_Json table) async {
    try {
      await _pull(table);
      return null;
    } on SyncStopped {
      rethrow;
    } catch (error) {
      final text = error is FormatException ? error.message : '$error';
      return '${table['name']}: $text';
    }
  }

  Future<void> _pull(_Json table) async {
    final name = table['name']! as String;
    final paging = table['paging'] as _Json?;
    final since = table['since'] as _Json?;
    final start = since == null ? null : await _meta('since:$name');
    var newest = start;
    final seen = <String>{};
    var position = paging == null ? 0 : _int(paging, 'first');
    String? cursor;
    Uri? next;
    while (true) {
      final uri =
          next ??
          _url(
            table,
            query: {
              for (final MapEntry(:key, :value)
                  in (table['query']! as Map<String, Object?>).entries)
                key: '$value',
              if (start != null) since!['param']! as String: '$start',
              if (paging != null) ...{
                paging['sizeParam']! as String: '${paging['size']}',
                if (paging['kind'] != 'cursor')
                  paging['param']! as String: '$position'
                else
                  paging['param']! as String: ?cursor,
              },
            },
          );
      final response = await _send('GET', uri);
      if (!response.ok) throw FormatException(response.problem);
      final json = response.json;
      final field = table['itemsField'];
      final items = switch (json) {
        _ when field == null => json,
        final _Json map => map[field],
        _ => null,
      };
      if (items is! List<Object?>) {
        throw FormatException(
          field == null
              ? 'The answer is not a list. Set itemsField if it is inside one.'
              : "The answer has no list '$field'.",
        );
      }
      await _applying((txn) async {
        for (final item in items) {
          if (item is! _Json) throw const FormatException('Not a JSON object.');
          seen.add('${await _applyItem(txn, table, item)}');
          if (since != null) newest = _later(newest, item[since['field']]);
        }
      });

      if (paging == null) break;
      if (paging['kind'] == 'cursor') {
        final value = (json is _Json) ? json[paging['nextField']] : null;
        if (value == null || value == '' || value == false) break;
        if ('$value' == cursor) {
          throw const FormatException('The next page is the same page.');
        }
        cursor = '$value';
        next = cursor.startsWith('http') ? _sameServer(cursor) : null;
      } else {
        if (items.length < _int(paging, 'size')) break;
        position += paging['kind'] == 'page' ? 1 : items.length;
      }
    }
    if (_is(table, 'deleteMissing')) await _deleteUnseen(table, seen);
    if (newest != null) await _setMeta('since:$name', newest);
    await _setMeta('pulled:$name', 1);
  }

  Uri _sameServer(String url) {
    final uri = Uri.parse(url);
    // The next request carries the access token.
    if (uri.origin != Uri.parse(_plan['baseUrl']! as String).origin) {
      throw const FormatException('The next page is on another server.');
    }
    return uri;
  }

  static Object? _later(Object? a, Object? b) {
    if (b is! String && b is! num) return a;
    if (a == null) return b;
    if (a is num && b is num) return b > a ? b : a;
    return '$b'.compareTo('$a') > 0 ? b : a;
  }

  /// Merges one server row and returns its id.
  Future<Object> _applyItem(
    SharedSqliteTransaction txn,
    _Json table,
    _Json item,
  ) async {
    final id = item[table['idField']];
    if (!_isId(id)) {
      throw FormatException("A row has no usable '${table['idField']}'.");
    }
    final entry = (await txn.query(
      'SELECT * FROM $rowsTable WHERE tbl = ? AND '
      '${_is(table, 'serverIds') ? 'remote_id' : 'local_id'} = ?',
      [table['name'], id],
    )).toMapList().firstOrNull;
    if (entry != null && entry['dirty'] != 0 && !_is(_plan, 'keepServer')) {
      await txn.execute(
        'UPDATE $rowsTable SET known = 1, remote_id = ? '
        'WHERE tbl = ? AND local_id = ?',
        [id, table['name'], entry['local_id']],
      );
      return id!;
    }

    final deleted = table['deletedField'] == null
        ? null
        : item[table['deletedField']];
    var localId = entry?['local_id'] ?? (_is(table, 'serverIds') ? null : id);
    if (deleted != null && deleted != false && deleted != 0) {
      if (localId != null) {
        await _deleteRow(txn, table, localId);
        await _forget(txn, table, localId);
      }
      return id!;
    }

    final exists =
        localId != null &&
        (await txn.query(
          'SELECT 1 FROM ${_name(table)} WHERE ${_key(table)} = ?',
          [localId],
        )).rows.isNotEmpty;
    localId = await _write(txn, table, item, localId, exists: exists);
    final known = await txn.update(
      rowsTable,
      {'known': 1, 'remote_id': id, 'dirty': 0, 'seq': null, 'error': null},
      where: 'tbl = ? AND local_id = ?',
      whereArgs: [table['name'], localId],
    );
    if (known == 0) {
      await txn.execute(
        'INSERT INTO $rowsTable (tbl, local_id, remote_id, known, change_id) '
        'VALUES (?, ?, ?, 1, lower(hex(randomblob(16))))',
        [table['name'], localId, id],
      );
    }
    return id!;
  }

  /// Writes the fields present in [item] and returns the local id.
  Future<Object> _write(
    SharedSqliteTransaction txn,
    _Json table,
    _Json item,
    Object? localId, {
    required bool exists,
  }) async {
    var values = <String, Object?>{};
    for (final column in _columns(table)) {
      final field = column['field']! as String;
      if (!item.containsKey(field)) continue;
      Object? value;
      try {
        value = _fromJson(item[field], column['type']);
      } catch (_) {
        // Errors are stored unencrypted and can contain the value.
        if (column['encrypted'] == null) rethrow;
        throw FormatException("'$field' has a value that cannot be used.");
      }
      if (value != null && column['parent'] != null) {
        final parent = (await txn.query(
          'SELECT local_id FROM $rowsTable WHERE tbl = ? AND remote_id = ?',
          [column['parent'], value],
        )).rows;
        if (parent.isEmpty) {
          throw FormatException("'$field' refers to an unknown row: $value.");
        }
        value = parent.first.single;
      }
      values[column['name']! as String] = _asType(value, column['encrypted']);
    }
    values = await _db.encryptRow(values, _encryptedColumns(table));
    if (exists) {
      if (values.isNotEmpty) {
        await txn.update(
          table['name']! as String,
          values,
          where: '${_key(table)} = ?',
          whereArgs: [localId],
        );
      }
      return localId!;
    }
    final rowId = await txn.insert(table['name']! as String, {
      ...values,
      // With server ids, a null INTEGER PRIMARY KEY gets the next free id.
      table['key']! as String: localId,
    });
    return localId ?? rowId;
  }

  /// Deletes unchanged rows the server didn't list.
  Future<void> _deleteUnseen(_Json table, Set<String> seen) =>
      _applying((txn) async {
        final rows = (await txn.query(
          'SELECT local_id, remote_id FROM $rowsTable '
          'WHERE tbl = ? AND known = 1 AND dirty = 0',
          [table['name']],
        )).rows;
        for (final [localId, remoteId] in rows) {
          if (seen.contains('${remoteId ?? localId}')) continue;
          await _deleteRow(txn, table, localId);
          await _forget(txn, table, localId);
        }
      });

  Future<void> _deleteRow(
    SharedSqliteTransaction txn,
    _Json table,
    Object? localId,
  ) => txn.delete(
    table['name']! as String,
    where: '${_key(table)} = ?',
    whereArgs: [localId],
  );

  Future<void> _forget(
    SharedSqliteTransaction txn,
    _Json table,
    Object? localId,
  ) => txn.delete(
    rowsTable,
    where: 'tbl = ? AND local_id = ?',
    whereArgs: [table['name'], localId],
  );

  /// Runs [action] in one transaction whose changes are not sent back.
  Future<void> _applying(
    Future<void> Function(SharedSqliteTransaction txn) action,
  ) => _db.transaction((txn) async {
    // Lets a page contain a child before its parent.
    await txn.execute('PRAGMA defer_foreign_keys = ON');
    await txn.insert(metaTable, {'key': 'applying', 'value': 1});
    await action(txn);
    await txn.delete(metaTable, where: "key = 'applying'");
  });

  // Values.

  static Object? _toJson(Object? value, Object? type) =>
      switch ((type, value)) {
        (_, null) => null,
        ('bool', final num number) => number != 0,
        ('date', final num millis) => DateTime.fromMillisecondsSinceEpoch(
          millis.toInt(),
          isUtc: true,
        ).toIso8601String(),
        ('json', final String text) => jsonDecode(text),
        (_, final Uint8List bytes) => base64Encode(bytes),
        _ => value,
      };

  static Object? _fromJson(Object? value, Object? type) =>
      switch ((type, value)) {
        (_, null) => null,
        ('json', _) => jsonEncode(value),
        ('blob', final String text) => base64Decode(text),
        ('date', final String text) => _date(text).millisecondsSinceEpoch,
        (_, final bool flag) => flag ? 1 : 0,
        (_, List<Object?>() || Map<String, Object?>()) => jsonEncode(value),
        _ => value,
      };

  /// Converts a value for an encrypted column of [type], as SQLite would for a
  /// normal one.
  static Object? _asType(Object? value, Object? type) =>
      switch ((type, value)) {
        ('REAL', final num number) => number.toDouble(),
        ('INTEGER', final double number) when number == number.truncate() =>
          number.toInt(),
        ('TEXT', final num number) => '$number',
        _ => value,
      };

  static DateTime _date(String text) {
    // A time without a zone is UTC, not the time of this device.
    final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$', caseSensitive: false);
    final isDate = text.length == 10;
    return DateTime.parse(
      hasZone.hasMatch(text) && !isDate
          ? text
          : isDate
          ? '${text}T00:00:00Z'
          : '${text}Z',
    );
  }

  static bool _is(_Json map, String key) => map[key]! as bool;
  static int _int(_Json map, String key) => (map[key]! as num).toInt();
  static String _name(_Json table) => quote(table['name']! as String);
  static String _key(_Json table) => quote(table['key']! as String);

  /// Addresses with an empty, `.` or `..` part lead to another resource, and
  /// encoding does not prevent that.
  static bool _isId(Object? id) =>
      id is num || id is String && !const {'', '.', '..'}.contains(id);

  bool _hasUsableId(_Json table, _Json entry) =>
      entry['remote_id'] == null && _is(table, 'serverIds') ||
      _isId(_remoteId(entry));

  static Object _remoteId(_Json entry) =>
      entry['remote_id'] ?? entry['local_id']!;
  static Set<String> _encryptedColumns(_Json table) => {
    for (final column in _columns(table))
      if (column['encrypted'] != null) column['name']! as String,
  };
  static Iterable<_Json> _columns(_Json table) =>
      (table['columns']! as List<Object?>).cast<_Json>();

  Future<Object?> _meta(String key) async => (await _db.query(
    'SELECT value FROM $metaTable WHERE key = ?',
    [key],
  )).rows.firstOrNull?.single;

  Future<void> _setMeta(String key, Object? value) =>
      _db.transaction((txn) async {
        await txn.delete(metaTable, where: 'key = ?', whereArgs: [key]);
        if (value != null) {
          await txn.insert(metaTable, {'key': key, 'value': value});
        }
      });

  // HTTP.

  Uri _url(_Json table, {Object? id, Map<String, String> query = const {}}) {
    final path = '${_plan['baseUrl']}/${table['path']}';
    final uri = Uri.parse(
      id == null ? path : '$path/${Uri.encodeComponent('$id')}',
    );
    return query.isEmpty
        ? uri
        : uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<_Response> _send(
    String method,
    Uri uri, {
    Object? body,
    String? key,
  }) async {
    var response = await _request(method, uri, body, key);
    if (response.status == 401 && await _refresh()) {
      response = await _request(method, uri, body, key);
    }
    switch (response.status) {
      case 401:
        throw const SyncStopped('The server rejected the login.', retry: false);
      case 408 || 425 || 429 || >= 500:
        throw SyncStopped(response.problem, retryAfter: response.retryAfter);
      // A redirect could send the access token to another server.
      case >= 300 && < 400:
        throw SyncStopped(response.problem, retry: false);
    }
    return response;
  }

  Future<_Response> _request(
    String method,
    Uri uri,
    Object? body,
    String? key,
  ) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({
        'accept': 'application/json',
        for (final MapEntry(:key, :value)
            in (_plan['headers']! as Map<String, Object?>).entries)
          key.toLowerCase(): '$value',
        if (_auth case final auth?) 'authorization': 'Bearer ${auth['access']}',
        'idempotency-key': ?key,
      });
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    return _perform(request);
  }

  Future<_Response> _perform(http.Request request) async {
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(Duration(milliseconds: _int(_plan, 'timeoutMs')));
      return _Response(
        response.statusCode,
        response.headers['retry-after'],
        response.bodyBytes,
      );
    } on TimeoutException {
      throw const SyncStopped('The server took too long to answer.');
    } on http.ClientException catch (error) {
      throw SyncStopped('No connection: ${error.message}');
    }
  }

  /// Gets a new access token and returns whether that worked.
  Future<bool> _refresh() async {
    final auth = _auth;
    if (auth?['refresh'] == null || auth?['url'] == null) return false;
    final request = http.Request('POST', Uri.parse(auth!['url']! as String))
      ..followRedirects = false
      ..headers['content-type'] = 'application/json'
      ..headers['accept'] = 'application/json'
      ..bodyBytes = utf8.encode(
        jsonEncode({
          ...auth['body']! as Map<String, Object?>,
          auth['refreshField']! as String: auth['refresh'],
        }),
      );
    final response = await _perform(request);
    if (response.status == 429 || response.status >= 500) {
      throw SyncStopped(response.problem, retryAfter: response.retryAfter);
    }
    final json = response.ok ? response.json : null;
    if (json is! _Json || json[auth['accessField']] is! String) return false;
    auth['access'] = json[auth['accessField']];
    if (json[auth['newRefreshField']] case final String token) {
      auth['refresh'] = token;
    }
    return true;
  }
}

final class _Response {
  _Response(this.status, this._retryAfter, this._body);

  final int status;
  final String? _retryAfter;
  final Uint8List _body;

  bool get ok => status >= 200 && status < 300;
  bool get isConflict => status == 409 || status == 412;

  Duration? get retryAfter => switch (int.tryParse(_retryAfter ?? '')) {
    final seconds? => Duration(seconds: seconds.clamp(0, 3600)),
    null => null,
  };

  /// The decoded body, or null if it isn't JSON.
  late final Object? json = () {
    try {
      return jsonDecode(utf8.decode(_body));
    } on FormatException {
      return null;
    }
  }();

  String get problem {
    final text = utf8.decode(_body, allowMalformed: true).trim();
    final detail = text.substring(0, min(text.length, 200));
    return detail.isEmpty ? 'HTTP $status' : 'HTTP $status: $detail';
  }
}
