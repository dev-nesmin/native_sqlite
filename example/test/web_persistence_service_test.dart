import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite/shared_sqlite.dart';
import 'package:shared_sqlite/testing.dart';
import 'package:shared_sqlite_example/services/web_persistence_service.dart';

void main() {
  const name = 'web_persistence_service_test';
  late SharedSqliteFfi backend;
  late SharedSqliteDatabase database;

  setUpAll(() => backend = SharedSqliteTesting.useFfi());

  setUp(() async {
    await SharedSqlite.deleteDatabase(name);
    database = await SharedSqlite.open(DatabaseConfig(name: name));
  });

  tearDown(() async {
    await database.close();
    await SharedSqlite.deleteDatabase(name);
  });

  tearDownAll(() => backend.dispose());

  test('launch counter persists and increments atomically', () async {
    expect(await WebPersistenceService.recordLaunch(database), 1);
    expect(await WebPersistenceService.recordLaunch(database), 2);
    expect(await WebPersistenceService.readLaunchCount(database), 2);
  });
}
