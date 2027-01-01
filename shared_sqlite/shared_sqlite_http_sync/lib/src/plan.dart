import 'package:shared_sqlite/shared_sqlite.dart';

import 'config.dart';

/// Rows known to the sync: the server id of each and whether it has changes.
///
/// `dirty` is 0 for unchanged, 1 for new or changed and 2 for deleted. `known`
/// means the server has the row. `sent_rev` is the revision of the first
/// attempt to create it, so an answer that got lost can't lead to a duplicate.
const rowsTable = '_http_sync_rows';

/// Progress and status values by name.
const metaTable = '_http_sync_meta';

const _triggerPrefix = '_http_sync_trigger_';

/// Prepares the database for [config] and returns the plan that every engine,
/// in Dart, Kotlin and Swift, works from.
Future<Map<String, Object?>> install(
  SharedSqliteDatabase database,
  HttpSyncConfig config,
) async {
  if (database.config.readOnly) {
    throw ArgumentError('A read-only database cannot be synced.');
  }
  _checkUrl(config.baseUrl, config);
  if (config.auth?.refreshUrl case final url?) _checkUrl(url, config);
  if (config.tables.isEmpty) throw ArgumentError('No tables to sync.');
  if (config.minPending < 1) {
    throw ArgumentError.value(config.minPending, 'minPending');
  }
  final names = {for (final table in config.tables) table.name.toLowerCase()};
  if (names.length != config.tables.length) {
    throw ArgumentError('Each table can only be listed once.');
  }

  return database.transaction((txn) async {
    final tables = [
      for (final table in config.tables) await _table(txn, table, config),
    ];
    await txn.execute('''
      CREATE TABLE IF NOT EXISTS $rowsTable (
        tbl TEXT NOT NULL,
        local_id NOT NULL,
        remote_id,
        known INTEGER NOT NULL DEFAULT 0,
        sent_rev INTEGER NOT NULL DEFAULT 0,
        dirty INTEGER NOT NULL DEFAULT 0,
        seq INTEGER,
        rev INTEGER NOT NULL DEFAULT 1,
        change_id TEXT NOT NULL,
        error TEXT,
        PRIMARY KEY (tbl, local_id)
      )''');
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS _http_sync_remote '
      'ON $rowsTable (tbl, remote_id)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS _http_sync_order ON $rowsTable (seq)',
    );
    await txn.execute(
      'CREATE TABLE IF NOT EXISTS $metaTable '
      '(key TEXT PRIMARY KEY, value)',
    );
    await txn.execute(
      "DELETE FROM $metaTable WHERE key IN ('applying', 'running')",
    );
    await dropTriggers(txn);
    for (final (index, table) in config.tables.indexed) {
      await _track(txn, table, tables[index], '$_triggerPrefix$index');
    }
    return {
      'name': database.name,
      'directory': database.config.directory,
      'iosAppGroup': database.config.iosAppGroup,
      'wal': database.config.enableWAL,
      'foreignKeys': database.config.enableForeignKeys,
      'baseUrl': config.baseUrl.replaceFirst(RegExp(r'/+$'), ''),
      'headers': config.headers,
      'params': config.params,
      'auth': switch (config.auth) {
        null => null,
        final auth => {
          'access': auth.accessToken,
          'refresh': auth.refreshToken,
          'url': auth.refreshUrl,
          'body': auth.refreshBody,
          'refreshField': auth.refreshField,
          'accessField': auth.accessTokenField,
          'newRefreshField': auth.refreshTokenField,
        },
      },
      'keepServer': config.conflict == SyncConflict.keepServer,
      'autoSync': config.autoSync,
      'minPending': config.minPending,
      'intervalSeconds': config.interval?.inSeconds,
      'wifiOnly': config.wifiOnly,
      'timeoutMs': config.timeout.inMilliseconds,
      'tables': tables,
    };
  });
}

/// Removes the change tracking of every table.
Future<void> dropTriggers(SharedSqliteTransaction txn) async {
  final triggers = await txn.query(
    "SELECT name FROM sqlite_master WHERE type = 'trigger' "
    "AND substr(name, 1, ${_triggerPrefix.length}) = '$_triggerPrefix'",
  );
  for (final row in triggers.rows) {
    await txn.execute('DROP TRIGGER ${quote(row.single! as String)}');
  }
}

/// Quotes a table or column name for SQL.
String quote(String identifier) => '"${identifier.replaceAll('"', '""')}"';

void _checkUrl(String url, HttpSyncConfig config) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty || uri.hasQuery || uri.hasFragment) {
    throw ArgumentError.value(url, 'url', 'Not a complete address');
  }
  final isLocal = const {'localhost', '127.0.0.1', '::1'}.contains(uri.host);
  if (uri.isScheme('https') ||
      uri.isScheme('http') && (isLocal || config.allowInsecureHttp)) {
    return;
  }
  throw ArgumentError.value(url, 'url', 'Must use https');
}

Future<Map<String, Object?>> _table(
  SharedSqliteTransaction txn,
  SyncTable table,
  HttpSyncConfig config,
) async {
  Never fail(String problem) =>
      throw ArgumentError("Table '${table.name}': $problem");

  final info = (await txn.query('PRAGMA table_info(${quote(table.name)})'))
      .toMapList();
  if (info.isEmpty) fail('it does not exist.');
  final keys = [
    for (final column in info)
      if ((column['pk']! as num) > 0) column,
  ];
  if (keys.length != 1) fail('it needs a primary key of one column.');
  final key = keys.single['name']! as String;
  final keyType = (keys.single['type'] as String? ?? '').toUpperCase();
  if (table.ids == SyncIds.server && keyType != 'INTEGER') {
    fail('SyncIds.server needs an INTEGER PRIMARY KEY.');
  }
  if (table.deleteAfterUpload && table.direction != SyncDirection.push) {
    fail('deleteAfterUpload needs SyncDirection.push.');
  }
  if (table.deleteMissing && table.since != null) {
    fail('deleteMissing cannot be combined with since.');
  }
  if (table.batchSize < 1) fail('batchSize must be at least 1.');
  if ((table.paging?.size ?? 1) < 1) fail('the page size must be at least 1.');
  const methods = {'POST', 'PUT', 'PATCH'};
  if (!methods.contains(table.createMethod) ||
      !methods.contains(table.updateMethod)) {
    fail('createMethod and updateMethod must be POST, PUT or PATCH.');
  }
  if (table.rootProperty?.isEmpty ?? false) fail('rootProperty is empty.');
  final columnNames = {for (final column in info) column['name']! as String};
  for (final name in table.columns.keys) {
    if (!columnNames.contains(name)) fail("it has no column '$name'.");
    if (name == key) fail("use idField to rename the primary key '$name'.");
  }
  final modelTypes = {
    for (final MapEntry(key: name, value: type) in table.types.entries)
      name:
          SyncType.values.asNameMap()[type] ??
          fail("unknown type '$type'. Update shared_sqlite_http_sync."),
  };

  final serverTables = {
    for (final other in config.tables)
      if (other.ids == SyncIds.server) other.name.toLowerCase(): other.name,
  };
  final references = {
    for (final row in (await txn.query(
      'PRAGMA foreign_key_list(${quote(table.name)})',
    )).toMapList())
      row['from']! as String:
          ?serverTables[(row['table']! as String).toLowerCase()],
  };
  return {
    'name': table.name,
    'path': (table.path ?? table.name).replaceAll(RegExp(r'^/+|/+$'), ''),
    'key': key,
    'idField': table.idField,
    'serverIds': table.ids == SyncIds.server,
    'push': table.direction.sends,
    'pull': table.direction.fetches,
    'createMethod': table.createMethod,
    'updateMethod': table.updateMethod,
    'rootProperty': table.rootProperty,
    'batch': table.batchSize,
    'deleteAfterUpload': table.deleteAfterUpload,
    'itemsField': table.itemsField,
    'query': table.query,
    'paging': switch (table.paging) {
      null => null,
      final paging => {
        'kind': paging.kind,
        'param': paging.param,
        'sizeParam': paging.sizeParam,
        'size': paging.size,
        'first': paging.first,
        'nextField': paging.nextField,
      },
    },
    'since': switch (table.since) {
      null => null,
      final since => {'param': since.param, 'field': since.field},
    },
    'deletedField': table.deletedField,
    'deleteMissing': table.deleteMissing,
    'columns': [
      for (final column in info)
        if (column['name'] != key &&
            !(table.columns[column['name']]?.isLocal ?? false))
          {
            'name': column['name'],
            'field': table.columns[column['name']]?.field ?? column['name'],
            'type': _type(switch (table.columns[column['name']]?.type) {
              null ||
              SyncType.auto => modelTypes[column['name']] ?? SyncType.auto,
              final type => type,
            }, column['type'] as String? ?? ''),
            'parent': references[column['name']],
            'encrypted': _encryptedType(column['type'] as String? ?? ''),
          },
    ],
  };
}

/// The type of the values in a column declared as `TEXT ENCRYPTED` or similar
/// by shared_sqlite_generator, or null for other columns.
String? _encryptedType(String declared) {
  const suffix = ' ENCRYPTED';
  final type = declared.toUpperCase();
  return type.endsWith(suffix)
      ? type.substring(0, type.length - suffix.length)
      : null;
}

String _type(SyncType type, String declared) => switch (type) {
  SyncType.boolean => 'bool',
  SyncType.dateTime => 'date',
  SyncType.json => 'json',
  SyncType.stored => _valueType(declared) == 'BLOB' ? 'blob' : 'any',
  SyncType.auto => switch (_valueType(declared)) {
    'BLOB' => 'blob',
    'BOOLEAN' || 'BOOL' => 'bool',
    _ => 'any',
  },
};

String _valueType(String declared) =>
    _encryptedType(declared) ?? declared.toUpperCase();

const _nextSeq = '(SELECT COALESCE(MAX(seq), 0) + 1 FROM $rowsTable)';
const _newId = 'lower(hex(randomblob(16)))';

/// Records every change of [table], whoever makes it, except those the sync
/// itself applies.
Future<void> _track(
  SharedSqliteTransaction txn,
  SyncTable table,
  Map<String, Object?> plan,
  String trigger,
) async {
  final name = quote(table.name);
  final literal = "'${table.name.replaceAll("'", "''")}'";
  final key = quote(plan['key']! as String);

  final installed = 'installed:${table.name}';
  final isNew = (await txn.query('SELECT 1 FROM $metaTable WHERE key = ?', [
    installed,
  ])).rows.isEmpty;
  if (isNew) {
    await txn.insert(metaTable, {'key': installed, 'value': 1});
  }
  if (!table.direction.sends) return;

  // Also finds rows written while a migration had removed the triggers.
  final dirty = !isNew || table.uploadExisting ? 1 : 0;
  await txn.execute(
    'INSERT INTO $rowsTable (tbl, local_id, dirty, change_id) '
    'SELECT $literal, $key, $dirty, $_newId FROM $name '
    'WHERE $key NOT IN (SELECT local_id FROM $rowsTable WHERE tbl = $literal)',
  );
  final last =
      (await txn.query('SELECT COALESCE(MAX(seq), 0) FROM $rowsTable'))
              .rows
              .single
              .single!
          as num;
  await txn.execute(
    'UPDATE $rowsTable SET seq = rowid + $last '
    'WHERE seq IS NULL AND dirty > 0',
  );

  // INSERT OR IGNORE would follow the conflict rule of the statement that fired
  // the trigger, so existing rows are handled by the UPDATE and WHERE.
  String changed(String id) =>
      '''
      UPDATE $rowsTable SET dirty = 1, seq = COALESCE(seq, $_nextSeq),
        rev = rev + 1, error = NULL
      WHERE tbl = $literal AND local_id = $id;
      INSERT INTO $rowsTable (tbl, local_id, dirty, seq, change_id)
      SELECT $literal, $id, 1, $_nextSeq, $_newId
      WHERE NOT EXISTS (
        SELECT 1 FROM $rowsTable WHERE tbl = $literal AND local_id = $id
      );''';
  String deleted(String condition) =>
      '''
      DELETE FROM $rowsTable WHERE tbl = $literal AND local_id = OLD.$key
        AND known = 0 AND sent_rev = 0 $condition;
      UPDATE $rowsTable SET dirty = 2, seq = COALESCE(seq, $_nextSeq),
        rev = rev + 1, error = NULL
      WHERE tbl = $literal AND local_id = OLD.$key $condition;''';
  const unlessApplying =
      "WHEN NOT EXISTS (SELECT 1 FROM $metaTable WHERE key = 'applying')";
  final columns = [
    key,
    for (final column in plan['columns']! as List<Object?>)
      quote((column! as Map<String, Object?>)['name']! as String),
  ].join(', ');

  await txn.execute(
    'CREATE TRIGGER ${trigger}_insert AFTER INSERT ON $name $unlessApplying '
    'BEGIN ${changed('NEW.$key')} END',
  );
  await txn.execute(
    'CREATE TRIGGER ${trigger}_update AFTER UPDATE OF $columns ON $name '
    '$unlessApplying BEGIN ${deleted('AND OLD.$key <> NEW.$key')} '
    '${changed('NEW.$key')} END',
  );
  if (!table.deleteAfterUpload) {
    await txn.execute(
      'CREATE TRIGGER ${trigger}_delete AFTER DELETE ON $name $unlessApplying '
      'BEGIN ${deleted('')} END',
    );
  } else {
    // A log entry the app removes itself is dropped, not deleted remotely.
    await txn.execute(
      'CREATE TRIGGER ${trigger}_delete AFTER DELETE ON $name $unlessApplying '
      'BEGIN DELETE FROM $rowsTable '
      'WHERE tbl = $literal AND local_id = OLD.$key; END',
    );
  }
}
