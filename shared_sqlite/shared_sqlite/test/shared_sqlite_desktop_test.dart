import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite/desktop.dart';
import 'package:shared_sqlite/shared_sqlite.dart' hide SharedSqliteDesktop;
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart'
    show SharedSqlitePlatform;
import 'package:sqlite3/open.dart';

void main() {
  test(
    'desktop backend registers and persists in an explicit directory',
    () async {
      final directory = Directory.systemTemp.createTempSync(
        'shared_sqlite_desktop_test_',
      );
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });

      final backend = SharedSqliteDesktop(directory: directory.path);
      SharedSqlitePlatform.instance = backend;
      addTearDown(backend.dispose);

      final database = await SharedSqlite.open(
        DatabaseConfig(
          name: 'desktop',
          onCreate: const [
            'CREATE TABLE values_table (id INTEGER PRIMARY KEY, value TEXT)',
          ],
        ),
      );
      expect(database.path, startsWith(directory.path));
      await database.insert('values_table', {'value': 'persistent'});
      await database.close();

      final reopened = await SharedSqlite.open(
        DatabaseConfig(
          name: 'desktop',
          onCreate: const [
            'CREATE TABLE values_table (id INTEGER PRIMARY KEY, value TEXT)',
          ],
        ),
      );
      expect((await reopened.query('SELECT value FROM values_table')).rows, [
        ['persistent'],
      ]);
      await reopened.close();
    },
  );

  test('a database file with a negative version is rejected', () async {
    final directory = Directory.systemTemp.createTempSync(
      'shared_sqlite_desktop_test_',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final backend = SharedSqliteDesktop(directory: directory.path);
    SharedSqlitePlatform.instance = backend;
    addTearDown(backend.dispose);

    final database = await SharedSqlite.open(DatabaseConfig(name: 'negative'));
    await database.execute('PRAGMA user_version = -2147483648');
    await database.close();

    await expectLater(
      SharedSqlite.open(DatabaseConfig(name: 'negative')),
      throwsStateError,
    );
  });

  test('the default directory is specific to the executable', () {
    expect(SharedSqliteDesktop.executableName(r'C:\apps\My App.exe'), 'My App');
    expect(SharedSqliteDesktop.executableName('/opt/my_app/my_app'), 'my_app');
    if (Platform.isWindows || Platform.isLinux) {
      expect(
        SharedSqliteDesktop.defaultDirectory.path,
        endsWith(
          [
            SharedSqliteDesktop.executableName(Platform.resolvedExecutable),
            'shared_sqlite',
          ].join(Platform.pathSeparator),
        ),
      );
    }
  });

  test('Windows loads SQLite from absolute paths only', () {
    String path({required bool bundled}) =>
        SharedSqliteDesktop.windowsLibraryPath(
          executable: r'C:\apps\demo\demo.exe',
          systemRoot: r'C:\Windows',
          exists: (path) => bundled && path == r'C:\apps\demo\sqlite3.dll',
        );
    expect(path(bundled: true), r'C:\apps\demo\sqlite3.dll');
    expect(path(bundled: false), r'C:\Windows\System32\winsqlite3.dll');
  });

  test('the registered Windows opener loads a working library', () {
    SharedSqliteDesktop.registerWith();
    addTearDown(
      () => (SharedSqlitePlatform.instance as SharedSqliteDesktop).dispose(),
    );
    expect(open.openSqlite().providesSymbol('sqlite3_open_v2'), isTrue);
  }, skip: !Platform.isWindows);
}
