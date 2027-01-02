// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, prefer_single_quotes, lines_longer_than_80_chars, depend_on_referenced_packages, unused_element, unused_import

// **************************************************************************
// TableGenerator
// **************************************************************************

part of 'note.dart';

/// Generated table schema for [Note].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
abstract class NoteSchema {
  static const String tableName = 'notes';

  static const String createTableSql =
      'CREATE TABLE "notes" ("id" TEXT PRIMARY KEY NOT NULL, "body" TEXT NOT NULL)';

  // Column names
  static const String ID = 'id';
  static const String BODY = 'body';

  /// Describes this table to `shared_sqlite_http_sync`.
  static const ({String table, Map<String, String> types}) sync = (
    table: tableName,
    types: {},
  );
}

Note _NoteFromMap(Map<String, Object?> map) {
  return Note(id: map['id'] as String?, body: map['body'] as String);
}

/// Generated query builder for [Note].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class NoteQueryBuilder {
  final SharedSqliteExecutor _database;
  final List<String> _whereConditions = [];
  final List<Object?> _whereArgs = [];
  final List<String> _orderBy = [];
  int? _limit;
  int? _offset;

  NoteQueryBuilder(this._database);

  /// Filter where id equals [value].
  NoteQueryBuilder idEqualTo(String? value) {
    if (value == null) {
      _whereConditions.add('"id" IS NULL');
    } else {
      _whereConditions.add('"id" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where id contains [value].
  NoteQueryBuilder idContains(String value) {
    _whereConditions.add('"id" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where id starts with [value].
  NoteQueryBuilder idStartsWith(String value) {
    _whereConditions.add('"id" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where id ends with [value].
  NoteQueryBuilder idEndsWith(String value) {
    _whereConditions.add('"id" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where id is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  NoteQueryBuilder idIn(Iterable<String> values) => _addIn('"id"', values);

  /// Filter where id is null.
  NoteQueryBuilder idIsNull() {
    _whereConditions.add('"id" IS NULL');
    return this;
  }

  /// Filter where id is not null.
  NoteQueryBuilder idIsNotNull() {
    _whereConditions.add('"id" IS NOT NULL');
    return this;
  }

  /// Filter where body equals [value].
  NoteQueryBuilder bodyEqualTo(String value) {
    _whereConditions.add('"body" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where body contains [value].
  NoteQueryBuilder bodyContains(String value) {
    _whereConditions.add('"body" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where body starts with [value].
  NoteQueryBuilder bodyStartsWith(String value) {
    _whereConditions.add('"body" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where body ends with [value].
  NoteQueryBuilder bodyEndsWith(String value) {
    _whereConditions.add('"body" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where body is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  NoteQueryBuilder bodyIn(Iterable<String> values) => _addIn('"body"', values);

  /// Filter where at least one of [alternatives] matches.
  ///
  /// All filters inside one alternative have to match. Filters outside of
  /// [anyOf] still apply. Nothing matches an empty list.
  ///
  /// ```dart
  /// query.anyOf([
  ///   (q) => q.idEqualTo(first),
  ///   (q) => q.idEqualTo(second),
  /// ]);
  /// ```
  NoteQueryBuilder anyOf(List<void Function(NoteQueryBuilder q)> alternatives) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    for (final addFilters in alternatives) {
      final query = NoteQueryBuilder(_database);
      addFilters(query);
      if (query._orderBy.isNotEmpty ||
          query._limit != null ||
          query._offset != null) {
        throw ArgumentError('Sort and limit the query, not an alternative.');
      }
      conditions.add(
        query._whereConditions.isEmpty
            ? '1'
            : '(${query._whereConditions.join(' AND ')})',
      );
      arguments.addAll(query._whereArgs);
    }
    _whereConditions.add(
      conditions.isEmpty ? '0' : '(${conditions.join(' OR ')})',
    );
    _whereArgs.addAll(arguments);
    return this;
  }

  NoteQueryBuilder _addIn(String column, Iterable<Object> values) {
    final arguments = values.toList();
    _whereConditions.add(
      arguments.isEmpty
          ? '0'
          : '$column IN (${List.filled(arguments.length, '?').join(', ')})',
    );
    _whereArgs.addAll(arguments);
    return this;
  }

  /// Sort by id in ascending order.
  NoteQueryBuilder sortByIdAsc() {
    _orderBy
      ..clear()
      ..add('"id" ASC');
    return this;
  }

  /// Sort by id in descending order.
  NoteQueryBuilder sortByIdDesc() {
    _orderBy
      ..clear()
      ..add('"id" DESC');
    return this;
  }

  /// Then sort by id in ascending order.
  NoteQueryBuilder thenByIdAsc() {
    _orderBy.add('"id" ASC');
    return this;
  }

  /// Then sort by id in descending order.
  NoteQueryBuilder thenByIdDesc() {
    _orderBy.add('"id" DESC');
    return this;
  }

  /// Sort by body in ascending order.
  NoteQueryBuilder sortByBodyAsc() {
    _orderBy
      ..clear()
      ..add('"body" ASC');
    return this;
  }

  /// Sort by body in descending order.
  NoteQueryBuilder sortByBodyDesc() {
    _orderBy
      ..clear()
      ..add('"body" DESC');
    return this;
  }

  /// Then sort by body in ascending order.
  NoteQueryBuilder thenByBodyAsc() {
    _orderBy.add('"body" ASC');
    return this;
  }

  /// Then sort by body in descending order.
  NoteQueryBuilder thenByBodyDesc() {
    _orderBy.add('"body" DESC');
    return this;
  }

  /// Limit the number of results.
  NoteQueryBuilder limit(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _limit = value;
    return this;
  }

  /// Skip [value] results.
  NoteQueryBuilder offset(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _offset = value;
    return this;
  }

  /// Execute the query and return all matching records.
  Future<List<Note>> findAll() async {
    final sql = toSql();
    final result = await _database.query(sql, _whereArgs);
    return result.toMapList().map(_NoteFromMap).toList();
  }

  /// Execute the query and return the first matching record.
  Future<Note?> findFirst() async {
    final result = await _database.query(
      _buildQuery(limitOverride: 1),
      _whereArgs,
    );
    final rows = result.toMapList();
    return rows.isEmpty ? null : _NoteFromMap(rows.first);
  }

  /// Count the number of matching records.
  Future<int> count() async {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final sql = 'SELECT COUNT(*) as count FROM "notes"$whereClause';
    final result = await _database.query(sql, _whereArgs);
    final rows = result.toMapList();
    return rows.isEmpty ? 0 : rows.first['count'] as int;
  }

  /// Emits the matching records now and again whenever they change.
  ///
  /// Later changes to this builder don't affect the stream. Throws a
  /// [StateError] in a transaction. See [SharedSqliteDatabase.watch].
  Stream<List<Note>> watch({
    Duration pollInterval = const Duration(milliseconds: 500),
  }) {
    final database = _database;
    if (database is! SharedSqliteDatabase) {
      throw StateError('Watch the database, not a transaction.');
    }
    return database
        .watch(
          toSql(),
          const ['notes'],
          arguments: arguments,
          pollInterval: pollInterval,
        )
        .map((result) => result.toMapList().map(_NoteFromMap).toList());
  }

  /// Delete all matching records.
  ///
  /// With a limit or offset, only the records that [findAll] would return
  /// are deleted.
  Future<int> deleteAll() async {
    if (_limit != null || _offset != null) {
      return _database.delete(
        'notes',
        where: '"id" IN (${_buildQuery(columns: '"id"')})',
        whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
      );
    }
    final whereClause = _whereConditions.isEmpty
        ? null
        : _whereConditions.join(' AND ');
    return _database.delete(
      'notes',
      where: whereClause,
      whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
    );
  }

  /// The parameterized SQL represented by this builder.
  String toSql() => _buildQuery();

  /// Alias for [toSql], intended for logs and debuggers.
  String get debugSql => toSql();

  /// Bound values in placeholder order.
  List<Object?> get arguments => List<Object?>.unmodifiable(_whereArgs);

  String _buildQuery({int? limitOverride, String columns = '*'}) {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final orderClause = _orderBy.isEmpty
        ? ''
        : ' ORDER BY ${_orderBy.join(', ')}';
    final effectiveLimit = limitOverride ?? _limit;
    final limitClause = effectiveLimit != null
        ? ' LIMIT $effectiveLimit'
        : (_offset == null ? '' : ' LIMIT -1');
    final offsetClause = _offset == null ? '' : ' OFFSET $_offset';
    return 'SELECT $columns FROM "notes"$whereClause$orderClause$limitClause$offsetClause';
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Generated repository for [Note].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class NoteRepository {
  /// The database, or the transaction to work in.
  final SharedSqliteExecutor database;

  const NoteRepository(this.database);

  /// Inserts a new Note into the database.
  /// Returns the ID of the inserted row.
  Future<String> insert(Note entity) async {
    final primaryKeyValue = entity.id ?? SharedSqliteUuid.generate();
    await database.insert('notes', {
      'id': primaryKeyValue,
      'body': entity.body,
    });
    return primaryKeyValue;
  }

  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<String>> insertBatch(List<Note> entities) async {
    final ids = [
      for (final entity in entities) entity.id ?? SharedSqliteUuid.generate(),
    ];
    await database.insertAll('notes', [
      for (final (index, entity) in entities.indexed)
        {'id': ids[index], 'body': entity.body},
    ]);
    return ids;
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<Note> entities) =>
      _inTransaction((repository) async {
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
  Future<int> deleteBatch(List<String> ids) =>
      _inTransaction((repository) async {
        var deleted = 0;
        for (final id in ids) {
          deleted += await repository.delete(id);
        }
        return deleted;
      });

  Future<int> _inTransaction(
    Future<int> Function(NoteRepository repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(NoteRepository(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };

  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<String> upsert(Note entity) async {
    final id = entity.id;
    if (id == null) return insert(entity);
    await database.upsert(
      'notes',
      {'id': id, 'body': entity.body},
      conflictColumns: const ['id'],
    );
    return id;
  }

  /// Finds a Note by its ID.
  /// Returns null if not found.
  Future<Note?> findById(String? id) async {
    final result = await database.query(
      'SELECT * FROM "notes" WHERE "id" = ? LIMIT 1',
      [id],
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return null;

    return _NoteFromMap(rows.first);
  }

  /// Finds all Notes in the database.
  Future<List<Note>> findAll() async {
    final result = await database.query('SELECT * FROM "notes"');

    return result.toMapList().map(_NoteFromMap).toList();
  }

  /// Updates an existing Note in the database.
  /// Returns the number of rows affected.
  Future<int> update(Note entity) async {
    return database.update(
      'notes',
      {'body': entity.body},
      where: '"id" = ?',
      whereArgs: [entity.id],
    );
  }

  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [NoteSchema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.
  Future<int> updatePartial(String id, Map<String, Object?> updates) async {
    return database.update(
      'notes',
      updates,
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a Note by its ID.
  /// Returns the number of rows deleted.
  Future<int> delete(String? id) async {
    return database.delete('notes', where: '"id" = ?', whereArgs: [id]);
  }

  /// Deletes all records from the table.
  /// Returns the number of rows deleted.
  Future<int> deleteAll() async {
    return database.delete('notes');
  }

  /// Returns the total count of records in the table.
  Future<int> count() async {
    final result = await database.query(
      'SELECT COUNT(*) as count FROM "notes"',
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return 0;

    return rows.first['count'] as int;
  }

  /// Creates a new query builder for type-safe queries.
  NoteQueryBuilder queryBuilder() {
    return NoteQueryBuilder(database);
  }

  /// Executes a custom query and returns the results as Note objects.
  Future<List<Note>> query(String sql, [List<Object?>? arguments]) async {
    final result = await database.query(sql, arguments);
    return result.toMapList().map(_NoteFromMap).toList();
  }
}
