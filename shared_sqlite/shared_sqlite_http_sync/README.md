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
  shared_sqlite: ^0.4.0
  shared_sqlite_http_sync: ^0.4.0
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

### With generated models

Models annotated with `@DbTable` already describe their tables. Pass the
generated `sync` constant instead of a name:

```dart
final sync = await HttpSync.start(
  DatabaseManager.currentDatabase,
  const HttpSyncConfig(
    baseUrl: 'https://api.example.com/v1',
    tables: [SyncTable.of(VisitSchema.sync, since: SyncSince())],
  ),
);
```

`bool` fields are then sent as true/false, `DateTime` as ISO 8601 and
`@JsonField` as JSON, without listing them. Needs `shared_sqlite_generator`
0.2.0; run `build_runner` again after updating.

Table and column names can also be plain strings, for tables without a model:
`SyncTable('visits')`.

## Describing your API

### Ids

- **`SyncIds.shared`** (default): the app and the server use the same id. Use a
  UUID made by the app. This is the most robust choice.
- **`SyncIds.server`**: the server assigns the id and returns it from `POST`.
  Your local `INTEGER PRIMARY KEY` stays as it is. The plugin remembers which
  server id belongs to it and translates foreign keys between synced tables.

```dart
tables: [
  SyncTable.of(UserSchema.sync, ids: SyncIds.server),
  SyncTable.of(PostSchema.sync, ids: SyncIds.server), // has a user_id
]
```

List parent tables before the tables that refer to them.

### Fields

Columns are sent under their own names. Change what differs:

```dart
SyncTable.of(
  VisitSchema.sync,
  path: 'field-visits',
  columns: {
    VisitSchema.DONE: SyncColumn(field: 'is_done'), // still true/false
    VisitSchema.CREATED_AT: SyncColumn(type: SyncType.stored), // ms, not ISO
    VisitSchema.DRAFT_NOTE: SyncColumn.local(), // never leaves the device
  },
)
```

Without a generated model, name the types yourself:

```dart
SyncTable(
  'visits',
  columns: {
    'done': SyncColumn(field: 'is_done', type: SyncType.boolean),
    'created_at': SyncColumn(type: SyncType.dateTime), // ms <-> ISO 8601
    'tags': SyncColumn(type: SyncType.json),
  },
)
```

Fields with `@UseConverter`, enums and `Duration` are sent as stored.

`BLOB` columns are sent as base64. Fields without a matching column are ignored.

### Fetching

```dart
SyncTable.of(
  VisitSchema.sync,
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

When a user signs out, call `sync.reset()` and clear your tables. If this run of
the app didn't call `HttpSync.start`, use `HttpSync.resetDatabase(db)`.
`HttpSync.stopDatabase(db)` only stops, like `sync.stop()`.

### One-way tables

```dart
SyncTable.of(
  LocationSchema.sync,
  direction: SyncDirection.push,
  batchSize: 100,
  deleteAfterUpload: true,
)
```

`batchSize` sends new rows together as one JSON array.

## All options

### `HttpSyncConfig`

| Option | Default | |
|---|---|---|
| `baseUrl` | required | Address that all table paths are added to |
| `tables` | required | The synced tables, parents first |
| `headers` | `{}` | Sent with every request |
| `params` | `{}` | Extra fields in the JSON body of every row sent, such as a device id |
| `auth` | none | Bearer token and its renewal |
| `autoSync` | `true` | Send changes shortly after they are written |
| `minPending` | `1` | How many changes must wait before an automatic upload |
| `interval` | none | Also sync regularly, in both directions |
| `wifiOnly` | `false` | No automatic syncs on mobile data (Android and iOS) |
| `timeout` | 60 seconds | How long a request may take |
| `conflict` | `keepLocal` | Which side wins if a row changed on both |
| `allowInsecureHttp` | `false` | Allow `http://`, for development |

### `SyncTable`

| Option | Default | |
|---|---|---|
| `path` | table name | The resource's path below `baseUrl` |
| `direction` | `both` | `both`, `push` or `pull` |
| `ids` | `shared` | Who creates the ids: `shared` or `server` |
| `idField` | `'id'` | JSON field with the id |
| `columns` | `{}` | JSON names and types that differ, and local columns |
| `createMethod` | `'POST'` | `POST`, `PUT` or `PATCH` for new rows |
| `updateMethod` | `'PUT'` | `PUT`, `PATCH` or `POST` for changed rows |
| `rootProperty` | none | Field to wrap sent rows in: `{"visit": {...}}` |
| `batchSize` | `1` | New rows per request; more than 1 sends a list |
| `deleteAfterUpload` | `false` | Delete local rows once sent, for logs |
| `uploadExisting` | `true` | Also send rows from before the first sync |
| `itemsField` | none | Response field with the rows, such as `data` |
| `query` | `{}` | Extra query parameters when fetching |
| `paging` | none | `SyncPaging.page`, `.offset` or `.cursor` |
| `since` | none | Fetch only what changed |
| `deletedField` | none | JSON field that marks deleted rows |
| `deleteMissing` | `false` | Delete local rows the server no longer lists |

With `createMethod: 'PUT'` and shared ids, a new row goes to `/visits/{id}`.
Batches and rows with server ids always go to `/visits`.

This sends up to 25 rows at once, as soon as 10 are waiting:

```dart
HttpSyncConfig(
  baseUrl: 'https://api.example.com/v1',
  minPending: 10,
  params: {'device_id': 'abc-123'},
  tables: [
    SyncTable.of(
      LocationSchema.sync,
      direction: SyncDirection.push,
      batchSize: 25,
      rootProperty: 'locations',
    ),
  ],
)
// {"device_id": "abc-123", "locations": [{...}, {...}]}
```

Without `rootProperty`, `params` are added to each row instead.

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
| Web, macOS, Windows, Linux | Shortly after each change | After the next start |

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
  iOS Keychain. On the web, macOS, Windows and Linux they stay in memory.
- [Encrypted fields](https://pub.dev/packages/shared_sqlite#encrypted-tables-and-fields)
  are decrypted before they are sent, so your server gets normal JSON over
  `https`, and encrypted again when they are fetched. The sync keeps the newest
  value of the `since` field and the first 200 characters of an error answer
  unencrypted, so neither should contain sensitive data.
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
