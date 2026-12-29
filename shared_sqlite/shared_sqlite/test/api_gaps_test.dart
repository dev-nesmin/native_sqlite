import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite/shared_sqlite.dart';
import 'package:shared_sqlite/testing.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart'
    show SharedSqlitePlatform;

void main() {
  const name = 'api_gaps_test';
  late SharedSqliteFfi backend;

  setUpAll(() => backend = SharedSqliteTesting.useFfi());

  setUp(() => SharedSqlite.deleteDatabase(name));
  tearDown(() => SharedSqlite.deleteDatabase(name));
  tearDownAll(() => backend.dispose());

  test('existence, open state, configure hook, and closeAll', () async {
    expect(await SharedSqlite.databaseExists(name), isFalse);
    final config = DatabaseConfig(
      name: name,
      busyTimeout: 1234,
      onConfigure: const ['PRAGMA cache_size = 321'],
      onCreate: const [
        'CREATE TABLE items ('
            'id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, value TEXT)',
      ],
    );
    final first = await SharedSqlite.open(config);
    final second = await SharedSqlite.open(config);

    expect(SharedSqlite.isOpen(name), isTrue);
    expect(await SharedSqlite.databaseExists(name), isTrue);
    expect((await first.query('PRAGMA busy_timeout')).rows.single.single, 1234);
    expect((await first.query('PRAGMA cache_size')).rows.single.single, 321);

    await SharedSqlite.closeAll();
    expect(first.isClosed, isTrue);
    expect(second.isClosed, isTrue);
    expect(SharedSqlite.isOpen(name), isFalse);
    expect(await SharedSqlite.databaseExists(name), isTrue);
  });

  test('conflict algorithms and upsert quote identifiers and bind values', () async {
    final database = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        onCreate: const [
          'CREATE TABLE "order" ('
              'id INTEGER PRIMARY KEY, "key" TEXT NOT NULL UNIQUE, value TEXT)',
        ],
      ),
    );
    addTearDown(database.close);

    await database.insert('order', {'id': 1, 'key': 'same', 'value': 'first'});
    await database.insert('order', {
      'id': 2,
      'key': 'same',
      'value': 'ignored',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    expect((await database.query('SELECT count(*) FROM "order"')).rows, [
      [1],
    ]);

    expect(
      await database.upsert(
        'order',
        {'id': 3, 'key': 'same', 'value': 'updated'},
        conflictColumns: ['key'],
      ),
      1,
    );
    expect(
      (await database.query('SELECT id, value FROM "order"')).rows.single,
      [3, 'updated'],
    );

    await database.upsert(
      'order',
      {'id': 4, 'key': 'same', 'value': 'unused'},
      conflictColumns: ['key'],
      updateValues: const {'value': 'custom'},
    );
    expect(
      (await database.query('SELECT value FROM "order"')).rows.single.single,
      'custom',
    );
  });

  test('upsert works on SQLite versions without an upsert clause', () async {
    final platform = _OldSqliteBackend();
    SharedSqlitePlatform.instance = platform;
    final database = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        onCreate: const [
          'CREATE TABLE items (id INTEGER PRIMARY KEY, "key" TEXT UNIQUE, '
              'value TEXT NOT NULL)',
        ],
      ),
    );
    addTearDown(() async {
      await database.close();
      await SharedSqlite.deleteDatabase(name);
      SharedSqlitePlatform.instance = backend;
      platform.dispose();
    });
    Future<int> upsert(
      Map<String, Object?> values, [
      Map<String, Object?>? u,
    ]) => database.upsert(
      'items',
      values,
      conflictColumns: ['key'],
      updateValues: u,
    );
    Future<List<List<Object?>>> rows() async =>
        (await database.query('SELECT "key", value FROM items ORDER BY id'))
            .rows;

    expect(await upsert({'key': 'a', 'value': 'first'}), 1);
    expect(await upsert({'key': 'a', 'value': 'second'}), 1);
    expect(await rows(), [
      ['a', 'second'],
    ]);
    expect(await upsert({'key': 'a', 'value': 'unused'}, const {}), 0);
    expect(await upsert({'key': 'a', 'value': 'x'}, {'value': 'custom'}), 1);
    expect(await upsert({'key': null, 'value': 'none'}), 1);
    expect(await rows(), [
      ['a', 'custom'],
      [null, 'none'],
    ]);
    await expectLater(
      upsert({'key': 'b', 'value': null}),
      throwsA(isA<SharedSqliteException>()),
    );
  });

  test('opens a complete database file from an asset bundle', () async {
    final seeded = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        enableWAL: false,
        onCreate: const [
          'CREATE TABLE seed (id INTEGER PRIMARY KEY, value TEXT NOT NULL)',
          "INSERT INTO seed (value) VALUES ('from asset')",
        ],
      ),
    );
    final path = seeded.path;
    await seeded.close();
    final bytes = await File(path).readAsBytes();
    await SharedSqlite.deleteDatabase(name);

    final imported = await SharedSqlite.openFromAsset(
      DatabaseConfig(name: name, readOnly: true, enableWAL: false),
      'assets/seed.db',
      bundle: _MemoryAssetBundle(bytes),
    );
    addTearDown(imported.close);

    expect(
      (await imported.query('SELECT value FROM seed')).rows.single.single,
      'from asset',
    );
  });

  test('read-only opens query but reject writes and version changes', () async {
    final writable = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        onCreate: const [
          'CREATE TABLE entries (id INTEGER PRIMARY KEY, value TEXT)',
          "INSERT INTO entries (value) VALUES ('kept')",
        ],
      ),
    );
    await writable.close();

    final readOnly = await SharedSqlite.open(
      DatabaseConfig(name: name, readOnly: true, enableWAL: false),
    );
    expect(
      (await readOnly.query('SELECT value FROM entries')).rows.single.single,
      'kept',
    );
    await expectLater(
      readOnly.execute("INSERT INTO entries (value) VALUES ('blocked')"),
      throwsA(isA<SharedSqliteException>()),
    );
    await readOnly.close();

    await expectLater(
      SharedSqlite.open(
        DatabaseConfig(
          name: name,
          version: 2,
          readOnly: true,
          enableWAL: false,
        ),
      ),
      throwsStateError,
    );
  });

  test('watch refreshes at once for reported external changes', () async {
    final platform = _ReportingBackend();
    SharedSqlitePlatform.instance = platform;
    addTearDown(() async {
      await SharedSqlite.deleteDatabase(name);
      SharedSqlitePlatform.instance = backend;
      platform.dispose();
    });
    final database = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        onCreate: const ['CREATE TABLE items (id INTEGER PRIMARY KEY)'],
      ),
    );
    final results = StreamIterator(
      database.watch('SELECT id FROM items', const [
        'items',
      ], pollInterval: const Duration(hours: 1)),
    );
    addTearDown(results.cancel);
    expect(await results.moveNext(), isTrue);

    await platform.insert(name, 'items', {'id': 1});
    platform.changes
      ..add((databaseName: 'another_database', tables: {'items'}))
      ..add((databaseName: name, tables: {'Items'}));
    expect(
      await results.moveNext().timeout(const Duration(seconds: 5)),
      isTrue,
    );
    expect(results.current.rows, [
      [1],
    ]);
  });

  test('watch refreshes for Dart and native-side writes', () async {
    final database = await SharedSqlite.open(
      DatabaseConfig(
        name: name,
        onCreate: const [
          'CREATE TABLE items (id INTEGER PRIMARY KEY, value TEXT NOT NULL)',
        ],
      ),
    );
    addTearDown(database.close);
    final results = StreamIterator(
      database.watch('SELECT value FROM items ORDER BY id', const [
        'items',
      ], pollInterval: const Duration(milliseconds: 10)),
    );
    addTearDown(results.cancel);

    expect(await results.moveNext(), isTrue);
    expect(results.current.rows, isEmpty);

    final change = database.tableChanges.first;
    await database.insert('items', {'id': 1, 'value': 'dart'});
    expect(await change, {'items'});
    expect(await results.moveNext(), isTrue);
    expect(results.current.rows, [
      ['dart'],
    ]);

    await backend.insert(name, 'items', {'id': 2, 'value': 'native'});
    expect(await results.moveNext(), isTrue);
    expect(results.current.rows, [
      ['dart'],
      ['native'],
    ]);
  });
}

final class _ReportingBackend extends SharedSqliteFfi {
  final changes =
      StreamController<({String databaseName, Set<String> tables})>.broadcast();

  @override
  Stream<({String databaseName, Set<String> tables})> get externalChanges =>
      changes.stream;
}

final class _OldSqliteBackend extends SharedSqliteFfi {
  @override
  Future<int> execute(
    String databaseName,
    String sql,
    List<Object?>? arguments,
  ) {
    if (sql.contains('ON CONFLICT')) {
      throw const SharedSqliteException(
        resultCode: 1,
        extendedResultCode: 1,
        message: 'near "ON": syntax error',
      );
    }
    return super.execute(databaseName, sql, arguments);
  }
}

final class _MemoryAssetBundle extends CachingAssetBundle {
  _MemoryAssetBundle(this.bytes);

  final Uint8List bytes;

  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}
