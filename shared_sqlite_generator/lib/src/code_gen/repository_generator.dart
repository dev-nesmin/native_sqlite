import 'package:shared_sqlite_generator/src/helpers/type_utils.dart';
import 'package:shared_sqlite_generator/src/models/table_info.dart';
import 'package:shared_sqlite_generator/src/sql/sql_identifier.dart';

/// Generates repository code for database operations.
class RepositoryGenerator {
  /// Generates the repository class for a table.
  String generate(TableInfo table) {
    final buffer = StringBuffer();

    buffer.writeln('/// Generated repository for [${table.dartName}].');
    buffer.writeln('///');
    buffer.writeln(
      '/// Regenerate with `flutter pub run build_runner build` after changing the model.',
    );
    buffer.writeln('class ${table.repositoryClassName} {');
    buffer.writeln('  /// The database, or the transaction to work in.');
    buffer.writeln('  final SharedSqliteExecutor database;');
    buffer.writeln();

    buffer.writeln('  const ${table.repositoryClassName}(this.database);');

    buffer.writeln();

    // Insert method
    _generateInsertMethod(buffer, table);
    buffer.writeln();

    if (table.hasPrimaryKey) {
      _generateBatchMethods(buffer, table);
      _generateUpsertMethod(buffer, table);
    }

    // Find by ID method (if primary key exists)
    if (table.hasPrimaryKey) {
      _generateFindByIdMethod(buffer, table);
      buffer.writeln();
    }

    // Find all method
    _generateFindAllMethod(buffer, table);
    buffer.writeln();

    // Update method
    if (table.hasPrimaryKey) {
      _generateUpdateMethod(buffer, table);
      buffer.writeln();
      _generateUpdatePartialMethod(buffer, table);
    }

    // Delete method
    if (table.hasPrimaryKey) {
      _generateDeleteMethod(buffer, table);
      buffer.writeln();
    }

    // Delete all method
    _generateDeleteAllMethod(buffer, table);
    buffer.writeln();

    // Count method
    _generateCountMethod(buffer, table);
    buffer.writeln();

    // Query method
    _generateQueryMethod(buffer, table);

    buffer.writeln('}');

    return buffer.toString();
  }

  void _openValues(StringBuffer buffer, TableInfo table) {
    buffer.writeln(
      table.encryptedColumns.isEmpty
          ? '      {'
          : '      await database.encryptRow({',
    );
  }

  void _closeValues(StringBuffer buffer, TableInfo table) {
    buffer.writeln(
      table.encryptedColumns.isEmpty
          ? '      },'
          : '      }, ${table.schemaClassName}.encryptedColumns),',
    );
  }

  void _writeInsertValues(
    StringBuffer buffer,
    TableInfo table, {
    String uuid = 'primaryKeyValue',
  }) {
    // UUID primary keys are inserted; SQLite assigns a null
    // auto-increment key.
    for (final column in table.columns) {
      String value;
      if (column.isAutoIncrement) {
        // Without a nullable field there is no way to leave the key out.
        if (!column.typeDisplayName.endsWith('?')) continue;
        value = '?entity.${column.dartName}';
      } else if (column.isPrimaryKey && column.useLocalUuid) {
        value = uuid;
      } else {
        value = column.serializeExpression('entity.${column.dartName}');
      }
      buffer.writeln("        '${column.sqlName}': $value,");
    }
  }

  /// Generates the insert method.
  void _generateInsertMethod(StringBuffer buffer, TableInfo table) {
    String returnType;
    if (table.hasPrimaryKey) {
      if (table.primaryKey!.useLocalUuid) {
        returnType = 'Future<String>';
      } else {
        returnType = 'Future<${table.primaryKey!.typeDisplayName}>';
      }
    } else {
      returnType = 'Future<int>';
    }

    buffer.writeln('  /// Inserts a new ${table.dartName} into the database.');
    buffer.writeln('  /// Returns the ID of the inserted row.');
    buffer.writeln('  $returnType insert(${table.dartName} entity) async {');

    final pk = table.primaryKey;
    if (pk != null && pk.useLocalUuid) {
      buffer.writeln(
        '    final primaryKeyValue = entity.${pk.dartName} ?? SharedSqliteUuid.generate();',
      );
    }

    final insertPrefix = pk != null && !pk.isAutoIncrement
        ? '    await'
        : '    final rowId = await';
    buffer.writeln('$insertPrefix database.insert(');
    buffer.writeln("      '${table.sqlName}',");
    _openValues(buffer, table);

    _writeInsertValues(buffer, table);

    _closeValues(buffer, table);
    buffer.writeln('    );');

    if (pk != null && pk.useLocalUuid) {
      buffer.writeln('    return primaryKeyValue;');
    } else if (pk != null && !pk.isAutoIncrement) {
      // SQLite returns ROWID, which may differ from a caller-supplied key.
      final nullAssertion = pk.typeDisplayName.endsWith('?') ? '!' : '';
      buffer.writeln('    return entity.${pk.dartName}$nullAssertion;');
    } else {
      buffer.writeln('    return rowId;');
    }
    buffer.writeln('  }');
  }

  /// Generates the methods that write many entities at once.
  void _generateBatchMethods(StringBuffer buffer, TableInfo table) {
    final name = table.dartName;
    final pk = table.primaryKey!;
    final key = pk.dartName;
    final keyType = TypeUtils.getBaseTypeName(pk.dartType);
    final isEncrypted = table.encryptedColumns.isNotEmpty;

    buffer.writeln('''
  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<$keyType>> insertBatch(List<$name> entities) async {''');
    if (pk.useLocalUuid) {
      buffer.writeln(
        '    final ids = [for (final entity in entities) '
        'entity.$key ?? SharedSqliteUuid.generate()];',
      );
    }
    buffer.writeln(
      '    ${pk.isAutoIncrement ? 'return' : 'await'} database.insertAll('
      "'${table.sqlName}', "
      '${isEncrypted ? 'await database.encryptRows([' : '['}',
    );
    buffer.writeln(
      pk.useLocalUuid
          ? '      for (final (index, entity) in entities.indexed) {'
          : '      for (final entity in entities) {',
    );
    _writeInsertValues(buffer, table, uuid: 'ids[index]');
    buffer.writeln(
      isEncrypted
          ? '    }], ${table.schemaClassName}.encryptedColumns));'
          : '    }]);',
    );
    if (pk.useLocalUuid) {
      buffer.writeln('    return ids;');
    } else if (!pk.isAutoIncrement) {
      final nullAssertion = pk.typeDisplayName.endsWith('?') ? '!' : '';
      buffer.writeln(
        '    return [for (final entity in entities) '
        'entity.$key$nullAssertion];',
      );
    }
    buffer.writeln('''
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<$name> entities) => _inTransaction((
    repository,
  ) async {
    var changed = 0;
    for (final entity in entities) {
      changed += await repository.update(entity);
    }
    return changed;
  });

  /// Deletes the entities with these [ids] and returns the number of rows
  /// deleted.
  ///
  /// If one fails, none is deleted.
  Future<int> deleteBatch(List<$keyType> ids) => _inTransaction((
    repository,
  ) async {
    var deleted = 0;
    for (final id in ids) {
      deleted += await repository.delete(id);
    }
    return deleted;
  });

  Future<int> _inTransaction(
    Future<int> Function(${table.repositoryClassName} repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(${table.repositoryClassName}(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };
''');
  }

  /// Generates the insert-or-update method.
  void _generateUpsertMethod(StringBuffer buffer, TableInfo table) {
    final pk = table.primaryKey!;
    final key = pk.dartName;
    final keyType = TypeUtils.getBaseTypeName(pk.dartType);
    final isNullable = pk.typeDisplayName.endsWith('?');
    final isEncrypted = table.encryptedColumns.isNotEmpty;

    buffer.writeln('''
  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<$keyType> upsert(${table.dartName} entity) async {''');
    if (isNullable) {
      buffer.writeln('    final id = entity.$key;');
      buffer.writeln(
        '    if (id == null) return ${pk.useLocalUuid
            ? 'insert(entity)'
            : pk.isAutoIncrement
            ? '(await insert(entity))!'
            : "throw ArgumentError.notNull('$key')"};',
      );
    } else {
      buffer.writeln('    final id = entity.$key;');
    }
    buffer.writeln(
      "    await database.upsert('${table.sqlName}', "
      '${isEncrypted ? 'await database.encryptRow({' : '{'}',
    );
    for (final column in table.columns) {
      final value = column.isPrimaryKey
          ? 'id'
          : column.serializeExpression('entity.${column.dartName}');
      buffer.writeln("        '${column.sqlName}': $value,");
    }
    buffer.writeln(
      isEncrypted
          ? '    }, ${table.schemaClassName}.encryptedColumns),'
          : '    },',
    );
    buffer.writeln("    conflictColumns: const ['${pk.sqlName}']);");
    buffer.writeln('    return id;');
    buffer.writeln('  }');
    buffer.writeln();
  }

  /// Generates the find by ID method.
  void _generateFindByIdMethod(StringBuffer buffer, TableInfo table) {
    final pk = table.primaryKey!;
    final quotedTable = quoteSqlIdentifier(table.sqlName);
    final quotedPrimaryKey = quoteSqlIdentifier(pk.sqlName);

    buffer.writeln('  /// Finds a ${table.dartName} by its ID.');
    buffer.writeln('  /// Returns null if not found.');
    buffer.writeln(
      '  Future<${table.dartName}?> findById(${pk.typeDisplayName} id) async {',
    );
    buffer.writeln('    final result = await database.query(');
    buffer.writeln(
      "      'SELECT * FROM $quotedTable WHERE $quotedPrimaryKey = ? LIMIT 1',",
    );
    buffer.writeln('      [id],');
    buffer.writeln('    );');
    buffer.writeln();
    buffer.writeln('    final rows = ${table.rowsExpression('database')};');
    buffer.writeln('    if (rows.isEmpty) return null;');
    buffer.writeln();
    buffer.writeln('    return ${table.rowMapperName}(rows.first);');
    buffer.writeln('  }');
  }

  /// Generates the find all method.
  void _generateFindAllMethod(StringBuffer buffer, TableInfo table) {
    final quotedTable = quoteSqlIdentifier(table.sqlName);
    buffer.writeln('  /// Finds all ${table.dartName}s in the database.');
    buffer.writeln('  Future<List<${table.dartName}>> findAll() async {');
    buffer.writeln('    final result = await database.query(');
    buffer.writeln("      'SELECT * FROM $quotedTable',");
    buffer.writeln('    );');
    buffer.writeln();
    buffer.writeln('    return ${table.mappedRows('database')};');
    buffer.writeln('  }');
  }

  /// Generates the update method.
  void _generateUpdateMethod(StringBuffer buffer, TableInfo table) {
    final pk = table.primaryKey!;
    final quotedPrimaryKey = quoteSqlIdentifier(pk.sqlName);

    buffer.writeln(
      '  /// Updates an existing ${table.dartName} in the database.',
    );
    buffer.writeln('  /// Returns the number of rows affected.');
    buffer.writeln('  Future<int> update(${table.dartName} entity) async {');
    buffer.writeln('    return database.update(');
    buffer.writeln("      '${table.sqlName}',");
    _openValues(buffer, table);

    for (final column in table.nonPrimaryColumns) {
      final value = column.serializeExpression('entity.${column.dartName}');
      buffer.writeln("        '${column.sqlName}': $value,");
    }

    _closeValues(buffer, table);
    buffer.writeln("      where: '$quotedPrimaryKey = ?',");
    buffer.writeln('      whereArgs: [entity.${pk.dartName}],');
    buffer.writeln('    );');
    buffer.writeln('  }');
  }

  /// Generates the method that updates only some columns.
  void _generateUpdatePartialMethod(StringBuffer buffer, TableInfo table) {
    final pk = table.primaryKey!;
    final keyType = TypeUtils.getBaseTypeName(pk.dartType);
    final schema = table.schemaClassName;
    final values = table.encryptedColumns.isEmpty
        ? 'updates'
        : 'await database.encryptRow(updates, $schema.encryptedColumns)';

    buffer.writeln('''
  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [$schema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.${table.encryptedColumns.isEmpty ? '' : '''

  /// Encrypted columns are encrypted for you.'''}
  Future<int> updatePartial($keyType id, Map<String, Object?> updates) async {
    return database.update(
      '${table.sqlName}',
      $values,
      where: '${quoteSqlIdentifier(pk.sqlName)} = ?',
      whereArgs: [id],
    );
  }
''');
  }

  /// Generates the delete method.
  void _generateDeleteMethod(StringBuffer buffer, TableInfo table) {
    final pk = table.primaryKey!;
    final quotedPrimaryKey = quoteSqlIdentifier(pk.sqlName);

    buffer.writeln('  /// Deletes a ${table.dartName} by its ID.');
    buffer.writeln('  /// Returns the number of rows deleted.');
    buffer.writeln('  Future<int> delete(${pk.typeDisplayName} id) async {');
    buffer.writeln('    return database.delete(');
    buffer.writeln("      '${table.sqlName}',");
    buffer.writeln("      where: '$quotedPrimaryKey = ?',");
    buffer.writeln('      whereArgs: [id],');
    buffer.writeln('    );');
    buffer.writeln('  }');
  }

  /// Generates the delete all method.
  void _generateDeleteAllMethod(StringBuffer buffer, TableInfo table) {
    buffer.writeln('  /// Deletes all records from the table.');
    buffer.writeln('  /// Returns the number of rows deleted.');
    buffer.writeln('  Future<int> deleteAll() async {');
    buffer.writeln("    return database.delete('${table.sqlName}');");
    buffer.writeln('  }');
  }

  /// Generates the count method.
  void _generateCountMethod(StringBuffer buffer, TableInfo table) {
    final quotedTable = quoteSqlIdentifier(table.sqlName);
    buffer.writeln('  /// Returns the total count of records in the table.');
    buffer.writeln('  Future<int> count() async {');
    buffer.writeln('    final result = await database.query(');
    buffer.writeln("      'SELECT COUNT(*) as count FROM $quotedTable',");
    buffer.writeln('    );');
    buffer.writeln();
    buffer.writeln('    final rows = result.toMapList();');
    buffer.writeln('    if (rows.isEmpty) return 0;');
    buffer.writeln();
    buffer.writeln("    return rows.first['count'] as int;");
    buffer.writeln('  }');
  }

  /// Generates the query method.
  void _generateQueryMethod(StringBuffer buffer, TableInfo table) {
    // Add the query builder method
    buffer.writeln('  /// Creates a new query builder for type-safe queries.');
    buffer.writeln('  ${table.dartName}QueryBuilder queryBuilder() {');
    buffer.writeln('    return ${table.dartName}QueryBuilder(database);');
    buffer.writeln('  }');
    buffer.writeln();

    buffer.writeln(
      '  /// Executes a custom query and returns the results as ${table.dartName} objects.',
    );
    buffer.writeln(
      '  Future<List<${table.dartName}>> query(String sql, [List<Object?>? arguments]) async {',
    );
    buffer.writeln('    final result = await database.query(sql, arguments);');
    buffer.writeln('    return ${table.mappedRows('database')};');
    buffer.writeln('  }');
    buffer.writeln();
  }
}
