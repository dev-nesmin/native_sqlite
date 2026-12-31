/// Keeps `shared_sqlite` tables in sync with a REST API.
library;

export 'src/config.dart';
export 'src/http_sync.dart' show HttpSync, HttpSyncFailure, HttpSyncStatus;
