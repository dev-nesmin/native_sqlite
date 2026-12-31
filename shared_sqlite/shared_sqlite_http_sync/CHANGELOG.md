## 0.2.0

- Sync tables with a REST API in both directions, from Dart, Kotlin and Swift writes.
- Send changes in the background with WorkManager on Android and BackgroundTasks on iOS.
- Set up tables from generated models with `SyncTable.of`, or by name.
- Shape requests with `params`, `rootProperty`, `createMethod` and `updateMethod`.
- Support shared and server-assigned ids, foreign keys, paging, incremental fetches, batches, conflicts and token renewal.
