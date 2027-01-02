## 0.4.0

- **Breaking:** reading an encrypted value that can't be decrypted throws an `UnreadableValueException` instead of a `PlatformException`, so you can tell it from temporary failures.
- Add `SharedSqliteDatabase.vacuum()`, which shrinks the file and removes the remains of deleted and overwritten rows.

## 0.3.0

- Encrypted tables and fields on Android and iOS, with `@DbTable(encrypted: true)` and `@Encrypted()`. Encryption can't be turned on or off for an existing table or field. See the README for the limits.
- Add `encryptRow`, `encryptRows` and `decryptRows` for your own SQL.
- Add `SharedSqliteExecutor`, which the database and a transaction implement, so that generated repositories work in transactions.
- Add `insertAll`, and `upsert` in transactions.

## 0.2.0

- **Breaking:** require `sqlite3` 3.9.2 or newer. Web apps must replace `web/sqlite3.wasm` with the file that matches the `sqlite3` version in their `pubspec.lock`.
- **Breaking:** Windows and Linux apps now include SQLite. A `sqlite3.dll` next to the executable and `open.overrideFor` are no longer used; choose another library with the `sqlite3` build options.
- **Breaking:** on Windows, Linux and in host tests, text in SQL needs single quotes; `"active"` is no longer accepted as text.
- Linux users no longer need to install SQLite.
- The README shows how to leave the unused SQLite copy out of Android and iOS apps.
- New logo.

## 0.1.0

- Add database handles with parameterized SQL, CRUD, interactive transactions, and batch operations.
- Support versioned migrations and shared connections between Flutter and native Android and iOS code.
- Add a web backend and a bundled Flutter DevTools database inspector extension.
- Refresh `watch()` queries as soon as Kotlin, Swift or another isolate commits a change.
