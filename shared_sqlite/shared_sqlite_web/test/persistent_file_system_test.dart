@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite_web/src/persistent_file_system.dart';
import 'package:sqlite3/wasm.dart';

void main() {
  const dbName = 'persistent_file_system_test';
  late IndexedDbFileSystem indexedDb;
  late PersistentFileSystem storage;

  Future<void> open() async {
    indexedDb = await IndexedDbFileSystem.open(
      dbName: dbName,
      writeAutomatically: false,
    );
    storage = PersistentFileSystem(indexedDb, indexedDb.flush);
  }

  VirtualFileSystemFile file() => storage
      .xOpen(
        Sqlite3Filename('/file'),
        SqlFlag.SQLITE_OPEN_READWRITE | SqlFlag.SQLITE_OPEN_CREATE,
      )
      .file;

  setUp(open);

  tearDown(() async {
    await indexedDb.close();
    await IndexedDbFileSystem.deleteDatabase(dbName);
  });

  test('flush completes after writes are stored', () async {
    file().xWrite(Uint8List.fromList([1, 2, 3]), 0);
    await storage.flush();
    await indexedDb.close();

    await open();
    final stored = Uint8List(3);
    file().xRead(stored, 0);
    expect(stored, [1, 2, 3]);
  });

  test('flush throws after a rejected write and later writes fail', () async {
    final opened = file();
    await storage.flush();

    // Make IndexedDB reject new blocks, as it does without free space.
    final prototype =
        globalContext.getProperty<JSObject>('IDBObjectStore'.toJS)['prototype']!
            as JSObject;
    final put = prototype['put'];
    void reject() => throw StateError('no space');
    prototype['put'] = reject.toJS;
    try {
      opened.xWrite(Uint8List.fromList([1]), 0);
      await expectLater(storage.flush(), throwsStateError);
    } finally {
      prototype['put'] = put;
    }

    expect(
      () => opened.xWrite(Uint8List.fromList([2]), 0),
      throwsA(isA<VfsException>()),
    );
    await expectLater(storage.flush(), throwsStateError);
  });
}
