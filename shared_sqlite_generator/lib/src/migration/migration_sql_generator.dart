import 'package:shared_sqlite_generator/src/models/schema_snapshot.dart';
import 'package:shared_sqlite_generator/src/sql/schema_sql.dart';
import 'package:shared_sqlite_generator/src/sql/sql_identifier.dart';

/// SQL that migrates one table between two schema versions.
class TableMigration {
  const TableMigration({
    required this.sql,
    required this.summary,
    this.warnings = const [],
  });

  final List<String> sql;
  final String summary;

  /// Consequences worth surfacing at build time (e.g. dropped column data).
  final List<String> warnings;

  Map<String, dynamic> toJson() => {
    'sql': sql,
    'summary': summary,
    if (warnings.isNotEmpty) 'warnings': warnings,
  };
}

/// A schema change that cannot be migrated safely on existing databases.
class MigrationException implements Exception {
  MigrationException(this.message, {required this.todo});

  final String message;

  /// How to change the model so that it can be migrated.
  final String todo;

  @override
  String toString() => 'MigrationException: $message';
}

/// Generates the SQL that brings an existing table to a new schema.
///
/// Statements run inside the platform's migration transaction with foreign
/// keys disabled (see `DatabaseConfig.migrations`), following SQLite's
/// recommended procedure for schema changes ALTER TABLE can't express.
/// Every CREATE statement comes from [SchemaSql], so a migrated table is
/// identical to a freshly created one.
class MigrationSqlGenerator {
  MigrationSqlGenerator._();

  /// A table added in this version.
  static TableMigration createTable(TableSchemaSnapshot table) {
    return TableMigration(
      sql: [SchemaSql.createTable(table), ...SchemaSql.createIndexes(table)],
      summary: 'Created table',
    );
  }

  /// A table whose schema changed from [previous] to [current].
  ///
  /// Throws [MigrationException] when existing rows could not satisfy the
  /// new schema: a new NOT NULL column without a default, a new unique column
  /// that would get the same default in every row, or a column that was
  /// encrypted and no longer is, or the other way around.
  static TableMigration changeTable(
    TableSchemaSnapshot previous,
    TableSchemaSnapshot current,
  ) {
    final table = current.tableName;
    final oldColumns = {for (final c in previous.columns) c.name: c};
    final newColumns = {for (final c in current.columns) c.name: c};

    _rejectEncryptionChanges(table, oldColumns, current.columns);

    final added = [
      for (final c in current.columns)
        if (!oldColumns.containsKey(c.name)) c,
    ];
    final removed = [
      for (final c in previous.columns)
        if (!newColumns.containsKey(c.name)) c.name,
    ];
    final modified = [
      for (final c in current.columns)
        if (oldColumns[c.name] case final old? when _columnChanged(old, c))
          c.name,
    ];

    final summary = <String>[
      if (added.isNotEmpty)
        'Added columns: ${added.map((c) => c.name).join(', ')}',
      if (removed.isNotEmpty) 'Removed columns: ${removed.join(', ')}',
      if (modified.isNotEmpty) 'Changed columns: ${modified.join(', ')}',
    ];
    final warnings = <String>[
      if (removed.isNotEmpty)
        '$table: data in removed column(s) ${removed.join(', ')} is deleted. '
            'A renamed column is treated as removed + added.',
      for (final name in modified)
        if (oldColumns[name]!.nullable &&
            !newColumns[name]!.nullable &&
            newColumns[name]!.defaultValue == null)
          '$table.$name became NOT NULL: the migration fails on devices '
              'where it contains NULL values.'
        else if (_nullsNeedDefault(oldColumns[name]!, newColumns[name]!) &&
            _isUnique(newColumns[name]!))
          '$table.$name became NOT NULL: the migration fails on devices '
              'where it contains several NULL values, because they all get '
              'the default of a UNIQUE column.',
    ];

    _rejectRepeatedUniqueValues(current, added);

    final canAlter =
        removed.isEmpty && modified.isEmpty && added.every(_canAddColumn);

    final sql = <String>[];
    if (canAlter) {
      for (final column in added) {
        sql.add(_addColumn(table, column));
      }
      final indexChanges = _indexChanges(previous, current);
      sql.addAll(indexChanges.sql);
      summary.addAll(indexChanges.summary);
    } else {
      for (final column in added) {
        if (!column.nullable &&
            column.defaultValue == null &&
            !(column.primaryKey && column.autoIncrement)) {
          if (column.isEncrypted) {
            throw MigrationException(
              'Cannot add the encrypted NOT NULL column '
              '"$table.${column.name}" to an existing table: existing rows '
              'would have no value for it.',
              todo: 'Make the new field nullable.',
            );
          }
          throw MigrationException(
            'Cannot add NOT NULL column "$table.${column.name}" without a '
            'default value: existing rows would have no value for it. Make it '
            'nullable or give it a defaultValue in @DbColumn.',
            todo: 'Make the new column nullable or give it a defaultValue.',
          );
        }
      }
      sql.addAll(_rebuildTable(current, oldColumns));
      summary.add('Rebuilt table');
    }

    return TableMigration(
      sql: sql,
      summary: summary.isEmpty ? 'Schema updated' : summary.join('; '),
      warnings: warnings,
    );
  }

  /// A table whose model was removed (or unmanaged) and is managed again.
  ///
  /// Databases that had the table still have it with its [last] schema, while
  /// databases created in the meantime don't have it. Creating the last schema
  /// where it is missing lets the same step upgrade both.
  static TableMigration restoreTable(
    TableSchemaSnapshot last,
    TableSchemaSnapshot current, {
    required bool changed,
  }) {
    final change = changed ? changeTable(last, current) : null;
    return TableMigration(
      sql: [
        SchemaSql.createTable(last, ifNotExists: true),
        ...SchemaSql.createIndexes(last, ifNotExists: true),
        ...?change?.sql,
      ],
      summary: ['Restored table', ?change?.summary].join('; '),
      warnings: change?.warnings ?? const [],
    );
  }

  /// SQL can neither encrypt nor decrypt the values that devices already
  /// store, nor convert encrypted ones to another type.
  static void _rejectEncryptionChanges(
    String table,
    Map<String, ColumnSchemaSnapshot> previous,
    List<ColumnSchemaSnapshot> current,
  ) {
    String names(
      bool Function(ColumnSchemaSnapshot old, ColumnSchemaSnapshot now) test,
    ) => [
      for (final column in current)
        if (previous[column.name] case final old? when test(old, column))
          '"$table.${column.name}"',
    ].join(', ');

    final encrypted = names((old, now) => !old.isEncrypted && now.isEncrypted);
    if (encrypted.isNotEmpty) {
      throw MigrationException(
        'Encryption cannot be turned on for existing column(s) $encrypted. '
        'It is decided when a column is created and cannot change later.',
        todo:
            'Remove the encryption again, or add a new encrypted field or '
            'table under another name.',
      );
    }
    final decrypted = names((old, now) => old.isEncrypted && !now.isEncrypted);
    if (decrypted.isNotEmpty) {
      throw MigrationException(
        'Encryption cannot be turned off for existing column(s) $decrypted. '
        'It is decided when a column is created and cannot change later.',
        todo:
            'Keep the encryption, or add a new field or table under another '
            'name.',
      );
    }
    final converted = names(
      (old, now) => now.isEncrypted && old.type != now.type,
    );
    if (converted.isNotEmpty) {
      throw MigrationException(
        'The type of encrypted column(s) $converted cannot change, because '
        'SQLite cannot convert encrypted values.',
        todo: 'Keep the type, or add a new field under another name.',
      );
    }
  }

  /// Existing rows all get the same value in an added column, unless its
  /// default is random. That can't satisfy a UNIQUE constraint or index once
  /// a table has two rows.
  static void _rejectRepeatedUniqueValues(
    TableSchemaSnapshot current,
    List<ColumnSchemaSnapshot> added,
  ) {
    final repeated = {
      for (final column in added)
        if (_repeatsDefault(column)) column.name,
    };
    final conflicts = {
      for (final column in added)
        if (repeated.contains(column.name) && _isUnique(column)) column.name,
      for (final index in current.indexes)
        if (index.unique && index.columns.every(repeated.contains))
          ...index.columns,
    };
    if (conflicts.isEmpty) return;
    final names = conflicts
        .map((name) => '"${current.tableName}.$name"')
        .join(', ');
    throw MigrationException(
      'Cannot add unique column(s) $names with a default value: all existing '
      'rows would get the same value. Make the column nullable without a '
      'defaultValue, or add it without the unique constraint.',
      todo:
          'Make the new column nullable without a defaultValue, or remove '
          'the unique constraint.',
    );
  }

  static bool _repeatsDefault(ColumnSchemaSnapshot column) {
    final value = column.defaultValue?.trim().toLowerCase();
    if (value == null || value == 'null') return false;
    // random() and randomblob() are evaluated for each row.
    return !(value.startsWith('(') && value.contains('random'));
  }

  /// Whether SQLite requires distinct stored values. An INTEGER PRIMARY KEY
  /// is numbered automatically and never uses its default.
  static bool _isUnique(ColumnSchemaSnapshot column) =>
      column.unique ||
      (column.primaryKey && column.type.toUpperCase() != 'INTEGER');

  static bool _nullsNeedDefault(
    ColumnSchemaSnapshot before,
    ColumnSchemaSnapshot after,
  ) => before.nullable && !after.nullable && after.defaultValue != null;

  static bool _columnChanged(ColumnSchemaSnapshot a, ColumnSchemaSnapshot b) {
    return a.type != b.type ||
        a.nullable != b.nullable ||
        a.primaryKey != b.primaryKey ||
        a.autoIncrement != b.autoIncrement ||
        a.unique != b.unique ||
        a.defaultValue != b.defaultValue ||
        a.foreignKey != b.foreignKey ||
        a.foreignKeyOnDelete != b.foreignKeyOnDelete ||
        a.foreignKeyOnUpdate != b.foreignKeyOnUpdate;
  }

  /// SQLite's ALTER TABLE ADD COLUMN can't add PRIMARY KEY, UNIQUE or
  /// REFERENCES columns, NOT NULL columns without a default, nor (when the
  /// table has rows) columns with a non-constant default.
  static bool _canAddColumn(ColumnSchemaSnapshot column) {
    return !column.primaryKey &&
        !column.unique &&
        column.foreignKey == null &&
        (column.nullable || column.defaultValue != null) &&
        _hasConstantDefault(column);
  }

  static bool _hasConstantDefault(ColumnSchemaSnapshot column) {
    final value = column.defaultValue?.trim().toUpperCase() ?? '';
    return !value.startsWith('(') && !_currentTimeKeywords.contains(value);
  }

  static const _currentTimeKeywords = {
    'CURRENT_TIME',
    'CURRENT_DATE',
    'CURRENT_TIMESTAMP',
  };

  /// [defaultValue] as an expression for a SELECT. A DEFAULT clause reads a
  /// bare or double-quoted name as a string, a SELECT reads it as a column.
  static String _defaultExpression(String defaultValue) {
    final value = defaultValue.trim();
    final String text;
    if (RegExp(r'^"(?:[^"]|"")*"$').hasMatch(value)) {
      text = value.substring(1, value.length - 1).replaceAll('""', '"');
    } else if (RegExp(r'^[A-Za-z_]\w*$').hasMatch(value) &&
        !_currentTimeKeywords.contains(value.toUpperCase()) &&
        !const {'NULL', 'TRUE', 'FALSE'}.contains(value.toUpperCase())) {
      text = value;
    } else {
      return value;
    }
    return "'${text.replaceAll("'", "''")}'";
  }

  static String _addColumn(String table, ColumnSchemaSnapshot column) {
    final parts = [
      'ALTER TABLE ${quoteSqlIdentifier(table)} ADD COLUMN '
          '${quoteSqlIdentifier(column.name)} ${column.type}',
    ];
    if (!column.nullable) parts.add('NOT NULL');
    if (column.defaultValue != null) {
      parts.add('DEFAULT ${column.defaultValue}');
    }
    return parts.join(' ');
  }

  /// SQLite's 12-step table rebuild: create the new shape, copy the columns
  /// both versions share, swap the tables and recreate the indexes (which
  /// are dropped with the old table). NULLs in a column that became NOT NULL
  /// are replaced with its default.
  static List<String> _rebuildTable(
    TableSchemaSnapshot current,
    Map<String, ColumnSchemaSnapshot> previousColumns,
  ) {
    final table = current.tableName;
    final temp = '${table}_new';
    final shared = [
      for (final c in current.columns)
        if (previousColumns.containsKey(c.name)) c,
    ];
    final names = shared.map((c) => quoteSqlIdentifier(c.name)).join(', ');
    final values = [
      for (final c in shared)
        if (_nullsNeedDefault(previousColumns[c.name]!, c))
          'COALESCE(${quoteSqlIdentifier(c.name)}, '
              '${_defaultExpression(c.defaultValue!)})'
        else
          quoteSqlIdentifier(c.name),
    ].join(', ');
    return [
      SchemaSql.createTable(current, name: temp),
      if (shared.isNotEmpty)
        'INSERT INTO ${quoteSqlIdentifier(temp)} ($names) '
            'SELECT $values FROM ${quoteSqlIdentifier(table)}',
      'DROP TABLE ${quoteSqlIdentifier(table)}',
      'ALTER TABLE ${quoteSqlIdentifier(temp)} '
          'RENAME TO ${quoteSqlIdentifier(table)}',
      ...SchemaSql.createIndexes(current),
    ];
  }

  static ({List<String> sql, List<String> summary}) _indexChanges(
    TableSchemaSnapshot previous,
    TableSchemaSnapshot current,
  ) {
    String signature(IndexSchemaSnapshot i) =>
        '${i.unique}:${i.columns.join(',')}';
    final before = {
      for (final i in previous.indexes)
        SchemaSql.indexName(previous.tableName, i): i,
    };
    final after = {
      for (final i in current.indexes)
        SchemaSql.indexName(current.tableName, i): i,
    };

    final sql = <String>[];
    final summary = <String>[];
    for (final MapEntry(key: name, value: index) in before.entries) {
      final replacement = after[name];
      if (replacement == null || signature(replacement) != signature(index)) {
        sql.add('DROP INDEX IF EXISTS ${quoteSqlIdentifier(name)}');
        summary.add('Dropped index $name');
      }
    }
    for (final MapEntry(key: name, value: index) in after.entries) {
      final existing = before[name];
      if (existing == null || signature(existing) != signature(index)) {
        sql.add(SchemaSql.createIndex(current.tableName, index));
        summary.add('Created index $name');
      }
    }
    return (sql: sql, summary: summary);
  }
}
