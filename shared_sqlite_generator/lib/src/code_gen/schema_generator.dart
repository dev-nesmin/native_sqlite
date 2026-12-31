import 'package:shared_sqlite_generator/src/helpers/naming.dart';
import 'package:shared_sqlite_generator/src/helpers/schema_snapshot_helper.dart';
import 'package:shared_sqlite_generator/src/helpers/type_utils.dart';
import 'package:shared_sqlite_generator/src/models/column_info.dart';
import 'package:shared_sqlite_generator/src/models/table_info.dart';
import 'package:shared_sqlite_generator/src/sql/schema_sql.dart';

/// Generates table schema code.
class SchemaGenerator {
  /// Generates the schema class for a table.
  String generate(TableInfo table) {
    final buffer = StringBuffer();
    final snapshot = SchemaSnapshotHelper.createSnapshot(table, 0);

    buffer.writeln('/// Generated table schema for [${table.dartName}].');
    buffer.writeln('///');
    buffer.writeln(
      '/// Regenerate with `flutter pub run build_runner build` after changing the model.',
    );
    buffer.writeln('abstract class ${table.schemaClassName} {');
    buffer.writeln(
      '  static const String tableName = ${_dartString(table.sqlName)};',
    );
    buffer.writeln();

    // Generate CREATE TABLE SQL
    buffer.writeln(
      '  static const String createTableSql = '
      '${_dartString(SchemaSql.createTable(snapshot))};',
    );

    // Generate index SQL if any
    if (table.hasIndexes) {
      buffer.writeln();
      buffer.writeln('  static const List<String> indexSql = [');
      for (final sql in SchemaSql.createIndexes(snapshot)) {
        buffer.writeln('    ${_dartString(sql)},');
      }
      buffer.writeln('  ];');
    }

    // Generate column name constants
    buffer.writeln();
    buffer.writeln('  // Column names');
    for (final column in table.columns) {
      final constantName = NamingUtils.getColumnConstantName(column.dartName);
      buffer.writeln(
        '  static const String $constantName = '
        '${_dartString(column.sqlName)};',
      );
    }

    _writeSync(buffer, table);
    buffer.writeln('}');

    return buffer.toString();
  }

  /// Writes what `SyncTable.of` in shared_sqlite_http_sync needs to know. A
  /// record of core types, so that models don't depend on that package.
  void _writeSync(StringBuffer buffer, TableInfo table) {
    buffer.writeln();
    buffer.writeln('  /// Describes this table to `shared_sqlite_http_sync`.');
    buffer.writeln(
      '  static const ({String table, Map<String, String> types}) sync = (',
    );
    buffer.writeln('    table: tableName,');
    buffer.writeln('    types: {');
    for (final column in table.nonPrimaryColumns) {
      if (_syncType(column) case final type?) {
        buffer.writeln("      ${_dartString(column.sqlName)}: '$type',");
      }
    }
    buffer.writeln('    },');
    buffer.writeln('  );');
  }

  /// The `SyncType` name for values that JSON represents differently than the
  /// database, or null.
  String? _syncType(ColumnInfo column) {
    if (column.hasConverter) return null;
    if (column.isJsonField) return 'json';
    if (TypeUtils.isBool(column.dartType)) return 'boolean';
    if (TypeUtils.isDateTime(column.dartType)) return 'dateTime';
    return null;
  }

  String _dartString(String value) {
    final escaped = value
        .replaceAll('\\', '\\\\')
        .replaceAll("'", "\\'")
        .replaceAll(r'$', r'\$');
    return "'$escaped'";
  }
}
