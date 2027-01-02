<p align="center">
  <img src="https://raw.githubusercontent.com/dev-nesmin/shared_sqlite/main/shared_sqlite/shared_sqlite/doc/logo.png" alt="shared_sqlite logo" width="120">
</p>

# shared_sqlite

**One local database for Flutter and native code.** Save data from Kotlin or
Swift while your app is in the background, and Flutter sees it with no message
passing. Read and write from either side.

- **Native code works without Flutter.** A WorkManager worker, a widget or a
  `BGTaskScheduler` task uses the same database file as your Dart code, with
  the same schema and migrations.
- **Flutter stays up to date.** `watch()` queries refresh as soon as your
  Kotlin or Swift code commits a change in the running app.
- **Type-safe code generation** for repositories, query builders, and optional
  Kotlin and Swift helpers.
- **Versioned migrations** that run in one transaction and roll back on
  failure.
- **Transactions and batches.**
- **Encrypted tables and fields** on Android and iOS, with a key that the plugin
  creates and protects.
- **Optional sync with your REST API**, in both directions, with
  [`shared_sqlite_http_sync`](https://pub.dev/packages/shared_sqlite_http_sync).
- **No platform channels.** Dart calls Swift through FFIgen bindings and Kotlin
  through JNIgen bindings.
- **A database inspector** built into Flutter DevTools.

## Platform support

| | Android | iOS | Web | macOS / Windows / Linux |
|---|---|---|---|---|
| Minimum version | API 26 | 13.0 | WebAssembly browser | – |
| SQLite engine | System | System | `sqlite3.wasm` | `package:sqlite3` |
| CRUD, transactions, migrations | ✅ | ✅ | ✅ | ✅ |
| WAL | ✅ | ✅ | Memory journal | ✅ |
| Generated native helpers | Kotlin | Swift | – | – |
| [Encrypted fields](#encrypted-tables-and-fields) | ✅ | ✅ | – | – |

Requires Flutter 3.50.4 / Dart 3.14.4 or newer. Android builds need Java 17.

## Installation

```yaml
dependencies:
  shared_sqlite: ^0.4.0

dev_dependencies:
  shared_sqlite_generator: ^0.4.0
  build_runner: ^2.17.2
```

On Android, raise the minimum version in `android/app/build.gradle.kts`:

```kotlin
defaultConfig {
    minSdk = 26
}
```

The generator is optional; leave out the dev dependencies if you only write
SQL. Web apps need one more step, see [Web](#web).

### Keep phone apps small

macOS, Windows, Linux and tests use [`sqlite3`](https://pub.dev/packages/sqlite3),
which adds its own copy of SQLite to every build, including Android and iOS.
This plugin doesn't use that copy on phones. To leave it out, add this to your
app's `pubspec.yaml`, or to the root one in a pub workspace:

```yaml
hooks:
  user_defines:
    sqlite3:
      source:
        android: system
        ios: system
        default: sqlite3
```

Skip this if another package in your app, such as `drift`, uses `sqlite3` on
phones.

## Quick start with generated code

Define a model in `lib/user.dart`:

```dart
import 'package:shared_sqlite/shared_sqlite.dart';

part 'user.table.dart';

@DbTable(name: 'users')
class User {
  const User({this.id, required this.name, required this.email});

  @PrimaryKey(autoIncrement: true)
  final int? id;

  final String name;

  @DbColumn(unique: true)
  final String email;
}
```

Set the database name in `shared_sqlite_config.yaml`, next to `pubspec.yaml`:

```yaml
shared_sqlite:
  database_name: 'my_app'
  generate_native: false
```

Generate the code:

```sh
dart run build_runner build
```

Then open the database and use it:

```dart
import 'package:flutter/widgets.dart';

import 'generated/database_manager.dart';
import 'user.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Creates the tables on first launch and migrates on later ones.
  await DatabaseManager.init();
  final database = DatabaseManager.currentDatabase;

  final users = UserRepository(database);
  final id = await users.insert(
    const User(name: 'Alice', email: 'alice@example.com'),
  );
  final alice = await users.findById(id);

  final matches = await UserQueryBuilder(database)
      .nameContains('ali')
      .sortByNameAsc()
      .limit(20)
      .findAll();
}
```

See [`shared_sqlite_annotations`](https://pub.dev/packages/shared_sqlite_annotations)
for every annotation, and
[`shared_sqlite_generator`](https://pub.dev/packages/shared_sqlite_generator)
for generator options and command-line tools.

## Using SQL directly

```dart
final db = await SharedSqlite.open(
  DatabaseConfig(
    name: 'my_app',
    onCreate: ['CREATE TABLE notes (id INTEGER PRIMARY KEY, body TEXT)'],
  ),
);

await db.insert('notes', {'body': 'Hello'});
final notes = await db.query('SELECT * FROM notes');
print(notes.toMapList());

await db.close();
```

`SharedSqlite.open` returns a handle, and every operation is a method on that
handle. Close each handle you open.

### `DatabaseConfig`

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `name` | `String` | required | Database identifier/file stem: ASCII letters, digits, `_`, and `-` only |
| `version` | `int` | `1` | Schema version — increment when schema changes |
| `onCreate` | `List<String>?` | `null` | SQL statements to execute when the database is created |
| `migrations` | `Map<int, List<String>>?` | `null` | Versioned steps: `migrations[v]` upgrades version `v - 1` to `v` |
| `onUpgrade` | `List<String>?` | `null` | Statements run on every upgrade, after the applicable `migrations` |
| `onConfigure` | `List<String>?` | `null` | Single-statement PRAGMAs applied after opening/migration |
| `enableWAL` | `bool` | `true` | Request WAL on Android/iOS; web uses MEMORY journal mode |
| `enableForeignKeys` | `bool` | `true` | Enable `PRAGMA foreign_keys = ON` |
| `busyTimeout` | `int` | `5000` | Milliseconds SQLite waits for a busy database |
| `readOnly` | `bool` | `false` | Open an existing, version-matched database without write permission |
| `directory` | `String?` | `null` | Absolute native directory override; unsupported on web |
| `iosAppGroup` | `String?` | `null` | iOS App Group identifier for a shared container |

```dart
final db = await SharedSqlite.open(DatabaseConfig(
    name: 'my_app',
    version: 2,
    onCreate: [
      '''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT UNIQUE NOT NULL,
        phone TEXT
      )
      ''',
    ],
    migrations: {
      2: ['ALTER TABLE users ADD COLUMN phone TEXT'],
    },
  ),
);
```

When an existing database at version `old` is opened, every implementation
applies the same rules: steps `old + 1 .. version` run in order, then
`onUpgrade`, in one transaction with foreign keys disabled; the migration
fails (and is rolled back) if it leaves foreign key violations. Opening a
database whose version is newer than `version` throws.

`directory` and `iosAppGroup` are mutually exclusive. An App Group must be
enabled in the iOS application's entitlements; opening fails clearly when its
container is unavailable. Pass the same location to `getDatabasePath` or
`deleteDatabase` when addressing a custom-location database.

### CRUD

```dart
// Execute one DML / DDL statement — returns SQLite's affected-row count.
final affected = await db.execute(
  'UPDATE users SET name = ? WHERE id = ?',
  ['Jane', 1],
);

// SELECT — returns QueryResult
final result = await db.query(
  'SELECT * FROM users WHERE email = ?',
  ['alice@example.com'],
);
for (final row in result.toMapList()) {
  print(row['name']);
}

// INSERT — returns new row ID
final id = await db.insert('users', {
  'name': 'Alice',
  'email': 'alice@example.com',
});

// Raw INSERT — also returns the SQLite row ID
final rawId = await db.executeInsert(
  'INSERT INTO users (name, email) VALUES (?, ?)',
  ['Bob', 'bob@example.com'],
);

// UPDATE — returns rows affected
final count = await db.update(
  'users',
  {'name': 'Alice Updated'},
  where: 'id = ?',
  whereArgs: [id],
);

// DELETE — returns rows deleted
final deleted = await db.delete(
  'users',
  where: 'id = ?',
  whereArgs: [id],
);
```

`query` returns a `QueryResult` with `columns`, `rows` and `toMapList()`.

`queryTable` builds a SELECT for you:

```dart
final result = await db.queryTable(
  'users',
  columns: ['id', 'name'],
  where: 'name LIKE ?',
  whereArgs: ['A%'],
  orderBy: 'name',
  limit: 20,
);
```

To insert a row that may already exist, use `upsert`, or choose what happens on
a conflict. `update`, `insertAll`, transactions and batches take the same
argument:

```dart
final id = await db.insert(
  'users',
  {'name': 'Alice', 'email': 'alice@example.com'},
  conflictAlgorithm: ConflictAlgorithm.ignore,
);
if (id == 0) print('This email exists already.');
```

### Large results

A query returns all of its rows at once. Read a large result in pages instead:

```dart
await for (final page in db.queryPages(
  'SELECT * FROM events ORDER BY id',
  pageSize: 1000,
)) {
  for (final event in page.toMapList()) {
    print(event);
  }
}
```

Order by a unique column. Call `queryPages` on a transaction if rows may be added
or deleted meanwhile.

### Transactions

```dart
final orderCount = await db.transaction((txn) async {
  await txn.execute(
    'INSERT INTO orders (user_id, total) VALUES (?, ?)',
    [1, 50.00],
  );
  await txn.update(
    'users',
    {'order_count': 1},
    where: 'id = ?',
    whereArgs: [1],
  );
  final result = await txn.query('SELECT COUNT(*) FROM orders');
  return result.rows.single.single as int;
});
```

Generated repositories and query builders accept the transaction in place of
the database:

```dart
await db.transaction((txn) async {
  final userId = await UserRepository(txn).insert(user);
  await OrderRepository(txn).insertBatch(ordersOf(userId!));
});
```

The callback commits when it returns and rolls back if it throws. Other calls
on the same database wait until it finishes. Nested transactions are rejected.

That holds between Dart, Kotlin and Swift too. A Kotlin or Swift call waits up
to `busyTimeout` for another transaction and then fails as busy, so keep
transactions short.

### Batch

```dart
final batch = db.batch();
for (var i = 0; i < 10000; i++) {
  batch.execute('INSERT INTO events (value) VALUES (?)', [i]);
}
final results = await batch.commit();
```

The batch is one native call and one transaction. Each result matches
its operation (`int` for writes, `QueryResult` for queries).

In a transaction, create the batch with `txn.batch()`. To insert many rows into
one table, `insertAll` is shorter:

```dart
final ids = await db.insertAll('events', [
  for (var i = 0; i < 10000; i++) {'value': i},
]);
```

With generated code, use `insertBatch`, `updateBatch` and `deleteBatch` of the
repository. They also write everything or nothing.

### Reactive queries

```dart
final subscription = db
    .watch(
      'SELECT id, name FROM users ORDER BY name',
      const ['users'],
    )
    .listen((result) => print(result.toMapList()));

await subscription.cancel();
```

Generated query builders emit your models instead, without SQL:

```dart
final Stream<List<User>> adults = UserRepository(db)
    .queryBuilder()
    .ageGreaterThan(17)
    .sortByNameAsc()
    .watch();
```

Writes made through the Dart API, the generated Kotlin and Swift helpers or
`SharedSqliteManager` refresh matching watches immediately, once their
transaction commits. That includes writes from another isolate.

Watches also poll every 500 ms and emit only distinct results. Polling finds
the other changes: writes by another process, such as an iOS widget extension,
by another SQLite connection, and by triggers or cascading foreign keys. Set
`pollInterval` to change how often it runs.

### Error handling

SQLite failures throw `SharedSqliteException` on every platform. It has the
`resultCode`, the `extendedResultCode`, the statement in `sql`, and helpers
such as `isUniqueViolation`, `isNotNullViolation` and `isForeignKeyViolation`.
Bound values are never included.

```dart
try {
  await db.insert('users', {'email': 'already-used@example.com'});
} on SharedSqliteException catch (error) {
  if (error.isUniqueViolation) {
    // Tell the user the email is taken.
  } else {
    rethrow;
  }
}
```

Reading an encrypted value that this device can't decrypt throws an
`UnreadableValueException`. Trying again doesn't help, so delete the row and load
it again. Catch only this type for that: other failures can be temporary.

Mistakes in calling code throw Dart errors instead: `ArgumentError` or
`RangeError` for invalid names, versions or locations, and `StateError` for
closed handles, nested transactions or conflicting configurations.

### Utilities

```dart
// Absolute path and configured schema version are available on the handle.
final path = db.path;
final version = db.version;

// The path is deterministic even before the database is opened.
final futurePath = await SharedSqlite.getDatabasePath('my_app');
final exists = await SharedSqlite.databaseExists('my_app');
final openInThisIsolate = SharedSqlite.isOpen('my_app');

// Native custom directory, or use iosAppGroup on iOS.
final sharedPath = await SharedSqlite.getDatabasePath(
  'my_app',
  directory: '/absolute/shared/directory',
);

// Delete the database file (closes it first if open)
await SharedSqlite.deleteDatabase('my_app');

// Copy a complete SQLite file from Flutter assets when it is first needed.
final bundled = await SharedSqlite.openFromAsset(
  DatabaseConfig(name: 'catalog', readOnly: true, enableWAL: false),
  'assets/catalog.db',
);

// Shrink the file and remove the remains of deleted and overwritten rows.
await db.vacuum();

// Release every handle owned by this isolate.
await SharedSqlite.closeAll();
```

### Backup and restore

`exportBytes` returns a consistent copy of the whole database, also while
Kotlin or Swift code uses it. `importDatabase` writes it back:

```dart
final Uint8List backup = await db.exportBytes();

await db.close();
await SharedSqlite.importDatabase('my_app', backup, overwrite: true);
```

The copy is in memory as a whole. Encrypted fields stay encrypted in it, and
only the device that encrypted them can read them.

## Migrations

With generated code, each schema change adds a numbered snapshot under
`lib/generated/schemas/`. **Commit these files and never edit or delete old
ones:** they are your migration history. Dart, Kotlin and Swift all run the
same steps, so it doesn't matter which opens the database first after an
update.

- A new nullable column, or one with a default, is added in place. A new
  `NOT NULL` column without a default fails the build, because existing rows
  would have no value for it.
- Other column changes rebuild the table and copy the shared columns.
- A renamed column counts as removed and added, so **its data is lost** unless
  you copy it yourself. The build prints a warning.
- Deleting a model keeps its table and data.

Opening a database that is newer than the app throws.

### `AutoMigration`

`AutoMigration` builds the `DatabaseConfig` used by the generated
`DatabaseManager`. You normally just call `DatabaseManager.init()`; use
`createConfig` directly only when opening the database yourself.

```dart
import 'package:shared_sqlite/shared_sqlite.dart';
import 'generated/database_manager.dart';

final db = await SharedSqlite.open(AutoMigration.createConfig(
    name: DatabaseManager.defaultDatabaseName,
    schemaVersion: DatabaseManager.schemaVersion,
    onCreateStatements: DatabaseManager.onCreateStatements,
    migrations: DatabaseManager.migrations,
    ensureSchemaStatements: DatabaseManager.ensureSchemaStatements,
  ),
);
```

**Parameters:**

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `name` | `String` | required | Database name |
| `schemaVersion` | `int` | required | Current schema version |
| `onCreateStatements` | `List<String>` | required | Statements for a fresh install |
| `migrations` | `Map<int, List<String>>` | `{}` | Generated versioned steps |
| `ensureSchemaStatements` | `List<String>` | `[]` | Idempotent `CREATE ... IF NOT EXISTS` run after every upgrade |
| `enableWAL` | `bool` | `true` | WAL mode |
| `enableForeignKeys` | `bool` | `true` | Foreign key enforcement |
| `iosAppGroup` | `String?` | `null` | iOS App Group for a shared container; ignored elsewhere |

For data migrations the generator can't express, add a step yourself by
opening with a `DatabaseConfig` whose `migrations` include your SQL for that
version.

## Encrypted tables and fields

On Android and iOS, the generated code can store values encrypted. Choose a
whole table or single fields:

```dart
@DbTable(name: 'patients', encrypted: true)
class Patient {
  @PrimaryKey(autoIncrement: true)
  final int? id;

  final String fullName;
  final DateTime birthDate;

  @Encrypted(false) // stays readable, so you can search by it
  final String city;

  const Patient({
    this.id,
    required this.fullName,
    required this.birthDate,
    required this.city,
  });
}

@DbTable(name: 'notes')
class Note {
  @PrimaryKey(autoIncrement: true)
  final int? id;

  final String title;

  @Encrypted() // only this field
  final String body;

  const Note({this.id, required this.title, required this.body});
}
```

Nothing else changes: `PatientRepository`, the query builder and the generated
Kotlin and Swift helpers encrypt and decrypt for you, and so does
`shared_sqlite_http_sync`.

> **Decide before your first release. This can't be changed later.**
> A normal table or field can't become encrypted, and an encrypted one can't
> become normal. The generator stops with an error if you try. You can add
> new encrypted tables, and new encrypted fields that are nullable.

Values are encrypted with AES-256-GCM. The plugin creates a random key on the
device and protects it with the Android Keystore or the iOS Keychain.

Know the limits:

- **The key never leaves the device.** A database restored from a backup on
  another phone can't be decrypted, and reading it throws an
  `UnreadableValueException`. Don't encrypt data that exists nowhere else unless
  losing it with the phone is acceptable.
- **Keys stay readable**: the primary key and foreign keys of an encrypted table
  are not encrypted. Unique and indexed fields and those with a `defaultValue`
  can't be, so mark them with `@Encrypted(false)`.
- **No filtering or sorting** by an encrypted field, except for `null`, which is
  stored as it is. Table names, column names, the number of rows and the
  approximate length of values are visible too.
- **Raw SQL and the inspector see encrypted bytes.** In your own SQL, `batch()`
  and `db.watch()`, use `encryptRow` and `decryptRows` with
  `PatientSchema.encryptedColumns`. In Kotlin and Swift, use
  `SharedSqliteManager`'s `cipher`.
- **Web, macOS, Windows and Linux are not supported.** Writing or reading an encrypted
  value there throws an `UnsupportedError`; nothing is stored unencrypted.
- **Reading takes longer**, roughly 0.1 ms per value on older Android phones,
  outside the UI thread. Encrypt what needs it rather than everything.
- With `auto: false`, the generator doesn't track the table and can't warn you
  about a later change.

```dart
final row = await db.encryptRow({
  PatientSchema.FULL_NAME: 'Ada',
  PatientSchema.CITY: 'London',
  PatientSchema.BIRTH_DATE: birthDate.millisecondsSinceEpoch,
}, PatientSchema.encryptedColumns);
await db.insert(PatientSchema.tableName, row);
```

## Using the database from Kotlin and Swift

Turn on native generation in `shared_sqlite_config.yaml`:

```yaml
shared_sqlite:
  generate_native: true
  database_name: 'my_app'
  android:
    enabled: true
    output_path: 'android/app/src/main/kotlin/com/example/myapp/generated'
    package: 'com.example.myapp.generated'
    generate_helpers: true
  ios:
    enabled: true
    output_path: 'ios/Runner/Generated'
    generate_helpers: true
```

`build_runner` then writes a typed helper per model and a `DatabaseManager` for
each platform. On iOS, add the output folder to the Runner target once as a
synchronized folder (Xcode 16 or newer).

```kotlin
class SyncWorker(context: Context, parameters: WorkerParameters) :
    CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        DatabaseManager.init(applicationContext)
        val users = UserHelper(DatabaseManager.currentDatabase)
        users.insert(User(name = "Ada", email = "ada@example.com"))
        DatabaseManager.close()
        Result.success()
    }
}
```

```swift
DispatchQueue.global(qos: .utility).async {
  do {
    try DatabaseManager.shared.initialize()
    let users = UserHelper(databaseName: try DatabaseManager.shared.currentDatabase)
    _ = try users.insert(User(name: "Ada", email: "ada@example.com"))
  } catch {
    // Report the failure.
  }
}
```

- **Call the helpers from a background thread.** They are synchronous, and
  debug builds reject calls from the main thread.
- **Use matching settings.** Opening a name that is already open with a
  different version, migrations, location, WAL or foreign-key setting throws.
- **Report raw writes.** After writing directly to the database from
  `getDatabase` (Kotlin) or `withConnection` (Swift), call
  `SharedSqliteManager.Instance.notifyChanges("my_app", "users")` or
  `SharedSqliteManager.shared.notifyChanges(name: "my_app", tables: ["users"])`
  to refresh watches at once.
- **iOS extensions and widgets** can share the database through an App Group.
  Give both targets the entitlement and pass the same `iosAppGroup` to
  `DatabaseManager.init` in Dart and `DatabaseManager.shared.initialize` in
  Swift, or set `DatabaseConfig.iosAppGroup`.

### Shared database or method channel?

Without a shared database, native code sends its data to Flutter through a method
channel, or Flutter asks native code for it. Both sides must then be running, and
you write the messages, the conversion and the updates yourself. With a shared
database:

- **Kotlin and Swift need no Flutter engine.** A background task reads and writes
  while the app is closed, and Flutter finds the rows when it starts.
- **Both sides use the same typed models**, generated from one Dart class.
- **Changes arrive by themselves.** `watch()` emits after a native write.

Measured in profile mode with a table of 10,000 rows and five columns, as the
median of five runs:

| | Galaxy A52, Android 14 | iPhone 11, iOS 27.0.1 |
|---|---|---|
| Flutter reads 10,000 rows | **120 ms** | 44 ms |
| … through a method channel | 314 ms | 46 ms |
| Flutter reads 1,000 rows, one call each | 2,013 ms | 156 ms |
| … through a method channel | **953 ms** | **124 ms** |
| Kotlin or Swift reads 1,000 rows, one call each | 343 ms | 23 ms |
| Kotlin or Swift reads 10,000 rows as models | 99 ms | 63 ms |
| A row inserted by Kotlin or Swift reaches `watch()` in Flutter | 3.8 ms | 0.4 ms |
| Flutter inserts 10,000 rows with `insertAll` | 1,356 ms | 266 ms |
| Flutter inserts 1,000 models with 5 encrypted fields | 577 ms | 61 ms |

- **Read many rows with one call.** A single call costs 1 to 2 ms on the Android
  phone and about 0.2 ms on the iPhone, whatever it returns. For tiny, separate
  calls a method channel is faster.
- **Work on the data where you need it.** Native code that reads the database
  itself avoids the crossing altogether.

[`sqflite`](https://pub.dev/packages/sqflite) 2.4.8 with the same SQLite settings
read the 10,000 rows in 111 ms and 28 ms, and inserted 10,000 rows in a batch in
1,123 ms and 118 ms. If only Flutter uses your database, speed is no reason to
change. This package is for sharing the data with native code.

## Background isolates

Capture the root token before spawning the isolate, then initialize Flutter's
background messenger and plugin registrant inside it. The inspector remains a
root-isolate service and is not registered a second time.

```dart
final token = ServicesBinding.rootIsolateToken!;
await Isolate.run(() async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  DartPluginRegistrant.ensureInitialized();
  final db = await SharedSqlite.open(
    DatabaseConfig(
      name: 'background',
      onCreate: ['CREATE TABLE events (id INTEGER PRIMARY KEY, message TEXT)'],
    ),
  );
  await db.execute('INSERT INTO events (message) VALUES (?)', ['synced']);
  await db.close();
});
```

Import `dart:isolate`, `dart:ui` (for `DartPluginRegistrant`), and
`package:flutter/services.dart`. If initialization is omitted,
`SharedSqlite.open` reports these exact setup calls.

## Web

Download the `sqlite3.wasm` that matches the `sqlite3` version in your
`pubspec.lock` from the
[sqlite3.dart releases](https://github.com/simolus3/sqlite3.dart/releases) and
put it in your app's `web/` directory. Data is stored in IndexedDB.

If the browser rejects a write, the call throws and later writes keep failing
until the page is reloaded, which returns to the last saved data.

**Use one tab per database.** Each tab keeps its own copy in memory, so two
tabs writing to the same database can overwrite each other's changes.

## macOS, Windows and Linux

Databases are stored in a folder named after your app's executable:
`%APPDATA%\<executable>\shared_sqlite` on Windows, and
`<executable>/shared_sqlite` under `$XDG_DATA_HOME` (or `$HOME/.local/share`)
on Linux. On macOS it is `Library/Application Support/<executable>/shared_sqlite`
in the app's container, or in the home folder without the app sandbox. Renaming
the executable therefore changes the folder.

SQLite is included in your app; users don't have to install it. The first build
downloads it from the `sqlite3` package's GitHub releases and verifies its
checksum. To use another library, see the
[`sqlite3` build options](https://github.com/simolus3/sqlite3.dart/blob/main/sqlite3/doc/hook.md).

This SQLite only accepts single quotes around text: write `'active'`, not
`"active"`.

## Testing your app

Host-side Flutter tests can use a real SQLite database without an emulator or
mocks. Import the separate testing library so the FFI backend is
not part of your normal application imports:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite/shared_sqlite.dart';
import 'package:shared_sqlite/testing.dart';

late SharedSqliteFfi sqliteBackend;

setUpAll(() {
  sqliteBackend = SharedSqliteTesting.useFfi();
});

tearDownAll(() {
  sqliteBackend.dispose();
});

test('stores a user', () async {
  final db = await SharedSqlite.open(
    DatabaseConfig(
      name: 'test',
      onCreate: ['CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT)'],
    ),
  );
  final id = await db.insert('users', {'name': 'Ada'});
  expect(id, greaterThan(0));
  await db.close();
});
```

Encrypted fields work too, but the test backend only imitates the encryption.

By default each installed backend owns a fresh system temporary directory.
Pass `directory:` to keep database files at a chosen test path.

## Database Inspector

![The inspector shows the rows of a table](https://raw.githubusercontent.com/dev-nesmin/shared_sqlite/main/shared_sqlite/shared_sqlite/doc/inspector-table.png)

The Inspector is a Flutter DevTools extension bundled with this package. It is
automatically initialised on the root isolate when you call
`SharedSqlite.open(...)` in a debug build. The console prints only
`Open DevTools → shared_sqlite`; it never prints VM-service credentials.

Disable registration or just its banner before opening a database:

```dart
InspectorConnect.enabled = false;
// Or keep the inspector enabled but silence its console banner:
InspectorConnect.printBanner = false;
```

For a build-wide kill switch, pass
`--dart-define=SHARED_SQLITE_INSPECTOR=false`.

Open Flutter DevTools from VS Code, Android Studio/IntelliJ, or a browser,
enable `shared_sqlite` in the **Extensions** menu, and select its tab. You can
also check this project-level preference into your app:

```yaml
# devtools_options.yaml
extensions:
  - shared_sqlite: true
```

The extension can browse tables and views, inspect columns and indexes, export
JSON, execute SQL, and edit/delete rows. Rowid tables use their hidden rowid;
`WITHOUT ROWID` tables use the full primary-key tuple. SQL writes are opt-in,
destructive statements require confirmation, and query results are capped at
1,000 rows with a visible truncation indicator.

Run your own SQL:

![The SQL console shows the result of a query](https://raw.githubusercontent.com/dev-nesmin/shared_sqlite/main/shared_sqlite/shared_sqlite/doc/inspector-sql.png)

Look up the columns and indexes of a table:

![The columns and indexes of a table](https://raw.githubusercontent.com/dev-nesmin/shared_sqlite/main/shared_sqlite/shared_sqlite/doc/inspector-schema.png)

Edit a row:

![A dialog for changing the values of a row](https://raw.githubusercontent.com/dev-nesmin/shared_sqlite/main/shared_sqlite/shared_sqlite/doc/inspector-edit.png)

The Inspector is only active in **debug mode** (`kDebugMode`). No extensions
are registered in profile or release builds. Data travels only over the local
DevTools DDS/VM-service connection; no hosted inspector receives it. A DevTools
connection has full debug control of your application, so enable extensions
only from packages you trust.

If the tab is missing, confirm the app opened a database, check the DevTools
**Extensions** menu, and restart the app plus DevTools after dependency
upgrades. A reconnect banner appears while hot restart replaces the main
isolate.

## Security

- **Databases are not encrypted unless you ask for it.** They rely on the
  operating system's app sandbox. Mark sensitive tables or fields as
  [encrypted](#encrypted-tables-and-fields) before your first release. This
  protects the database file, not an app or phone that is already taken over.
- **Backups may include the database.** iOS backs it up by default. On Android
  it depends on your app's backup rules.
- **Pass values as arguments**, never by building SQL strings. `where`
  clauses, raw SQL, and `orderBy` in the Kotlin and Swift helpers are run as
  SQL, so don't put user input in them.

Please report vulnerabilities privately, as described in the
[security policy](https://github.com/dev-nesmin/shared_sqlite/blob/main/SECURITY.md).

## SQLite versions

Android and iOS use the SQLite version that ships with the operating system.
The oldest supported is 3.18 (Android API 26), so check
`SELECT sqlite_version()` before using newer features such as `RETURNING` or
`DROP COLUMN`.

## Troubleshooting

| Problem | What to check |
|---|---|
| No platform implementation found | Restart the app fully after adding the plugin. In a background isolate, run the setup shown above. |
| Already open with a different configuration | Every place that opens this name must use the same settings. Regenerate so the Dart, Kotlin and Swift files match. |
| Database is locked or busy | Keep transactions short, and don't open the same file with another SQLite library. |
| Opening fails on web | `web/sqlite3.wasm` is missing or doesn't match the resolved `sqlite3` version. |
| `UnreadableValueException`: an encrypted value cannot be decrypted | The database comes from another device or its key is gone. Delete those rows and load them again. |
| Encryption cannot be turned on or off | It is fixed when a column is created. Undo the change, or use a new field or table name. Run `db.vacuum()` after moving the data, so that no old text stays in the file. |
| A migration fails | Everything was rolled back. Fix the step and test by installing the new build over the old one. |

## License

[BSD 3-Clause](https://github.com/dev-nesmin/shared_sqlite/blob/main/LICENSE).

Made by [NESMIN SOFTWARE LIMITED](https://nesmin.dev), registered in England and
Wales (company number 14493897). Contact: <nesrullah@nesmin.dev>
