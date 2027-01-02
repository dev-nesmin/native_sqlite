## 0.4.0

- Report encrypted values that can't be decrypted as `UnreadableValueException` in Dart.
- Add `SharedSqliteManager.exportDatabase`, and run a batch in an open transaction.
- `executeInsert` returns 0 instead of an old row ID when `INSERT OR IGNORE` skipped the row.
- Insert and query with arguments faster.

## 0.3.0

- Add `SharedSqliteCipher`, which encrypts field values with a key kept in the Keychain.

## 0.2.0

- Update to shared_sqlite 0.2.0.
- Let Swift code listen for committed changes with `addChangeListener`.

## 0.1.0

- Add the iOS system SQLite backend with Swift and Flutter sharing the same connection.
- Support migrations, typed SQL values, transactions, batches, and generated native helpers.
- Call Swift directly from Dart through FFIgen bindings instead of a method channel.
- Report changes committed by Swift code to Flutter immediately.
