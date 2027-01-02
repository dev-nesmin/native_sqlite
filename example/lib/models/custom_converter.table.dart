// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, prefer_single_quotes, lines_longer_than_80_chars, depend_on_referenced_packages, unused_element, unused_import

// **************************************************************************
// TableGenerator
// **************************************************************************

part of 'custom_converter.dart';

/// Generated table schema for [StyledItem].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
abstract class StyledItemSchema {
  static const String tableName = 'styled_items';

  static const String createTableSql =
      'CREATE TABLE "styled_items" ("id" INTEGER PRIMARY KEY AUTOINCREMENT, "name" TEXT NOT NULL, "background_color" INTEGER NOT NULL, "text_color" INTEGER, "tags" TEXT NOT NULL, "created_at" INTEGER NOT NULL)';

  // Column names
  static const String ID = 'id';
  static const String NAME = 'name';
  static const String BACKGROUND_COLOR = 'background_color';
  static const String TEXT_COLOR = 'text_color';
  static const String TAGS = 'tags';
  static const String CREATED_AT = 'created_at';

  /// Describes this table to `shared_sqlite_http_sync`.
  static const ({String table, Map<String, String> types}) sync = (
    table: tableName,
    types: {'tags': 'json', 'created_at': 'dateTime'},
  );
}

StyledItem _StyledItemFromMap(Map<String, Object?> map) {
  return StyledItem(
    id: map['id'] as int?,
    name: map['name'] as String,
    backgroundColor: const ColorConverter().fromSql(
      map['background_color'] as int,
    ),
    textColor: map['text_color'] != null
        ? const ColorConverter().fromSql(map['text_color'] as int)
        : null,
    tags: (SharedSqliteCodec.jsonDecode(map['tags'] as String) as List)
        .cast<String>(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );
}

/// Generated query builder for [StyledItem].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class StyledItemQueryBuilder {
  final SharedSqliteExecutor _database;
  final List<String> _whereConditions = [];
  final List<Object?> _whereArgs = [];
  final List<String> _orderBy = [];
  int? _limit;
  int? _offset;

  StyledItemQueryBuilder(this._database);

  /// Filter where id equals [value].
  StyledItemQueryBuilder idEqualTo(int? value) {
    if (value == null) {
      _whereConditions.add('"id" IS NULL');
    } else {
      _whereConditions.add('"id" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where id is greater than [value].
  StyledItemQueryBuilder idGreaterThan(int value) {
    _whereConditions.add('"id" > ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is less than [value].
  StyledItemQueryBuilder idLessThan(int value) {
    _whereConditions.add('"id" < ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is between [min] and [max].
  StyledItemQueryBuilder idBetween(int min, int max) {
    _whereConditions.add('"id" BETWEEN ? AND ?');
    _whereArgs.add(min);
    _whereArgs.add(max);
    return this;
  }

  /// Filter where id is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  StyledItemQueryBuilder idIn(Iterable<int> values) => _addIn('"id"', values);

  /// Filter where id is null.
  StyledItemQueryBuilder idIsNull() {
    _whereConditions.add('"id" IS NULL');
    return this;
  }

  /// Filter where id is not null.
  StyledItemQueryBuilder idIsNotNull() {
    _whereConditions.add('"id" IS NOT NULL');
    return this;
  }

  /// Filter where name equals [value].
  StyledItemQueryBuilder nameEqualTo(String value) {
    _whereConditions.add('"name" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where name contains [value].
  StyledItemQueryBuilder nameContains(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name starts with [value].
  StyledItemQueryBuilder nameStartsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name ends with [value].
  StyledItemQueryBuilder nameEndsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where name is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  StyledItemQueryBuilder nameIn(Iterable<String> values) =>
      _addIn('"name"', values);

  /// Filter where textColor is null.
  StyledItemQueryBuilder textColorIsNull() {
    _whereConditions.add('"text_color" IS NULL');
    return this;
  }

  /// Filter where textColor is not null.
  StyledItemQueryBuilder textColorIsNotNull() {
    _whereConditions.add('"text_color" IS NOT NULL');
    return this;
  }

  /// Filter where createdAt equals [value].
  StyledItemQueryBuilder createdAtEqualTo(DateTime value) {
    _whereConditions.add('"created_at" = ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is after [value].
  StyledItemQueryBuilder createdAtAfter(DateTime value) {
    _whereConditions.add('"created_at" > ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is before [value].
  StyledItemQueryBuilder createdAtBefore(DateTime value) {
    _whereConditions.add('"created_at" < ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is between [start] and [end].
  StyledItemQueryBuilder createdAtBetween(DateTime start, DateTime end) {
    _whereConditions.add('"created_at" BETWEEN ? AND ?');
    _whereArgs.add(start.millisecondsSinceEpoch);
    _whereArgs.add(end.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  StyledItemQueryBuilder createdAtIn(Iterable<DateTime> values) => _addIn(
    '"created_at"',
    values.map((value) => value.millisecondsSinceEpoch),
  );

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
  StyledItemQueryBuilder anyOf(
    List<void Function(StyledItemQueryBuilder q)> alternatives,
  ) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    for (final addFilters in alternatives) {
      final query = StyledItemQueryBuilder(_database);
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

  StyledItemQueryBuilder _addIn(String column, Iterable<Object> values) {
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
  StyledItemQueryBuilder sortByIdAsc() {
    _orderBy
      ..clear()
      ..add('"id" ASC');
    return this;
  }

  /// Sort by id in descending order.
  StyledItemQueryBuilder sortByIdDesc() {
    _orderBy
      ..clear()
      ..add('"id" DESC');
    return this;
  }

  /// Then sort by id in ascending order.
  StyledItemQueryBuilder thenByIdAsc() {
    _orderBy.add('"id" ASC');
    return this;
  }

  /// Then sort by id in descending order.
  StyledItemQueryBuilder thenByIdDesc() {
    _orderBy.add('"id" DESC');
    return this;
  }

  /// Sort by name in ascending order.
  StyledItemQueryBuilder sortByNameAsc() {
    _orderBy
      ..clear()
      ..add('"name" ASC');
    return this;
  }

  /// Sort by name in descending order.
  StyledItemQueryBuilder sortByNameDesc() {
    _orderBy
      ..clear()
      ..add('"name" DESC');
    return this;
  }

  /// Then sort by name in ascending order.
  StyledItemQueryBuilder thenByNameAsc() {
    _orderBy.add('"name" ASC');
    return this;
  }

  /// Then sort by name in descending order.
  StyledItemQueryBuilder thenByNameDesc() {
    _orderBy.add('"name" DESC');
    return this;
  }

  /// Sort by backgroundColor in ascending order.
  StyledItemQueryBuilder sortByBackgroundColorAsc() {
    _orderBy
      ..clear()
      ..add('"background_color" ASC');
    return this;
  }

  /// Sort by backgroundColor in descending order.
  StyledItemQueryBuilder sortByBackgroundColorDesc() {
    _orderBy
      ..clear()
      ..add('"background_color" DESC');
    return this;
  }

  /// Then sort by backgroundColor in ascending order.
  StyledItemQueryBuilder thenByBackgroundColorAsc() {
    _orderBy.add('"background_color" ASC');
    return this;
  }

  /// Then sort by backgroundColor in descending order.
  StyledItemQueryBuilder thenByBackgroundColorDesc() {
    _orderBy.add('"background_color" DESC');
    return this;
  }

  /// Sort by textColor in ascending order.
  StyledItemQueryBuilder sortByTextColorAsc() {
    _orderBy
      ..clear()
      ..add('"text_color" ASC');
    return this;
  }

  /// Sort by textColor in descending order.
  StyledItemQueryBuilder sortByTextColorDesc() {
    _orderBy
      ..clear()
      ..add('"text_color" DESC');
    return this;
  }

  /// Then sort by textColor in ascending order.
  StyledItemQueryBuilder thenByTextColorAsc() {
    _orderBy.add('"text_color" ASC');
    return this;
  }

  /// Then sort by textColor in descending order.
  StyledItemQueryBuilder thenByTextColorDesc() {
    _orderBy.add('"text_color" DESC');
    return this;
  }

  /// Sort by tags in ascending order.
  StyledItemQueryBuilder sortByTagsAsc() {
    _orderBy
      ..clear()
      ..add('"tags" ASC');
    return this;
  }

  /// Sort by tags in descending order.
  StyledItemQueryBuilder sortByTagsDesc() {
    _orderBy
      ..clear()
      ..add('"tags" DESC');
    return this;
  }

  /// Then sort by tags in ascending order.
  StyledItemQueryBuilder thenByTagsAsc() {
    _orderBy.add('"tags" ASC');
    return this;
  }

  /// Then sort by tags in descending order.
  StyledItemQueryBuilder thenByTagsDesc() {
    _orderBy.add('"tags" DESC');
    return this;
  }

  /// Sort by createdAt in ascending order.
  StyledItemQueryBuilder sortByCreatedAtAsc() {
    _orderBy
      ..clear()
      ..add('"created_at" ASC');
    return this;
  }

  /// Sort by createdAt in descending order.
  StyledItemQueryBuilder sortByCreatedAtDesc() {
    _orderBy
      ..clear()
      ..add('"created_at" DESC');
    return this;
  }

  /// Then sort by createdAt in ascending order.
  StyledItemQueryBuilder thenByCreatedAtAsc() {
    _orderBy.add('"created_at" ASC');
    return this;
  }

  /// Then sort by createdAt in descending order.
  StyledItemQueryBuilder thenByCreatedAtDesc() {
    _orderBy.add('"created_at" DESC');
    return this;
  }

  /// Limit the number of results.
  StyledItemQueryBuilder limit(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _limit = value;
    return this;
  }

  /// Skip [value] results.
  StyledItemQueryBuilder offset(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _offset = value;
    return this;
  }

  /// Execute the query and return all matching records.
  Future<List<StyledItem>> findAll() async {
    final sql = toSql();
    final result = await _database.query(sql, _whereArgs);
    return result.toMapList().map(_StyledItemFromMap).toList();
  }

  /// Execute the query and return the first matching record.
  Future<StyledItem?> findFirst() async {
    final result = await _database.query(
      _buildQuery(limitOverride: 1),
      _whereArgs,
    );
    final rows = result.toMapList();
    return rows.isEmpty ? null : _StyledItemFromMap(rows.first);
  }

  /// Count the number of matching records.
  Future<int> count() async {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final sql = 'SELECT COUNT(*) as count FROM "styled_items"$whereClause';
    final result = await _database.query(sql, _whereArgs);
    final rows = result.toMapList();
    return rows.isEmpty ? 0 : rows.first['count'] as int;
  }

  /// The earliest createdAt of the matching records, or null if there is none.
  Future<DateTime?> minCreatedAt() async {
    final millis = await _aggregate('MIN', '"created_at"');
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis.toInt());
  }

  /// The latest createdAt of the matching records, or null if there is none.
  Future<DateTime?> maxCreatedAt() async {
    final millis = await _aggregate('MAX', '"created_at"');
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis.toInt());
  }

  /// Like [findAll], this honors a limit and offset.
  Future<num?> _aggregate(String function, String column) async {
    final result = await _database.query(
      'SELECT $function($column) FROM (${_buildQuery(columns: column)})',
      _whereArgs,
    );
    return result.rows.single.single as num?;
  }

  /// Emits the matching records now and again whenever they change.
  ///
  /// Later changes to this builder don't affect the stream. Throws a
  /// [StateError] in a transaction. See [SharedSqliteDatabase.watch].
  Stream<List<StyledItem>> watch({
    Duration pollInterval = const Duration(milliseconds: 500),
  }) {
    final database = _database;
    if (database is! SharedSqliteDatabase) {
      throw StateError('Watch the database, not a transaction.');
    }
    return database
        .watch(
          toSql(),
          const ['styled_items'],
          arguments: arguments,
          pollInterval: pollInterval,
        )
        .map((result) => result.toMapList().map(_StyledItemFromMap).toList());
  }

  /// Delete all matching records.
  ///
  /// With a limit or offset, only the records that [findAll] would return
  /// are deleted.
  Future<int> deleteAll() async {
    if (_limit != null || _offset != null) {
      return _database.delete(
        'styled_items',
        where: '"id" IN (${_buildQuery(columns: '"id"')})',
        whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
      );
    }
    final whereClause = _whereConditions.isEmpty
        ? null
        : _whereConditions.join(' AND ');
    return _database.delete(
      'styled_items',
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
    return 'SELECT $columns FROM "styled_items"$whereClause$orderClause$limitClause$offsetClause';
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Generated repository for [StyledItem].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class StyledItemRepository {
  /// The database, or the transaction to work in.
  final SharedSqliteExecutor database;

  const StyledItemRepository(this.database);

  /// Inserts a new StyledItem into the database.
  /// Returns the ID of the inserted row.
  Future<int?> insert(StyledItem entity) async {
    final rowId = await database.insert('styled_items', {
      'id': ?entity.id,
      'name': entity.name,
      'background_color': const ColorConverter().toSql(entity.backgroundColor),
      'text_color': entity.textColor != null
          ? const ColorConverter().toSql(entity.textColor!)
          : null,
      'tags': SharedSqliteCodec.jsonEncode(entity.tags),
      'created_at': entity.createdAt.millisecondsSinceEpoch,
    });
    return rowId;
  }

  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<int>> insertBatch(List<StyledItem> entities) async {
    return database.insertAll('styled_items', [
      for (final entity in entities)
        {
          'id': ?entity.id,
          'name': entity.name,
          'background_color': const ColorConverter().toSql(
            entity.backgroundColor,
          ),
          'text_color': entity.textColor != null
              ? const ColorConverter().toSql(entity.textColor!)
              : null,
          'tags': SharedSqliteCodec.jsonEncode(entity.tags),
          'created_at': entity.createdAt.millisecondsSinceEpoch,
        },
    ]);
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<StyledItem> entities) =>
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
  Future<int> deleteBatch(List<int> ids) => _inTransaction((repository) async {
    var deleted = 0;
    for (final id in ids) {
      deleted += await repository.delete(id);
    }
    return deleted;
  });

  Future<int> _inTransaction(
    Future<int> Function(StyledItemRepository repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(StyledItemRepository(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };

  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<int> upsert(StyledItem entity) async {
    final id = entity.id;
    if (id == null) return (await insert(entity))!;
    await database.upsert(
      'styled_items',
      {
        'id': id,
        'name': entity.name,
        'background_color': const ColorConverter().toSql(
          entity.backgroundColor,
        ),
        'text_color': entity.textColor != null
            ? const ColorConverter().toSql(entity.textColor!)
            : null,
        'tags': SharedSqliteCodec.jsonEncode(entity.tags),
        'created_at': entity.createdAt.millisecondsSinceEpoch,
      },
      conflictColumns: const ['id'],
    );
    return id;
  }

  /// Finds a StyledItem by its ID.
  /// Returns null if not found.
  Future<StyledItem?> findById(int? id) async {
    final result = await database.query(
      'SELECT * FROM "styled_items" WHERE "id" = ? LIMIT 1',
      [id],
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return null;

    return _StyledItemFromMap(rows.first);
  }

  /// Finds all StyledItems in the database.
  Future<List<StyledItem>> findAll() async {
    final result = await database.query('SELECT * FROM "styled_items"');

    return result.toMapList().map(_StyledItemFromMap).toList();
  }

  /// Updates an existing StyledItem in the database.
  /// Returns the number of rows affected.
  Future<int> update(StyledItem entity) async {
    return database.update(
      'styled_items',
      {
        'name': entity.name,
        'background_color': const ColorConverter().toSql(
          entity.backgroundColor,
        ),
        'text_color': entity.textColor != null
            ? const ColorConverter().toSql(entity.textColor!)
            : null,
        'tags': SharedSqliteCodec.jsonEncode(entity.tags),
        'created_at': entity.createdAt.millisecondsSinceEpoch,
      },
      where: '"id" = ?',
      whereArgs: [entity.id],
    );
  }

  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [StyledItemSchema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.
  Future<int> updatePartial(int id, Map<String, Object?> updates) async {
    return database.update(
      'styled_items',
      updates,
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a StyledItem by its ID.
  /// Returns the number of rows deleted.
  Future<int> delete(int? id) async {
    return database.delete('styled_items', where: '"id" = ?', whereArgs: [id]);
  }

  /// Deletes all records from the table.
  /// Returns the number of rows deleted.
  Future<int> deleteAll() async {
    return database.delete('styled_items');
  }

  /// Returns the total count of records in the table.
  Future<int> count() async {
    final result = await database.query(
      'SELECT COUNT(*) as count FROM "styled_items"',
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return 0;

    return rows.first['count'] as int;
  }

  /// Creates a new query builder for type-safe queries.
  StyledItemQueryBuilder queryBuilder() {
    return StyledItemQueryBuilder(database);
  }

  /// Executes a custom query and returns the results as StyledItem objects.
  Future<List<StyledItem>> query(String sql, [List<Object?>? arguments]) async {
    final result = await database.query(sql, arguments);
    return result.toMapList().map(_StyledItemFromMap).toList();
  }
}
