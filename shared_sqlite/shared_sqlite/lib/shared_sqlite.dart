/// Cross-platform SQLite handles, transactions, generated-code annotations,
/// and the debug-only DevTools inspector connection.
library;

export 'package:shared_sqlite_annotations/shared_sqlite_annotations.dart';
export 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart'
    show
        DatabaseConfig,
        SharedSqliteException,
        QueryResult,
        TypedRow,
        UnreadableValueException;

export 'src/auto_migration.dart';
export 'src/codec.dart';
export 'src/desktop/shared_sqlite_desktop_stub.dart'
    if (dart.library.io) 'src/desktop/shared_sqlite_desktop.dart';
export 'inspector_protocol.dart';
export 'src/inspector_connect.dart' show InspectorConnect;
export 'src/shared_sqlite.dart';
export 'src/uuid.dart';
