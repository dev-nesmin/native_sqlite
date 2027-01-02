## 0.4.0

- Report encrypted values that can't be decrypted as `UnreadableValueException` in Dart.
- Add `SharedSqliteManager.exportDatabase`, and run a batch in an open transaction.
- `executeInsert` returns 0 instead of throwing when `INSERT OR IGNORE` skipped the row.

## 0.3.0

- Add `SharedSqliteCipher`, which encrypts field values with a key protected by the Android Keystore.

## 0.2.0

- Update to shared_sqlite 0.2.0.
- Fix `CREATE TRIGGER` being rejected as more than one statement.
- Let Kotlin code listen for committed changes with `addChangeListener`.

## 0.1.0

- Add the Android system SQLite backend with Kotlin and Flutter sharing the same connection.
- Support migrations, typed SQL values, transactions, batches, and generated native helpers.
- Call Kotlin directly from Dart through JNIgen bindings instead of a method channel.
- Report changes committed by Kotlin code to Flutter immediately.
