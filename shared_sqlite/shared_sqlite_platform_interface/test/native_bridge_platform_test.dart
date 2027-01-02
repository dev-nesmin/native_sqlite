import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite_platform_interface/native_bridge.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

const _codec = StandardMessageCodec();

/// Answers through the real codec, as the Kotlin and Swift bridges do.
class _FakeBridge extends NativeBridgePlatform {
  final List<(String, List<Object?>)> calls = [];
  Object? Function(String method) answer = (_) => [true, null];
  bool holdReplies = false;
  final List<void Function()> held = [];

  void announceChange(Uint8List change) =>
      onReply(NativeBridgePlatform.changeEvent, change);

  void _record(String method, int id, List<Object?> arguments) {
    calls.add((
      method,
      [
        for (final argument in arguments)
          argument is Uint8List
              ? _codec.decodeMessage(ByteData.sublistView(argument))
              : argument,
      ],
    ));
    final data = _codec.encodeMessage(answer(method))!;
    void reply() => onReply(id, Uint8List.sublistView(data));
    holdReplies ? held.add(reply) : reply();
  }

  @override
  void sendOpenDatabase(int id, String name, Uint8List config) =>
      _record('openDatabase', id, [name, config]);

  @override
  void sendCloseDatabase(int id, String name) =>
      _record('closeDatabase', id, [name]);

  @override
  void sendExecute(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _record('execute', id, [name, sql, arguments, transactionId]);

  @override
  void sendExecuteInsert(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _record('executeInsert', id, [name, sql, arguments, transactionId]);

  @override
  void sendQuery(
    int id,
    String name,
    String sql,
    Uint8List? arguments,
    String? transactionId,
  ) => _record('query', id, [name, sql, arguments, transactionId]);

  @override
  void sendInsert(
    int id,
    String name,
    String table,
    Uint8List values,
    String? transactionId,
  ) => _record('insert', id, [name, table, values, transactionId]);

  @override
  void sendUpdate(
    int id,
    String name,
    String table,
    Uint8List values,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  ) => _record('update', id, [
    name,
    table,
    values,
    where,
    whereArgs,
    transactionId,
  ]);

  @override
  void sendDelete(
    int id,
    String name,
    String table,
    String? where,
    Uint8List? whereArgs,
    String? transactionId,
  ) => _record('delete', id, [name, table, where, whereArgs, transactionId]);

  @override
  void sendBeginTransaction(int id, String name, String transactionId) =>
      _record('beginTransaction', id, [name, transactionId]);

  @override
  void sendEndTransaction(
    int id,
    String name,
    String transactionId, {
    required bool commit,
  }) => _record('endTransaction', id, [name, transactionId, commit]);

  @override
  void sendBatch(
    int id,
    String name,
    Uint8List operations,
    String? transactionId,
  ) => _record('batch', id, [name, operations, transactionId]);

  @override
  void sendExportDatabase(int id, String name) =>
      _record('exportDatabase', id, [name]);

  @override
  void sendEncryptValues(int id, String name, Uint8List values) =>
      _record('encryptValues', id, [name, values]);

  @override
  void sendDecryptValues(int id, String name, Uint8List values) =>
      _record('decryptValues', id, [name, values]);

  @override
  void sendGetDatabasePath(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _record('getDatabasePath', id, [name, directory, iosAppGroup]);

  @override
  void sendDatabaseExists(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _record('databaseExists', id, [name, directory, iosAppGroup]);

  @override
  void sendImportDatabase(
    int id,
    String name,
    Uint8List bytes,
    String? directory,
    String? iosAppGroup, {
    required bool overwrite,
  }) => _record('importDatabase', id, [
    name,
    // Database files cross as raw bytes, not as a codec message.
    bytes.toList(),
    directory,
    iosAppGroup,
    overwrite,
  ]);

  @override
  void sendDeleteDatabase(
    int id,
    String name,
    String? directory,
    String? iosAppGroup,
  ) => _record('deleteDatabase', id, [name, directory, iosAppGroup]);
}

void main() {
  late _FakeBridge bridge;

  setUp(() => bridge = _FakeBridge());

  test('change events reach externalChanges', () async {
    final bridge = _FakeBridge();
    final change = bridge.externalChanges.first;
    final data = _codec.encodeMessage([
      'app',
      ['users', 'orders'],
    ])!;
    bridge.announceChange(Uint8List.sublistView(data));
    final (:databaseName, :tables) = await change;
    expect(databaseName, 'app');
    expect(tables, {'users', 'orders'});
  });

  test('sends every operation and decodes its result', () async {
    bridge.answer = (method) => [
      true,
      switch (method) {
        'openDatabase' || 'getDatabasePath' => '/data/app.db',
        'execute' => 2,
        'executeInsert' => 7,
        'query' => {
          'columns': ['id'],
          'rows': [
            [1],
          ],
        },
        'insert' => 8,
        'update' => 3,
        'delete' => 4,
        'batch' => [1],
        'databaseExists' => true,
        _ => null,
      },
    ];
    final config = DatabaseConfig(
      name: 'app',
      version: 2,
      onCreate: const ['CREATE TABLE t (id)'],
      migrations: const {
        2: ['ALTER TABLE t ADD COLUMN name TEXT'],
      },
      directory: '/data',
    );

    expect(await bridge.openDatabase(config), '/data/app.db');
    expect(await bridge.execute('app', 'DELETE FROM t', [1]), 2);
    expect(await bridge.executeInsert('app', 'INSERT', null), 7);
    expect((await bridge.query('app', 'SELECT id', const [])).rows, [
      [1],
    ]);
    expect(await bridge.insert('app', 't', const {'id': 1}), 8);
    expect(
      await bridge.update(
        'app',
        't',
        const {'id': 2},
        where: 'id = ?',
        whereArgs: const [1],
      ),
      3,
    );
    expect(await bridge.delete('app', 't', where: 'id = 2'), 4);
    await bridge.beginTransaction('app', 'tx');
    await bridge.endTransaction('app', 'tx', commit: true);
    const operation = {'type': 'execute', 'sql': 'DELETE', 'arguments': null};
    expect(await bridge.executeBatch('app', const [operation]), [1]);
    expect(await bridge.getDatabasePath('app'), '/data/app.db');
    expect(await bridge.databaseExists('app'), isTrue);
    await bridge.importDatabase(
      'app',
      Uint8List.fromList([1, 2, 3]),
      overwrite: true,
    );
    await bridge.closeDatabase('app');
    await bridge.deleteDatabase('app', directory: '/data');

    expect(bridge.calls.map((call) => call.$2), [
      ['app', config.toMap()],
      [
        'app',
        'DELETE FROM t',
        [1],
        null,
      ],
      ['app', 'INSERT', null, null],
      ['app', 'SELECT id', isEmpty, null],
      [
        'app',
        't',
        {'id': 1},
        null,
      ],
      [
        'app',
        't',
        {'id': 2},
        'id = ?',
        [1],
        null,
      ],
      ['app', 't', 'id = 2', null, null],
      ['app', 'tx'],
      ['app', 'tx', true],
      [
        'app',
        [operation],
        null,
      ],
      ['app', null, null],
      ['app', null, null],
      [
        'app',
        [1, 2, 3],
        null,
        null,
        true,
      ],
      ['app'],
      ['app', '/data', null],
    ]);
  });

  test('transaction operations carry the transaction id', () async {
    bridge.answer = (method) => [
      true,
      method == 'query' ? {'columns': <String>[], 'rows': <Object?>[]} : 1,
    ];
    await bridge.transactionExecute('app', 'tx', 'DELETE FROM t', null);
    await bridge.transactionQuery('app', 'tx', 'SELECT 1', null);
    await bridge.transactionInsert('app', 'tx', 't', const {'id': 1});
    await bridge.transactionUpdate('app', 'tx', 't', const {'id': 1});
    await bridge.transactionDelete('app', 'tx', 't');
    expect(bridge.calls.map((call) => call.$2.last), everyElement('tx'));
  });

  test('matches out-of-order replies to their calls', () async {
    bridge.holdReplies = true;
    var next = 0;
    bridge.answer = (_) => [true, next++];
    final first = bridge.execute('a', 'first', null);
    final second = bridge.execute('b', 'second', null);
    for (final reply in bridge.held.reversed) {
      reply();
    }
    expect(await first, 0);
    expect(await second, 1);
  });

  test('reports SQLite failures with their codes', () async {
    bridge.answer = (_) => [
      false,
      'UNIQUE constraint failed: t.id',
      19,
      2067,
      'INSERT INTO t VALUES (?)',
    ];
    await expectLater(
      bridge.executeInsert('app', 'INSERT INTO t VALUES (?)', const [1]),
      throwsA(
        isA<SharedSqliteException>()
            .having((error) => error.resultCode, 'resultCode', 19)
            .having((error) => error.isUniqueViolation, 'unique', isTrue)
            .having((error) => error.sql, 'sql', 'INSERT INTO t VALUES (?)'),
      ),
    );
  });

  test('reports other native failures as platform exceptions', () async {
    bridge.answer = (_) => [
      false,
      'Database app is not open',
      null,
      null,
      null,
    ];
    await expectLater(
      bridge.execute('app', 'DELETE FROM t', null),
      throwsA(
        isA<PlatformException>()
            .having((error) => error.code, 'code', 'SHARED_SQLITE_ERROR')
            .having((e) => e.message, 'message', 'Database app is not open'),
      ),
    );
  });

  test('restores embedded NUL text in query, transaction, and batch', () async {
    const text = 'before\u0000after';
    final encoded = {
      'columns': ['text_value'],
      'rows': [
        [null],
      ],
      'nulTexts': [
        [0, 0, Uint8List.fromList(text.codeUnits)],
      ],
    };
    bridge.answer = (method) => [
      true,
      method == 'batch' ? [encoded] : encoded,
    ];

    final query = await bridge.query('app', 'SELECT', null);
    expect(query.rows.single.single, text);
    final inTransaction = await bridge.transactionQuery(
      'app',
      'tx',
      'SELECT',
      null,
    );
    expect(inTransaction.rows.single.single, text);
    final batch = await bridge.executeBatch('app', const [
      {'type': 'query', 'sql': 'SELECT'},
    ]);
    final batched = QueryResult.fromMap(batch.single! as Map<String, dynamic>);
    expect(batched.rows.single.single, text);
  });
}
