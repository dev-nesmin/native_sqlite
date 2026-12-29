# iOS implementation example

Applications should depend on `shared_sqlite`, which selects this iOS
implementation automatically. Open a handle with
`SharedSqlite.open(DatabaseConfig(name: 'app'))`; generated Swift helpers can
use `SharedSqliteManager.shared` from background tasks and App Group
extensions.
