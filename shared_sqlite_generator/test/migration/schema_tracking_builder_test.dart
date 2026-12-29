import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:shared_sqlite_generator/builder.dart';
import 'package:shared_sqlite_generator/src/migration/migration_steps.dart';
import 'package:shared_sqlite_generator/src/sql/schema_sql.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../utils/annotations.dart';
import '../utils/project_overrides.dart';

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('schema_tracking_test_');
  });

  tearDown(() => project.deleteSync(recursive: true));

  Map<String, dynamic> readSnapshot(int version) => jsonDecode(
    File(
      p.join(
        project.path,
        'lib/generated/schemas/shared_sqlite_schema_v$version.json',
      ),
    ).readAsStringSync(),
  ) as Map<String, dynamic>;

  /// Builds [models] in [project] and returns the snapshot of [version],
  /// which must be the latest one afterwards.
  Future<Map<String, dynamic>> build(
    Map<String, String> models, {
    required int version,
    List<LogRecord>? logs,
  }) async {
    await IOOverrides.runWithIOOverrides(
      () =>
          testBuilder(_RootPackageOnly(migrationBuilder(BuilderOptions({}))), {
            ...realAnnotationsPackage,
            for (final MapEntry(key: name, value: source) in models.entries)
              'a|lib/$name.dart':
                  '''
import 'package:shared_sqlite_annotations/shared_sqlite_annotations.dart';

$source
''',
          }, onLog: logs?.add),
      ProjectOverrides(project),
    );
    expect(
      Directory(p.join(project.path, 'lib/generated/schemas')).listSync(),
      hasLength(version),
    );
    return readSnapshot(version);
  }

  /// Upgrades [db] through every step after [from], like the runtimes do.
  void upgrade(Database db, {required int from}) {
    final steps = MigrationSteps.load(
      currentSchemaJson: null,
      schemasDirectory: p.join(project.path, 'lib/generated/schemas'),
    );
    db.execute('BEGIN');
    for (final MapEntry(key: version, value: sql) in steps.entries) {
      if (version > from) sql.forEach(db.execute);
    }
    db.execute('COMMIT');
  }

  Database createAt(int version) {
    final db = sqlite3.openInMemory();
    addTearDown(db.dispose);
    for (final table in MigrationSteps.tablesOf(
      jsonEncode(readSnapshot(version)),
    )) {
      db.execute(SchemaSql.createTable(table));
      SchemaSql.createIndexes(table).forEach(db.execute);
    }
    return db;
  }

  List<String> columns(Database db, String table) => [
    for (final row in db.select("PRAGMA table_info('$table')"))
      row['name'] as String,
  ];

  const user = '''
@DbTable()
class User {
  @PrimaryKey()
  final int id;
  const User(this.id);
}
''';

  const note = '''
@DbTable(indexes: [['title']])
class Note {
  @PrimaryKey()
  final int id;
  final String title;
  const Note(this.id, this.title);
}
''';

  const noteWithBody = '''
@DbTable(indexes: [['title']])
class Note {
  @PrimaryKey()
  final int id;
  final String title;
  final String? body;
  const Note(this.id, this.title, this.body);
}
''';

  for (final (name, away) in [
    ('removed', <String, String>{'user': user}),
    (
      'auto: false',
      {
        'user': user,
        'note': note.replaceFirst('@DbTable(', '@DbTable(auto: false, '),
      },
    ),
  ]) {
    group('a model that was $name and returns', () {
      // Removing a model bumps the version; opting out of management doesn't.
      final awayVersion = name == 'removed' ? 2 : 1;

      Future<void> goAway() async {
        await build({'user': user, 'note': note}, version: 1);
        await build(away, version: awayVersion);
        // The table must still be known after further builds.
        await build(away, version: awayVersion);
      }

      test('is diffed against its last schema', () async {
        await goAway();
        // Installed while the table existed, and upgraded since.
        final existing = createAt(1);
        await build({
          'user': user,
          'note': noteWithBody,
        }, version: awayVersion + 1);

        // createAt(1) may have been rewritten without the table.
        if (columns(existing, 'note').isEmpty) {
          existing
            ..execute(
              'CREATE TABLE note (id INTEGER PRIMARY KEY, title TEXT NOT NULL)',
            )
            ..execute('CREATE INDEX idx_note_title ON note (title)');
        }
        existing.execute("INSERT INTO note (id, title) VALUES (1, 'kept')");
        upgrade(existing, from: 1);

        expect(columns(existing, 'note'), ['id', 'title', 'body']);
        expect(
          existing.select('SELECT title FROM note').single['title'],
          'kept',
        );
      });

      test('is created where the table never existed', () async {
        await goAway();
        final fresh = createAt(awayVersion);
        expect(columns(fresh, 'note'), isEmpty);
        await build({
          'user': user,
          'note': noteWithBody,
        }, version: awayVersion + 1);

        upgrade(fresh, from: awayVersion);

        expect(columns(fresh, 'note'), ['id', 'title', 'body']);
      });

      test('unchanged still gets a step for new installs', () async {
        await goAway();
        final fresh = createAt(awayVersion);
        final snapshot = await build({
          'user': user,
          'note': note,
        }, version: awayVersion + 1);

        expect(snapshot['deletedTables'], isEmpty);
        upgrade(fresh, from: awayVersion);
        expect(columns(fresh, 'note'), ['id', 'title']);
      });
    });
  }

  test('a removed table is remembered across later versions', () async {
    await build({'user': user, 'note': note}, version: 1);
    await build({'user': user}, version: 2);
    final snapshot = await build({
      'user': user,
      'tag': note
          .replaceFirst('class Note', 'class Tag')
          .replaceFirst('const Note', 'const Tag'),
    }, version: 3);

    expect((snapshot['deletedTables'] as List).single, {
      ...(readSnapshot(1)['schemas'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((table) => table['tableName'] == 'note'),
      'deleted': true,
    });
  });

  test('reads snapshots without deletedTables', () async {
    await build({'user': user}, version: 1);
    final file = File(
      p.join(
        project.path,
        'lib/generated/schemas/shared_sqlite_schema_v1.json',
      ),
    );
    file.writeAsStringSync(
      jsonEncode(readSnapshot(1)..remove('deletedTables')),
    );

    final snapshot = await build({'user': user, 'note': note}, version: 2);

    expect(snapshot['deletedTables'], isEmpty);
    expect(snapshot['migrations'], hasLength(1));
  });

  test('an impossible change is a build error', () async {
    await build({'user': user}, version: 1);
    final logs = <LogRecord>[];
    await build(
      {
        'user': '''
@DbTable()
class User {
  @PrimaryKey()
  final int id;
  @DbColumn(unique: true, defaultValue: "'x'")
  final String code;
  const User(this.id, this.code);
}
''',
      },
      version: 1,
      logs: logs,
    );

    expect(
      logs,
      contains(
        isA<LogRecord>()
            .having((log) => log.level >= Level.SEVERE, 'is severe', isTrue)
            .having((log) => log.message, 'message', contains('user.code')),
      ),
    );
  });

  group('configuration changes', () {
    Map<String, List<String>> extensions() => IOOverrides.runWithIOOverrides(
      () => migrationBuilder(BuilderOptions({})).buildExtensions,
      ProjectOverrides(project),
    );

    void write(String name, String content) =>
        File(p.join(project.path, name)).writeAsStringSync(content);

    test('of shared_sqlite_config.yaml change the build phases', () {
      final none = extensions();
      write('shared_sqlite_config.yaml', 'shared_sqlite: {database_name: a}');
      final first = extensions();
      write('shared_sqlite_config.yaml', 'shared_sqlite: {database_name: b}');
      final second = extensions();

      expect(first, isNot(none));
      expect(second, isNot(first));
      expect(extensions(), second);
    });

    test('of pubspec.yaml count only in the shared_sqlite section', () {
      write('pubspec.yaml', 'version: 1\nshared_sqlite: {database_name: a}');
      final first = extensions();
      write('pubspec.yaml', 'version: 2\nshared_sqlite: {database_name: a}');
      expect(extensions(), first);
      write('pubspec.yaml', 'version: 2\nshared_sqlite: {database_name: b}');
      expect(extensions(), isNot(first));
    });

    test('with invalid YAML leave the error to the builders', () {
      write('pubspec.yaml', 'a: [');
      expect(extensions, returnsNormally);
    });
  });
}

/// `testBuilder` also builds the annotations package, which a real build
/// doesn't; its (empty) schema would overwrite the one of package `a`.
class _RootPackageOnly implements Builder {
  _RootPackageOnly(this.builder);

  final Builder builder;

  @override
  Map<String, List<String>> get buildExtensions => builder.buildExtensions;

  @override
  FutureOr<void> build(BuildStep buildStep) {
    if (buildStep.inputId.package == 'a') return builder.build(buildStep);
  }
}
