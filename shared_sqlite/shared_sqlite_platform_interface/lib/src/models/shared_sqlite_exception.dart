import 'package:flutter/services.dart';

/// A SQLite engine error reported consistently by every shared_sqlite backend.
///
/// [sql] contains the statement shape only. Bound parameter values are never
/// included, so this exception can be logged without disclosing user data.
final class SharedSqliteException implements Exception {
  /// Creates a structured SQLite exception.
  const SharedSqliteException({
    required this.resultCode,
    required this.extendedResultCode,
    required this.message,
    this.sql,
  });

  /// The primary SQLite result code (the low byte of [extendedResultCode]).
  final int resultCode;

  /// The extended SQLite result code.
  final int extendedResultCode;

  /// SQLite's diagnostic message, without bound parameter values.
  final String message;

  /// The SQL statement that failed, when known.
  final String? sql;

  /// Whether this is any `SQLITE_CONSTRAINT` error.
  bool get isConstraintViolation => resultCode == 19;

  /// Whether a UNIQUE or PRIMARY KEY constraint rejected the operation.
  ///
  /// Android reports both as UNIQUE; other platforms have separate codes for
  /// primary keys and row IDs.
  bool get isUniqueViolation =>
      const {2067, 1555, 2579}.contains(extendedResultCode);

  /// Whether a NOT NULL constraint rejected the operation.
  bool get isNotNullViolation => extendedResultCode == 1299;

  /// Whether a FOREIGN KEY constraint rejected the operation.
  bool get isForeignKeyViolation => extendedResultCode == 787;

  /// Whether another connection kept the database locked for too long.
  bool get isBusy => resultCode == 5;

  /// Whether SQLite rejected invalid SQL syntax.
  bool get isSyntaxError => resultCode == 1;

  /// Converts the structured error details sent over a Flutter method channel.
  factory SharedSqliteException.fromPlatformException(
    PlatformException error, {
    String? sql,
  }) {
    final details = error.details;
    final map = details is Map ? details : const <Object?, Object?>{};
    final extended = map['extendedCode'];
    final primary = map['code'];
    final extendedCode = extended is int
        ? extended
        : primary is int
        ? primary
        : 1;
    return SharedSqliteException(
      resultCode: primary is int ? primary : extendedCode & 0xff,
      extendedResultCode: extendedCode,
      message: error.message ?? 'SQLite operation failed',
      sql: map['sql'] is String ? map['sql'] as String : sql,
    );
  }

  @override
  String toString() {
    final statement = sql == null ? '' : '\n  SQL: $sql';
    return 'SharedSqliteException($extendedResultCode): $message$statement';
  }
}
