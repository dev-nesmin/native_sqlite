# Android implementation example

Applications should depend on `shared_sqlite`, which selects this Android
implementation automatically. Open a handle with
`SharedSqlite.open(DatabaseConfig(name: 'app'))`; generated Kotlin helpers can
use `SharedSqliteManager` to access the same database from WorkManager,
services, or widgets on a background thread.
