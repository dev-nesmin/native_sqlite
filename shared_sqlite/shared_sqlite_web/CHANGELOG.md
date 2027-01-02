## 0.4.0

- Support database export, batches in transactions and raw inserts in transactions.
- `executeInsert` returns 0 when `INSERT OR IGNORE` skipped the row.

## 0.3.0

- Encrypted fields are not supported on the web and throw an `UnsupportedError`.

## 0.2.0

- **Breaking:** require `sqlite3` 3.9.2 or newer. Replace `web/sqlite3.wasm` with the file that matches the `sqlite3` version in your `pubspec.lock`. Existing data is kept.
- Store all writes of a call in one IndexedDB transaction.
- Report writes that the browser cancels after accepting them, for example when storage is full.
- Return text containing NUL characters in full.

## 0.1.0

- Add the SQLite WebAssembly backend with IndexedDB persistence.
- Support migrations, typed SQL values, transactions, batches, and database lifecycle operations.
