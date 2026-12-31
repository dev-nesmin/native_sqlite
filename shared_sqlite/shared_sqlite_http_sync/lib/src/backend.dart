import 'package:shared_sqlite/shared_sqlite.dart';

/// Runs the syncs of one database.
abstract interface class SyncBackend {
  /// Starts automatic syncs with [plan], replacing an earlier one.
  Future<void> start(SharedSqliteDatabase database, Map<String, Object?> plan);

  /// Sends changes and fetches the server's. An [automatic] sync, which the
  /// user didn't ask for, respects `wifiOnly`.
  Future<void> sync(String name, {required bool automatic});

  /// Ends automatic syncs and forgets the plan with its tokens.
  Future<void> stop(String name);

  /// The access and refresh token in use, which may have been renewed.
  Future<(String, String?)?> tokens(String name);
}
