# Example

```dart
import 'package:flutter/widgets.dart';
import 'package:shared_sqlite/shared_sqlite.dart';
import 'package:shared_sqlite_http_sync/shared_sqlite_http_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await SharedSqlite.open(
    DatabaseConfig(
      name: 'my_app',
      onCreate: [
        'CREATE TABLE visits (id TEXT PRIMARY KEY, title TEXT, updated_at TEXT)',
      ],
    ),
  );
  final sync = await HttpSync.start(
    db,
    const HttpSyncConfig(
      baseUrl: 'https://api.example.com/v1',
      tables: [SyncTable('visits', since: SyncSince())],
    ),
  );
  sync.status.listen(print);

  // Sent as POST /v1/visits shortly after.
  await db.insert('visits', {
    'id': SharedSqliteUuid.generate(),
    'title': 'First visit',
  });
}
```
