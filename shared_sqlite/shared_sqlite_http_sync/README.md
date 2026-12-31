# shared_sqlite_http_sync

Keeps your [`shared_sqlite`](https://pub.dev/packages/shared_sqlite) tables in
sync with your REST API, in both directions. You write to the local database;
the plugin makes the API calls.

| Local change | Request |
|---|---|
| Row inserted | `POST /visits` |
| Row updated | `PUT /visits/{id}` |
| Row deleted | `DELETE /visits/{id}` |
| Changes on the server | `GET /visits?updated_since=…`, merged into the table |

- **Works with your existing endpoints.** Set paths, field names and paging to
  match your API.
- **Every write counts**, whether Dart, Kotlin or Swift makes it.
- **Works offline.** Changes wait in the database, in the same transaction as
  the data, and are sent once there is a connection.
- **Runs natively.** Kotlin and Swift do the work on Android and iOS, also
  without Flutter.

## Quick start

```yaml
dependencies:
  shared_sqlite: ^0.2.0
  shared_sqlite_http_sync: ^0.2.0
```

```dart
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

// Sent as POST /v1/visits shortly after.
await db.insert('visits', {'id': SharedSqliteUuid.generate(), 'title': 'Hi'});
```

Call `HttpSync.start` on every start of the app, after opening the database. It
syncs once, and again whenever the app comes back to the foreground.

It also works with generated models: pass `DatabaseManager.currentDatabase` and
the table names.

## Describing your API

### Ids

- **`SyncIds.shared`** (default): the app and the server use the same id. Use a
  UUID made by the app. This is the most robust choice.
- **`SyncIds.server`**: the server assigns the id and returns it from `POST`.
  Your local `INTEGER PRIMARY KEY` stays as it is. The plugin remembers which
  server id belongs to it and translates foreign keys between synced tables.

```dart
tables: [
  SyncTable('users', ids: SyncIds.server),
  SyncTable('posts', ids: SyncIds.server), // posts.user_id refers to users
]
```

List parent tables before the tables that refer to them.

### Fields

Columns are sent under their own names. Change what differs:

```dart
SyncTable(
  'visits',
  path: 'field-visits',
  columns: {
    'done': SyncColumn(field: 'is_done', type: SyncType.boolean),
    'created_at': SyncColumn(type: SyncType.dateTime), // ms <-> ISO 8601
    'tags': SyncColumn(type: SyncType.json),
    'draft_note': SyncColumn.local(), // never leaves the device
  },
)
```

`BLOB` columns are sent as base64. Fields without a matching column are ignored.

### Fetching

```dart
SyncTable(
  'visits',
  itemsField: 'data', // {"data": [...], "next": "..."}
  paging: SyncPaging.cursor(nextField: 'next'),
  since: SyncSince(param: 'updated_since', field: 'updated_at'),
  deletedField: 'deleted_at',
)
```

- **`since`** fetches only what changed. The highest `updated_at` received so
  far is sent as `updated_since`.
- **Deletions** need one of two things: a `deletedField` that marks deleted
  rows, or `deleteMissing: true` for endpoints that always return every row.
- **`paging`** can be `SyncPaging.page`, `.offset` or `.cursor`.

### Signing in

```dart
HttpSyncConfig(
  baseUrl: 'https://api.example.com/v1',
  auth: SyncAuth.bearer(
    accessToken,
    refreshToken: refreshToken,
    refreshUrl: 'https://api.example.com/token',
  ),
  tables: [/* ... */],
)
```

After a 401, the plugin posts `{"refresh_token": "..."}` to `refreshUrl` and
retries with the new `access_token`. `sync.tokens()` returns the tokens in use.
For other schemes, use `headers`.

When a user signs out, call `sync.reset()` and clear your tables.

### One-way tables

```dart
SyncTable(
  'locations',
  direction: SyncDirection.push,
  batchSize: 100,
  deleteAfterUpload: true,
)
```

`batchSize` sends new rows together as one JSON array.

## Status and errors

```dart
sync.status.listen((status) {
  print('${status.pending} waiting, last error: ${status.lastError}');
});

final result = await sync.sync(); // sync now
```

| Answer | What happens |
|---|---|
| No connection, 408, 425, 429, 5xx | Everything stays queued and is tried again later |
| 401 | The token is renewed once; otherwise the sync stops with an error |
| 409, 412 | Decided by `conflict` |
| Other 4xx | That row is set aside with its error; the rest goes on |

`sync.failures()` lists the rows set aside. Each is sent again once it changes
or you call `sync.retryFailed()`.

**Conflicts:** when a row has an unsent local change and the server has another
version, `SyncConflict.keepLocal` (default) sends the local one, and
`SyncConflict.keepServer` replaces it.

## In the background

| | App open | App closed |
|---|---|---|
| Android | Shortly after each change | WorkManager, once there is a connection |
| iOS | Shortly after each change | When iOS allows, see below |
| Web, Windows, Linux | Shortly after each change | After the next start |

Set `interval` to also fetch regularly. The system decides the exact time of
background runs. After "Force stop" on Android or swiping the app away on iOS,
they pause until the app is opened again.

**iOS setup** for syncing while the app is closed:

1. In `Info.plist`, add `dev.nesmin.shared-sqlite.http-sync` to
   `BGTaskSchedulerPermittedIdentifiers` and `fetch` to `UIBackgroundModes`.
2. In `AppDelegate.swift`, import `shared_sqlite_http_sync` and call this in
   `didFinishLaunchingWithOptions`:

   ```swift
   HttpSync.registerBackgroundTask()
   ```

**From Kotlin and Swift**, writes through the generated helpers or
`SharedSqliteManager` are sent automatically. To sync at once, on a background
thread:

```kotlin
HttpSync.sync(context, "my_app")
```

```swift
HttpSync.shared.sync(name: "my_app")
```

## What your server should do

- **Repeated creates:** if an answer gets lost, the same `POST` is sent again
  with the same `Idempotency-Key` header. Return the row that already exists
  instead of creating another. With `SyncIds.shared`, answering 409 works too.
- **Return the row** from `POST` and `PUT`, so values set by the server reach
  the app. `SyncIds.server` needs at least the id.
- **On the web,** allow the `Idempotency-Key` and `Authorization` headers in
  your CORS settings.

## Security

- Only `https` addresses are accepted, except for this device. Set
  `allowInsecureHttp` for development.
- Tokens and headers are stored encrypted with the Android Keystore or in the
  iOS Keychain. On the web, Windows and Linux they stay in memory.
- Redirects are not followed, because they could send your token elsewhere.

## Limits

- Each synced table needs a primary key of one column.
- Synced tables get triggers, so `db.execute` counts their extra writes in its
  result. `insert`, `update` and `delete` are not affected.
- An update sends all synced columns, also with `PATCH`.
- If a row with a server id is created and deleted while the first answer gets
  lost, it can remain on the server.
- `INSERT OR REPLACE` that removes a different row because of a unique column
  doesn't record that row's deletion.
- `wifiOnly` applies on Android and iOS, and not to `sync.sync()`.

## License

[BSD 3-Clause](https://github.com/dev-nesmin/shared_sqlite/blob/main/LICENSE).
