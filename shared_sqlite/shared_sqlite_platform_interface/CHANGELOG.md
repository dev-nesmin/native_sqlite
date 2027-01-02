## 0.4.0

- Add `UnreadableValueException` for encrypted values that can't be decrypted.
- Add `transactionExecuteInsert`, `transactionBatch` and `exportDatabase`.
- Count duplicate primary keys as `isUniqueViolation`, and add `isBusy`.

## 0.3.0

- Add `encryptValues` and `decryptValues`.

## 0.2.0

- Update to shared_sqlite 0.2.0.

## 0.1.0

- Define the shared database configuration, query result, and error contracts.
- Add platform operations for CRUD, transactions, batches, migrations, and database lifecycle management.
- Add the bridge base class shared by the FFI and JNI implementations.
- Add `externalChanges` for changes committed outside the current isolate.
