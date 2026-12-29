# Platform-interface example

App authors should use `package:shared_sqlite/shared_sqlite.dart` instead of
depending on this package directly. Platform implementers extend
`SharedSqlitePlatform`, implement the database operations, and register their
instance with `SharedSqlitePlatform.instance`.
