## 0.4.0

- Update to shared_sqlite 0.4.0.
- Dart repositories have `updatePartial`, which updates only some columns.
- Query builders have an `In` filter for each text, number, date, duration and enum field, and `anyOf` for filters of which one has to match.
- Kotlin and Swift helpers have `upsert`.
- Regenerate your code after updating.
- Correct the setup commands in the README.

## 0.3.0

- Generate Dart, Kotlin and Swift code for encrypted tables and fields.
- Reject turning encryption on or off for an existing table or field.
- **Breaking:** the `database` field of repositories is now a `SharedSqliteExecutor`. Repositories and query builders accept a transaction as well as the database.
- Query builders have `watch()`, and `sum`, `avg`, `min` and `max` methods for number fields (`min` and `max` for `DateTime`).
- Repositories have `insertBatch`, `updateBatch`, `deleteBatch` and `upsert`.
- Regenerate your code after updating.

## 0.2.0

- Generate `XxxSchema.sync`, which sets up a table in shared_sqlite_http_sync.
- Update to shared_sqlite 0.2.0.

## 0.1.0

- Generate table schemas, typed repositories, query builders, and database managers from annotated Dart models.
- Generate versioned migration snapshots and optional Kotlin and Swift database helpers.
