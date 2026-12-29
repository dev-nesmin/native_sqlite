# shared_sqlite_platform_interface

Platform interface for the `shared_sqlite` plugin. This package defines the abstract API that all platform implementations must satisfy.

You do **not** depend on this package directly in your app — it is used internally by `shared_sqlite_android`, `shared_sqlite_ios`, and `shared_sqlite_web`.

---

## Purpose

This package follows the [federated plugin](https://docs.flutter.dev/packages-and-plugins/developing-packages#federated-plugins) pattern. It contains:

- `SharedSqlitePlatform` — the abstract base class all platform implementations extend
- Shared method signatures for open/close, CRUD, interactive transaction
  operations, one-call batches, database deletion, and schema inspection

---

## For platform implementors

Extend `SharedSqlitePlatform` and register your implementation:

```dart
class MyPlatformSqlite extends SharedSqlitePlatform {
  static void registerWith() {
    SharedSqlitePlatform.instance = MyPlatformSqlite();
  }

  @override
  Future<String> openDatabase(DatabaseConfig config) async { ... }

  @override
  Future<QueryResult> query(
    String databaseName,
    String sql,
    List<Object?>? arguments,
  ) async { ... }

  // implement remaining methods ...
}
```

---

## Related packages

| Package | Role |
|---------|------|
| [`shared_sqlite`](https://pub.dev/packages/shared_sqlite) | Main package — app-facing API |
| [`shared_sqlite_android`](https://pub.dev/packages/shared_sqlite_android) | Android implementation |
| [`shared_sqlite_ios`](https://pub.dev/packages/shared_sqlite_ios) | iOS implementation |
| [`shared_sqlite_web`](https://pub.dev/packages/shared_sqlite_web) | Web implementation |
