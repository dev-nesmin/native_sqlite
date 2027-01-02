## 0.4.0

- Add `HttpSync.stopDatabase` and `HttpSync.resetDatabase`, which stop and forget a sync without starting it first.
- Support macOS, where the sync runs while the app is open.

## 0.3.0

- Sync encrypted fields on Android and iOS: they are decrypted before sending and encrypted when fetched.

## 0.2.0

- Sync tables with a REST API in both directions, from Dart, Kotlin and Swift writes.
- Send changes in the background with WorkManager on Android and BackgroundTasks on iOS.
- Set up tables from generated models with `SyncTable.of`, or by name.
- Shape requests with `params`, `rootProperty`, `createMethod` and `updateMethod`.
- Support shared and server-assigned ids, foreign keys, paging, incremental fetches, batches, conflicts and token renewal.
