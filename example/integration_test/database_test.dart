import 'dart:async';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide test;
import 'package:flutter_test/flutter_test.dart' as flutter_test show test;
import 'package:integration_test/common.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_sqlite/shared_sqlite.dart';
import 'package:shared_sqlite_example/generated/database_manager.dart';
import 'package:shared_sqlite_example/main.dart';
import 'package:shared_sqlite_example/models/category.dart' as demo_category;
import 'package:shared_sqlite_example/models/note.dart';
import 'package:shared_sqlite_example/models/order.dart';
import 'package:shared_sqlite_example/models/patient.dart';
import 'package:shared_sqlite_example/models/product.dart';
import 'package:shared_sqlite_example/models/sync_event.dart';
import 'package:shared_sqlite_example/models/user.dart';
import 'package:shared_sqlite_example/services/database_maintenance_service.dart';
import 'package:shared_sqlite_example/services/model_gallery_service.dart';
import 'package:shared_sqlite_example/services/native_demo/native_demo_api.dart';
import 'package:shared_sqlite_example/services/raw_api_demo_service.dart';

/// Runs on a real device/simulator: exercises the platform implementation
/// (Android SQLiteOpenHelper / iOS SharedSqliteManager), not mocks.
/// `flutter drive` only learns about failures of `testWidgets`, so failures of
/// plain tests are added to the results it reads.
void test(String name, FutureOr<void> Function() body, {Object? skip}) =>
    flutter_test.test(name, () async {
      try {
        await body();
      } catch (error, stackTrace) {
        IntegrationTestWidgetsFlutterBinding.instance.results[name] = Failure(
          name,
          '$error\n$stackTrace',
        );
        rethrow;
      }
    }, skip: skip);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final native = NativeDemoApi();

  Future<int> scalar(SharedSqliteDatabase db, String sql) async =>
      (await db.query(sql)).rows.first.first as int;

  group('native-first connection ownership', () {
    test('Dart reuses and does not close the native connection', () async {
      final name = DatabaseManager.defaultDatabaseName;
      await SharedSqlite.deleteDatabase(name).catchError((_) {});

      expect(await native.openDatabase(), name);
      await DatabaseManager.init();
      await DatabaseManager.close();

      final probe = await SharedSqlite.open(
        AutoMigration.createConfig(
          name: name,
          schemaVersion: DatabaseManager.schemaVersion,
          onCreateStatements: DatabaseManager.onCreateStatements,
          migrations: DatabaseManager.migrations,
          ensureSchemaStatements: DatabaseManager.ensureSchemaStatements,
        ),
      );
      expect(await scalar(probe, 'PRAGMA user_version'), greaterThan(0));
      await probe.close();

      await native.closeDatabase();
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
    });
  }, skip: kIsWeb ? 'No native side on the web' : false);

  group('idempotent open', () {
    const name = 'idempotent_open_test';
    final config = DatabaseConfig(
      name: name,
      onCreate: const ['CREATE TABLE values_test (value INTEGER NOT NULL)'],
    );

    setUp(() => SharedSqlite.deleteDatabase(name).catchError((_) {}));
    tearDown(() => SharedSqlite.deleteDatabase(name).catchError((_) {}));

    test('keeps the shared connection until every owner closes', () async {
      final pathBeforeOpen = await SharedSqlite.getDatabasePath(name);
      final first = await SharedSqlite.open(config);
      expect(first.path, pathBeforeOpen);
      await first.execute('INSERT INTO values_test (value) VALUES (42)');
      final second = await SharedSqlite.open(config);

      await first.close();
      expect(await scalar(second, 'SELECT value FROM values_test'), 42);

      await second.close();
      expect(() => second.query('SELECT 1'), throwsStateError);
    });

    test('rejects a different configuration without replacing it', () async {
      final database = await SharedSqlite.open(config);
      await expectLater(
        SharedSqlite.open(
          DatabaseConfig(name: name, version: 2, onCreate: config.onCreate),
        ),
        throwsA(isA<Object>()),
      );
      expect(await scalar(database, 'PRAGMA user_version'), 1);
      await database.close();
    });
  });

  test('raw API and typed errors agree on this platform', () async {
    final results = await const RawApiDemoService().run();
    expect(results, hasLength(16));
    expect(results.every((result) => result.passed), isTrue);
    final errors = {
      for (final result in results) result.operation: result.error,
    };
    expect(errors['UNIQUE']?.extendedResultCode, 2067);
    expect(errors['NOT NULL']?.extendedResultCode, 1299);
    expect(errors['FOREIGN KEY']?.extendedResultCode, 787);
    expect(errors['syntax error']?.resultCode, 1);
  });

  test(
    'background isolate registers the plugin and writes through the handle API',
    () async {
      const name = 'background_isolate_test';
      final token = ServicesBinding.rootIsolateToken!;
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      addTearDown(() => SharedSqlite.deleteDatabase(name).catchError((_) {}));

      await Isolate.run(() async {
        BackgroundIsolateBinaryMessenger.ensureInitialized(token);
        ui.DartPluginRegistrant.ensureInitialized();
        final database = await SharedSqlite.open(
          DatabaseConfig(
            name: name,
            onCreate: const [
              'CREATE TABLE isolate_values (value TEXT NOT NULL)',
            ],
          ),
        );
        await database.insert('isolate_values', {'value': 'from-isolate'});
        await database.close();
      });

      final database = await SharedSqlite.open(
        DatabaseConfig(
          name: name,
          onCreate: const ['CREATE TABLE isolate_values (value TEXT NOT NULL)'],
        ),
      );
      expect(
        (await database.query('SELECT value FROM isolate_values'))
            .rows
            .single
            .single,
        'from-isolate',
      );
      await database.close();
    },
    skip: kIsWeb ? 'Dart web does not support Isolate.run' : false,
  );

  test('the open transaction of an ended isolate is rolled back', () async {
    final config = DatabaseConfig(
      name: 'ended_isolate_test',
      onCreate: const ['CREATE TABLE isolate_values (value TEXT NOT NULL)'],
    );
    await SharedSqlite.deleteDatabase(config.name).catchError((_) {});
    final database = await SharedSqlite.open(config);
    addTearDown(() => SharedSqlite.deleteDatabase(config.name));

    await _abandonTransactionInIsolate(
      ServicesBinding.rootIsolateToken!,
      config,
    );
    await database
        .insert('isolate_values', {'value': 'kept'})
        .timeout(const Duration(seconds: 20));
    expect((await database.query('SELECT value FROM isolate_values')).rows, [
      ['kept'],
    ]);
  }, skip: kIsWeb ? 'No isolates on the web' : false);

  group('background platform work', () {
    const name = 'frame_responsiveness_test';
    late SharedSqliteDatabase database;

    setUp(() async {
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      database = await SharedSqlite.open(DatabaseConfig(name: name));
    });
    tearDown(() async {
      await database.close();
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
    });

    test('Dart frame timers keep running during a long native query', () async {
      final clock = Stopwatch()..start();
      final timerSamples = <Duration>[Duration.zero];
      final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        timerSamples.add(clock.elapsed);
      });
      addTearDown(timer.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final queryClock = Stopwatch()..start();
      final result = await database.query('''
        WITH RECURSIVE counter(value) AS (
          SELECT 0
          UNION ALL
          SELECT value + 1 FROM counter WHERE value < 30000000
        )
        SELECT sum(value) FROM counter
      ''');
      queryClock.stop();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      timer.cancel();

      expect(result.rows.single.single, 450000015000000);
      expect(queryClock.elapsed, greaterThan(const Duration(seconds: 2)));
      final largestTimerGap = <Duration>[
        for (var index = 1; index < timerSamples.length; index++)
          timerSamples[index] - timerSamples[index - 1],
      ].reduce((left, right) => left > right ? left : right);
      expect(timerSamples.length, greaterThan(30));
      expect(
        largestTimerGap,
        lessThan(const Duration(milliseconds: 750)),
        reason: 'The Dart/UI event loop stalled for $largestTimerGap.',
      );
    }, skip: kIsWeb ? 'Web SQLite runs in the Dart isolate' : false);
  });

  group('interactive transactions and batch', () {
    const name = 'transaction_batch_test';
    late SharedSqliteDatabase database;

    setUpAll(() async {
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      database = await SharedSqlite.open(
        DatabaseConfig(
          name: name,
          onCreate: [
            'CREATE TABLE entries ('
                'id INTEGER PRIMARY KEY, value TEXT NOT NULL UNIQUE)',
            'CREATE TABLE parents (id INTEGER PRIMARY KEY)',
            'CREATE TABLE children (id INTEGER PRIMARY KEY, parent_id INTEGER NOT NULL, '
                'FOREIGN KEY (parent_id) REFERENCES parents(id))',
          ],
        ),
      );
    });

    tearDownAll(() async {
      await database.close();
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
    });

    test('commits writes and supports reads with bound arguments', () async {
      final count = await database.transaction((transaction) async {
        await transaction.insert('entries', {'id': 1, 'value': 'first'});
        await transaction.execute(
          'INSERT INTO entries (id, value) VALUES (?, ?)',
          [2, 'second'],
        );
        final result = await transaction.query(
          'SELECT COUNT(*) FROM entries WHERE id >= ?',
          [1],
        );
        return result.rows.single.single as int;
      });

      expect(count, 2);
      expect(await scalar(database, 'SELECT COUNT(*) FROM entries'), 2);
    });

    test('rolls back every write when a later statement fails', () async {
      await expectLater(
        database.transaction<void>((transaction) async {
          await transaction.execute(
            'INSERT INTO entries (id, value) VALUES (?, ?)',
            [3, 'third'],
          );
          await transaction.execute(
            'INSERT INTO entries (id, value) VALUES (?, ?)',
            [4, 'first'],
          );
        }),
        throwsA(anything),
      );

      expect(await scalar(database, 'SELECT COUNT(*) FROM entries'), 2);
    });

    test('execute reports changes and raw inserts report row IDs', () async {
      expect(
        await database.execute(
          'CREATE TABLE execute_results (id INTEGER PRIMARY KEY, value TEXT)',
        ),
        0,
      );
      final rowId = await database.executeInsert(
        'INSERT INTO execute_results (value) VALUES (?)',
        ['created'],
      );
      expect(rowId, greaterThan(0));
      expect(
        await database.execute(
          'UPDATE execute_results SET value = ? WHERE id = ?',
          ['updated', rowId],
        ),
        1,
      );
    });

    test('execute applies statements with RETURNING once', () async {
      final version = (await database.query('SELECT sqlite_version()'))
          .rows
          .single
          .single
          .toString()
          .split('.')
          .map(int.parse)
          .toList();
      if (version[0] == 3 && version[1] < 35) {
        markTestSkipped('RETURNING needs SQLite 3.35, found $version.');
        return;
      }
      await database.execute(
        'CREATE TABLE returning_results (id INTEGER PRIMARY KEY, value BLOB)',
      );
      const sql =
          'INSERT INTO returning_results (value) VALUES (?), (?) RETURNING id';

      expect(await database.execute(sql, ['a', 'b']), 2);
      expect(
        await scalar(database, 'SELECT COUNT(*) FROM returning_results'),
        2,
      );
      await database.transaction((transaction) async {
        expect(await transaction.execute(sql, ['c', 'd']), 2);
      });
      expect(
        await scalar(database, 'SELECT COUNT(*) FROM returning_results'),
        4,
      );

      // More returned data than one Android cursor window (16 MB) holds.
      expect(
        await database.execute(
          'WITH RECURSIVE n(i) AS '
          '(SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 24) '
          'INSERT INTO returning_results (value) '
          'SELECT zeroblob(1000000) FROM n RETURNING value',
        ),
        24,
      );
      expect(
        await scalar(database, 'SELECT COUNT(*) FROM returning_results'),
        28,
      );
      await database.execute('DROP TABLE returning_results');
    });

    test('reports typed SQLite result codes without bound values', () async {
      Future<SharedSqliteException> capture(
        Future<Object?> Function() operation,
      ) async {
        try {
          await operation();
          fail('Expected a SharedSqliteException');
        } on SharedSqliteException catch (error) {
          return error;
        }
      }

      const privateValue = 'must-not-appear-in-errors';
      await database.insert('entries', {'id': 89, 'value': privateValue});
      final unique = await capture(
        () => database.executeInsert(
          'INSERT INTO entries (id, value) VALUES (?, ?)',
          [90, privateValue],
        ),
      );
      expect(unique.resultCode, 19);
      expect(unique.extendedResultCode, 2067);
      expect(unique.isUniqueViolation, isTrue);
      expect(unique.sql, contains('?'));
      expect(unique.toString(), isNot(contains(privateValue)));

      final notNull = await capture(
        () => database.executeInsert(
          'INSERT INTO entries (id, value) VALUES (?, ?)',
          [91, null],
        ),
      );
      expect(notNull.resultCode, 19);
      expect(notNull.extendedResultCode, 1299);
      expect(notNull.isNotNullViolation, isTrue);
      expect(notNull.toString(), isNot(contains(privateValue)));

      final foreignKey = await capture(
        () => database.executeInsert(
          'INSERT INTO children (id, parent_id) VALUES (?, ?)',
          [1, 999],
        ),
      );
      expect(foreignKey.resultCode, 19);
      expect(foreignKey.extendedResultCode, 787);
      expect(foreignKey.isForeignKeyViolation, isTrue);

      final syntax = await capture(
        () => database.execute('INSRT INTO entries (id) VALUES (?)', [92]),
      );
      expect(syntax.resultCode, 1);
      expect(syntax.extendedResultCode, 1);
      expect(syntax.isSyntaxError, isTrue);
    });

    test('executes 10000 parameterized inserts in one batch', () async {
      final batch = database.batch();
      for (var id = 10000; id < 20000; id++) {
        batch.execute('INSERT INTO entries (id, value) VALUES (?, ?)', [
          id,
          'batch-$id',
        ]);
      }

      final results = await batch.commit();

      expect(results, hasLength(10000));
      expect(
        await scalar(
          database,
          'SELECT COUNT(*) FROM entries WHERE id >= 10000',
        ),
        10000,
      );
    });
  });

  group('generated DatabaseManager', () {
    setUpAll(() async {
      await SharedSqlite.deleteDatabase(DatabaseManager.defaultDatabaseName)
          .catchError((_) {});
      await DatabaseManager.init();
    });

    test('creates the schema at the generated version', () async {
      final db = DatabaseManager.currentDatabase;
      expect(
        await scalar(db, 'PRAGMA user_version'),
        DatabaseManager.schemaVersion,
      );
      expect(await scalar(db, 'PRAGMA foreign_keys'), 1);
      final tables = await db.query(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = tables.rows.map((r) => r.first).toSet();
      expect(names, containsAll(DatabaseManager.tableNames));
    });

    test('round-trips every gallery model through the platform', () async {
      final results = await ModelGalleryService(DatabaseManager.currentDatabase)
          .runAll();
      expect(results, hasLength(14));
      expect(
        results
            .where((result) => !result.passed)
            .map((result) => '${result.model}: ${result.detail}'),
        isEmpty,
      );
    });

    test('generated native helpers round-trip every gallery model', () async {
      final models = await native.roundTripModelGallery();
      expect(
        models,
        containsAll([
          'User',
          'Category',
          'Product',
          'Order',
          'Profile',
          'AdvancedUser',
          'FreezedAdvancedUser',
          'StyledItem',
          'Note',
          'Attachment',
          'Tag',
          'Patient',
          'Comment',
          'SyncEvent',
        ]),
      );
    }, skip: kIsWeb ? 'No generated native helpers on the web' : false);

    test('native background task body writes a Dart-readable row', () async {
      final id = await native.runBackgroundSyncNow();
      final event = await SyncEventRepository(DatabaseManager.currentDatabase)
          .findById(id);
      expect(event?.source, 'native-worker');
      expect(event?.message, isNotEmpty);
    }, skip: kIsWeb ? 'No platform-native background scheduler' : false);

    test('sample generation repeats and reset recreates every table', () async {
      final maintenance = DatabaseMaintenanceService(
        DatabaseManager.currentDatabase,
      );
      await maintenance.generateSampleData();
      await maintenance.generateSampleData();
      for (final table in DatabaseManager.tableNames) {
        final result = await DatabaseManager.currentDatabase.query(
          'SELECT COUNT(*) FROM "$table"',
        );
        final isSupported = table != 'patients' || Patient.isSupported;
        expect(
          result.rows.single.single as int,
          isSupported ? greaterThanOrEqualTo(2) : 0,
          reason: table,
        );
      }

      await DatabaseMaintenanceService.resetDatabase();
      for (final table in DatabaseManager.tableNames) {
        final result = await DatabaseManager.currentDatabase.query(
          'SELECT COUNT(*) FROM "$table"',
        );
        expect(result.rows.single.single, 0, reason: table);
      }
    });

    test('Dart and native code share the same database', () async {
      final repository = UserRepository(DatabaseManager.currentDatabase);
      final dartId = await repository.insert(
        User(name: 'From Dart', email: 'dart@test.dev'),
      );

      final nativeId = await native.createUser(
        'From Native',
        'native@test.dev',
      );
      expect(await repository.findById(nativeId), isNotNull);

      final fromNative = await native.getUsers();
      expect(
        fromNative.map((user) => user.id),
        containsAll([dartId, nativeId]),
      );

      final report = await native.testNativeAccess();
      expect(report, contains('All native access tests passed'));
    }, skip: kIsWeb ? 'No native side on the web' : false);

    test('watch reports rows as native code writes them', () async {
      final events = StreamIterator(
        DatabaseManager.currentDatabase.watch(
          'SELECT id, source FROM sync_events ORDER BY id DESC LIMIT 1',
          const ['sync_events'],
          // Only the native code's own notifications can refresh this.
          pollInterval: const Duration(hours: 1),
        ),
      );
      addTearDown(events.cancel);
      expect(await events.moveNext(), isTrue);

      for (var write = 0; write < 3; write++) {
        final id = await native.runBackgroundSyncNow();
        final sinceWrite = Stopwatch()..start();
        expect(
          await events.moveNext().timeout(const Duration(seconds: 5)),
          isTrue,
        );
        expect(events.current.rows.single, [id, 'native-worker']);
        debugPrint(
          'watch saw native write $write after '
          '${sinceWrite.elapsedMilliseconds} ms',
        );
      }

      // The gallery inserts its event with a generated batch helper.
      await native.roundTripModelGallery();
      expect(
        await events.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(events.current.rows.single.last, 'native-gallery');
    }, skip: kIsWeb ? 'No native side on the web' : false);

    test('watch reports writes of another isolate', () async {
      final database = DatabaseManager.currentDatabase;
      final notes = StreamIterator(
        database.watch(
          "SELECT body FROM notes WHERE body = 'from isolate'",
          const ['notes'],
          pollInterval: const Duration(hours: 1),
        ),
      );
      addTearDown(notes.cancel);
      expect(await notes.moveNext(), isTrue);
      await _insertNoteFromIsolate(
        ServicesBinding.rootIsolateToken!,
        database.config,
      );
      expect(
        await notes.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(notes.current.rows, hasLength(1));

      // The finished isolate's listener must not disturb later native writes.
      for (var write = 0; write < 20; write++) {
        await native.runBackgroundSyncNow();
      }
    }, skip: kIsWeb ? 'No isolates on the web' : false);

    test('simultaneous Dart and native writes are all kept', () async {
      final database = DatabaseManager.currentDatabase;
      final before = await scalar(database, 'SELECT COUNT(*) FROM users');
      final nativeWrites = native.stressNativeWrites();
      final repository = UserRepository(database);
      for (var write = 0; write < 200; write++) {
        await repository.insert(
          User(name: 'Dart $write', email: 'dart-stress-$write@test.dev'),
        );
      }
      // Native calls must wait for these transactions instead of failing.
      for (var write = 0; write < 20; write++) {
        await database.transaction((txn) async {
          await txn.query('SELECT COUNT(*) FROM users');
          await Future<void>.delayed(const Duration(milliseconds: 5));
          await txn.execute('UPDATE users SET age = 1 WHERE name = ?', [
            'Dart 0',
          ]);
        });
      }
      expect(await nativeWrites, 200);
      expect(
        await scalar(database, 'SELECT COUNT(*) FROM users'),
        before + 400,
      );
      final check = await database.query('PRAGMA integrity_check');
      expect(check.rows.single.single, 'ok');
    }, skip: kIsWeb ? 'No native side on the web' : false);

    test('native writes remain safe during repeated Dart opens', () async {
      final config = AutoMigration.createConfig(
        name: DatabaseManager.defaultDatabaseName,
        schemaVersion: DatabaseManager.schemaVersion,
        onCreateStatements: DatabaseManager.onCreateStatements,
        migrations: DatabaseManager.migrations,
        ensureSchemaStatements: DatabaseManager.ensureSchemaStatements,
      );
      final nativeWrites = native.stressNativeWrites();

      for (var iteration = 0; iteration < 200; iteration++) {
        final database = await SharedSqlite.open(config);
        await database.close();
      }

      expect(await nativeWrites, 200);
    }, skip: kIsWeb ? 'No native side on the web' : false);
  });

  group('platform migrations', () {
    const name = 'migration_test';
    const createV1 = [
      'CREATE TABLE authors (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL)',
      'CREATE TABLE books (id INTEGER PRIMARY KEY AUTOINCREMENT, author_id INTEGER NOT NULL, '
          'FOREIGN KEY (author_id) REFERENCES authors(id) ON DELETE CASCADE)',
    ];
    const migrations = {
      2: ['ALTER TABLE authors ADD COLUMN bio TEXT'],
      // Rebuilds the parent table: with foreign keys on, DROP TABLE would
      // cascade-delete every book.
      3: [
        'CREATE TABLE authors_new (id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'name TEXT NOT NULL, bio TEXT, email TEXT UNIQUE)',
        'INSERT INTO authors_new (id, name, bio) SELECT id, name, bio FROM authors',
        'DROP TABLE authors',
        'ALTER TABLE authors_new RENAME TO authors',
      ],
    };

    Future<SharedSqliteDatabase> open(
      int version, {
      Map<int, List<String>> steps = migrations,
    }) => SharedSqlite.open(
      DatabaseConfig(
        name: name,
        version: version,
        onCreate: createV1,
        migrations: steps,
      ),
    );

    setUpAll(() async {
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      final database = await open(1);
      await database.execute("INSERT INTO authors (name) VALUES ('ada')");
      await database.execute('INSERT INTO books (author_id) VALUES (1), (1)');
      await database.close();
    });

    tearDownAll(() => SharedSqlite.deleteDatabase(name));

    test('applies only the missing steps and keeps data', () async {
      final v2 = await open(2);
      expect(await scalar(v2, 'PRAGMA user_version'), 2);
      await v2.execute("UPDATE authors SET bio = 'b' WHERE id = 1");
      await v2.close();

      final v3 = await open(3);
      expect(await scalar(v3, 'PRAGMA user_version'), 3);
      expect(await scalar(v3, 'SELECT COUNT(*) FROM books'), 2);
      expect(
        (await v3.query('SELECT bio FROM authors')).rows.single.single,
        'b',
      );
      expect(await scalar(v3, 'PRAGMA foreign_keys'), 1);
      await v3.close();
    });

    test('rejects downgrades', () async {
      await expectLater(open(1), throwsA(anything));
    });

    test('rolls back a migration that violates a foreign key', () async {
      await expectLater(
        open(
          4,
          steps: {
            4: ['DELETE FROM authors'],
          },
        ),
        throwsA(anything),
      );
      final database = await open(3);
      expect(await scalar(database, 'PRAGMA user_version'), 3);
      expect(await scalar(database, 'SELECT COUNT(*) FROM authors'), 1);
      await database.close();
    });

    test('rejects multiple statements in one schema entry', () async {
      const invalidName = 'multiple_statement_schema_test';
      await SharedSqlite.deleteDatabase(invalidName).catchError((_) {});
      try {
        await expectLater(
          SharedSqlite.open(
            DatabaseConfig(
              name: invalidName,
              onCreate: [
                'CREATE TABLE first_schema_tail (id INTEGER); '
                    'CREATE TABLE second_schema_tail (id INTEGER)',
              ],
            ),
          ),
          throwsA(anything),
        );
      } finally {
        await SharedSqlite.deleteDatabase(invalidName).catchError((_) {});
      }
    });
  });

  group('quoted identifiers', () {
    const name = 'quoted_identifier_test';
    late SharedSqliteDatabase database;

    setUpAll(() async {
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      database = await SharedSqlite.open(
        DatabaseConfig(
          name: name,
          version: 1,
          onCreate: [
            'CREATE TABLE "order" ('
                '"select" INTEGER PRIMARY KEY AUTOINCREMENT, '
                '"group" TEXT NOT NULL)',
          ],
        ),
      );
    });

    tearDownAll(() async {
      await database.close();
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
    });

    test('insert, update and delete quote table and map keys', () async {
      final id = await database.insert('order', {'group': 'created'});
      expect(
        (await database.query(
          'SELECT "group" FROM "order" WHERE "select" = ?',
          [id],
        )).rows.single.single,
        'created',
      );

      expect(
        await database.update(
          'order',
          {'group': 'updated'},
          where: '"select" = ?',
          whereArgs: [id],
        ),
        1,
      );
      expect(
        (await database.query('SELECT "group" FROM "order"'))
            .rows
            .single
            .single,
        'updated',
      );

      expect(
        await database.delete('order', where: '"select" = ?', whereArgs: [id]),
        1,
      );
      expect(await scalar(database, 'SELECT COUNT(*) FROM "order"'), 0);
    });
  });

  group('UUID primary keys', () {
    test('Dart and native helpers generate round-trippable UUIDs', () async {
      final repository = NoteRepository(DatabaseManager.currentDatabase);
      final dartId = await repository.insert(const Note(body: 'From Dart'));
      expect(dartId, matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect((await repository.findById(dartId))?.body, 'From Dart');

      if (!kIsWeb) {
        final nativeId = await native.createNote('From Native');
        expect(nativeId, matches(RegExp(r'^[0-9A-Fa-f-]{36}$')));
        expect((await repository.findById(nativeId))?.body, 'From Native');
      }
    });
  });

  group('typed SQL arguments', () {
    const name = 'typed_arguments_test';
    late SharedSqliteDatabase database;

    setUpAll(() async {
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
      database = await SharedSqlite.open(
        DatabaseConfig(
          name: name,
          onCreate: [
            'CREATE TABLE values_test ('
                'id INTEGER PRIMARY KEY, payload BLOB, flag INTEGER, '
                'text_value TEXT)',
          ],
        ),
      );
    });

    tearDownAll(() async {
      await database.close();
      await SharedSqlite.deleteDatabase(name).catchError((_) {});
    });

    test('preserves SQLite storage classes in every binding path', () async {
      final types = await database.query(
        'SELECT typeof(?), typeof(?), typeof(?), typeof(?), ? = 1',
        [
          1,
          1.5,
          null,
          Uint8List.fromList([1]),
          true,
        ],
      );
      expect(types.rows.single, ['integer', 'real', 'null', 'blob', 1]);

      await database.execute(
        'INSERT INTO values_test (id, payload, flag) VALUES (?, ?, ?)',
        [
          1,
          Uint8List.fromList([1]),
          true,
        ],
      );
      expect(
        await database.update(
          'values_test',
          {
            'payload': Uint8List.fromList([2, 3]),
          },
          where: 'flag = ?',
          whereArgs: [true],
        ),
        1,
      );
      expect(
        await scalar(
          database,
          'SELECT length(payload) FROM values_test WHERE flag = 1',
        ),
        2,
      );
      expect(
        await database.delete(
          'values_test',
          where: 'payload = ?',
          whereArgs: [
            Uint8List.fromList([2, 3]),
          ],
        ),
        1,
      );
    });

    test(
      'round-trips a row larger than the default Android cursor window',
      () async {
        final payload = Uint8List(3 * 1024 * 1024);
        for (var index = 0; index < payload.length; index += 4096) {
          payload[index] = index ~/ 4096 % 256;
        }
        await database.insert('values_test', {'id': 99, 'payload': payload});

        final result = await database.query(
          'SELECT payload FROM values_test WHERE id = ?',
          [99],
        );
        expect(result.rows.single.single, payload);
      },
    );

    test('round-trips empty blobs and text containing NUL bytes', () async {
      await database.insert('values_test', {
        'id': 100,
        'payload': Uint8List(0),
        'text_value': 'before\u0000after',
      });

      final result = await database.query(
        'SELECT payload, text_value FROM values_test WHERE id = 100',
      );
      final stored = await database.query(
        'SELECT hex(text_value) FROM values_test WHERE id = 100',
      );
      expect(stored.rows.single.single, '6265666F7265006166746572');
      expect(result.rows.single[0], Uint8List(0));
      expect(result.rows.single[1], 'before\u0000after');
    });

    test(
      'execute accepts row-returning statements and empty where deletes all',
      () async {
        expect(await database.execute('SELECT 1'), 0);
        expect(await database.execute('PRAGMA cache_size = -1000'), 0);
        await database.insert('values_test', {'id': 101});
        await database.insert('values_test', {'id': 102});
        expect(await database.delete('values_test', where: ''), greaterThan(1));
        expect(await scalar(database, 'SELECT COUNT(*) FROM values_test'), 0);
      },
    );

    test('surfaces step errors and rejects empty SQL', () async {
      await expectLater(
        database.query("SELECT json_extract('x', '\$.a')"),
        throwsA(anything),
      );
      await expectLater(database.query('', const []), throwsA(anything));
    });

    test('rejects multiple statements in one SQL string', () async {
      await expectLater(
        database.execute(
          'CREATE TABLE first_tail_test (id INTEGER); '
          'CREATE TABLE second_tail_test (id INTEGER)',
        ),
        throwsA(anything),
      );

      final created = await database.query(
        "SELECT name FROM sqlite_master WHERE name LIKE '%_tail_test'",
      );
      expect(created.rows, isEmpty);
    });
  });

  group('example raw SQL screens', () {
    setUpAll(() async {
      if (!kIsWeb) {
        await native.closeDatabase().catchError((_) {});
      }
      await DatabaseManager.close().catchError((_) {});
      await SharedSqlite.deleteDatabase(DatabaseManager.defaultDatabaseName)
          .catchError((_) {});
      await DatabaseManager.init();
    });

    tearDownAll(() async {
      if (!kIsWeb) {
        await native.closeDatabase().catchError((_) {});
      }
      await DatabaseManager.close().catchError((_) {});
      await SharedSqlite.deleteDatabase(DatabaseManager.defaultDatabaseName)
          .catchError((_) {});
    });

    Future<void> openFeature(WidgetTester tester, String title) async {
      await tester.pumpWidget(
        KeyedSubtree(key: UniqueKey(), child: const MyApp()),
      );
      await tester.pumpAndSettle();
      final target = find.text(title);
      for (
        var attempt = 0;
        target.evaluate().isEmpty && attempt < 10;
        attempt++
      ) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(target, findsOneWidget);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    /// Waits for work that runs without drawing frames, such as a query, which
    /// `pumpAndSettle` doesn't wait for.
    Future<void> waitUntil(
      WidgetTester tester,
      FutureOr<bool> Function() condition,
    ) async {
      final timeout = Stopwatch()..start();
      while (!await condition()) {
        if (timeout.elapsed > const Duration(seconds: 15)) {
          fail('The expected result did not appear.');
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    bool isShown(Finder finder) => finder.evaluate().isNotEmpty;

    testWidgets('raw API tour completes every operation and error check', (
      tester,
    ) async {
      await openFeature(tester, 'Raw API & Errors');
      await tester.tap(find.text('Run full API tour'));
      await tester.pumpAndSettle();
      expect(find.text('16/16 checks passed.'), findsOneWidget);
    });

    testWidgets('order screen creates, advances, and deletes an order', (
      tester,
    ) async {
      final database = DatabaseManager.currentDatabase;
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final userId = await UserRepository(database).insert(
        User(name: 'UI Customer', email: 'ui-order-$suffix@example.dev'),
      );
      final categoryId = await demo_category.CategoryRepository(database)
          .insert(demo_category.Category(name: 'UI Category $suffix'));
      final productId = await ProductRepository(database).insert(
        Product(
          name: 'UI Product',
          price: 12.5,
          stock: 5,
          categoryId: categoryId!,
        ),
      );

      await openFeature(tester, 'Order Management');
      await tester.tap(find.text('New Order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      final process = find.widgetWithText(TextButton, 'Processing');
      await waitUntil(tester, () => isShown(process));

      final orders = await OrderRepository(database).findAll();
      expect(orders, hasLength(1));
      expect(orders.single.userId, userId);
      expect(orders.single.productId, productId);
      expect(orders.single.totalPrice, 12.5);
      expect(
        (await ProductRepository(database).findById(productId!))?.stock,
        4,
      );

      await tester.tap(process);
      final ship = find.widgetWithText(TextButton, 'Shipped');
      await waitUntil(tester, () => isShown(ship));
      expect(
        (await OrderRepository(database).findById(orders.single.id!))?.status,
        OrderStatus.processing,
      );

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await waitUntil(
        tester,
        () async => await OrderRepository(database).count() == 0,
      );
    });

    testWidgets('CRUD screen creates, edits, and deletes a user', (
      tester,
    ) async {
      final database = DatabaseManager.currentDatabase;
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final email = 'ui-crud-$suffix@example.dev';
      final name = 'AAA UI User $suffix';
      final edited = 'AAA UI Edited $suffix';
      if (!kDebugMode) {
        // Outside debug mode, fields only accept text from a registered test
        // keyboard.
        tester.testTextInput.register();
        addTearDown(tester.testTextInput.unregister);
      }

      await openFeature(tester, 'CRUD Operations');
      await tester.tap(find.text('Add User'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), name);
      await tester.enterText(find.byType(TextFormField).at(1), email);
      await tester.tap(find.text('Add'));

      final users = UserRepository(database);
      User? added;
      await waitUntil(tester, () async {
        added = await UserQueryBuilder(database)
            .emailEqualTo(email)
            .findFirst();
        return added != null;
      });
      final created = added!;
      expect(created.name, name);

      await tester.enterText(find.byType(TextField).first, name);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      final createdRow = find.widgetWithText(ListTile, name);
      await waitUntil(tester, () => isShown(createdRow));
      expect(createdRow, findsOneWidget);
      await tester.tap(
        find.descendant(
          of: createdRow,
          matching: find.byWidgetPredicate(
            (widget) => widget is PopupMenuButton,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), edited);
      await tester.tap(find.text('Update'));
      await waitUntil(
        tester,
        () async => (await users.findById(created.id!))?.name == edited,
      );

      await tester.enterText(find.byType(TextField).first, edited);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      final editedRow = find.widgetWithText(ListTile, edited);
      await waitUntil(tester, () => isShown(editedRow));
      expect(editedRow, findsOneWidget);
      await tester.tap(
        find.descendant(
          of: editedRow,
          matching: find.byWidgetPredicate(
            (widget) => widget is PopupMenuButton,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await waitUntil(
        tester,
        () async => await users.findById(created.id!) == null,
      );
    });

    testWidgets('advanced SQL demos complete successfully', (tester) async {
      await openFeature(tester, 'Advanced Features');
      final expectations = <String, String>{
        'Transactions': 'Rollback verified: stock stayed',
        'Foreign Keys': 'Foreign key constraint violation caught',
        'Indexes': 'Indexes improve query performance',
        'Complex Queries': 'Order statistics by status',
        'Custom Queries': 'available products:',
        'Batch Operations': 'Successfully inserted 1000 users',
        'Data Types': 'All data types properly serialized',
      };

      for (final entry in expectations.entries) {
        final button = find.text(entry.key).first;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final inkWell = find.ancestor(
          of: button,
          matching: find.byType(InkWell),
        );
        tester.widget<InkWell>(inkWell).onTap!();
        await tester.pump();
        for (
          var attempt = 0;
          find.byType(CircularProgressIndicator).evaluate().isNotEmpty &&
              attempt < 100;
          attempt++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
        expect(
          find.textContaining(entry.value, findRichText: true),
          findsOneWidget,
          reason: '${entry.key} demo did not complete',
        );
      }
    });

    testWidgets('statistics renders the live sqlite_master schema', (
      tester,
    ) async {
      await openFeature(tester, 'Database Statistics');
      expect(find.text('Generated database'), findsOneWidget);
      final usersTile = find.widgetWithText(
        ExpansionTile,
        UserSchema.tableName,
      );
      final statsScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(usersTile, 300, scrollable: statsScroll);
      await Scrollable.ensureVisible(tester.element(usersTile), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(usersTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('CREATE TABLE "users"'), findsOneWidget);
    });

    testWidgets('native integration screen is platform-aware', (tester) async {
      await openFeature(tester, 'Native Code Integration');
      if (kIsWeb) {
        expect(
          find.textContaining('there are no platform-native actions'),
          findsOneWidget,
        );
        expect(find.text('Run Native Access Tests'), findsNothing);
      } else {
        expect(find.text('Run Native Access Tests'), findsOneWidget);
        expect(find.text('Create User from Native Code'), findsOneWidget);
        expect(find.text('Get Users from Native Code'), findsOneWidget);
      }
    });
  });
}

/// A separate function, so that the isolate's closure captures nothing else.
Future<void> _insertNoteFromIsolate(
  ui.RootIsolateToken token,
  DatabaseConfig config,
) => Isolate.run(() async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  ui.DartPluginRegistrant.ensureInitialized();
  final database = await SharedSqlite.open(config);
  await database.insert('notes', {
    'id': 'isolate-note',
    'body': 'from isolate',
  });
  await database.close();
});

/// Ends the isolate in the middle of a transaction.
Future<void> _abandonTransactionInIsolate(
  ui.RootIsolateToken token,
  DatabaseConfig config,
) => Isolate.run(() async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  ui.DartPluginRegistrant.ensureInitialized();
  final database = await SharedSqlite.open(config);
  final started = Completer<void>();
  unawaited(
    database.transaction((txn) async {
      await txn.insert('isolate_values', {'value': 'abandoned'});
      started.complete();
      await Completer<void>().future;
    }),
  );
  await started.future;
});
