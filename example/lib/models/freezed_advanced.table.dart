// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, prefer_single_quotes, lines_longer_than_80_chars, depend_on_referenced_packages, unused_element, unused_import

// **************************************************************************
// TableGenerator
// **************************************************************************

part of 'freezed_advanced.dart';

/// Generated table schema for [FreezedAdvancedUser].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
abstract class FreezedAdvancedUserSchema {
  static const String tableName = 'freezed_advanced_users';

  static const String createTableSql =
      'CREATE TABLE "freezed_advanced_users" ("id" INTEGER PRIMARY KEY AUTOINCREMENT, "name" TEXT NOT NULL, "login_duration" INTEGER, "profile_url" TEXT, "status" INTEGER NOT NULL, "priority" INTEGER, "created_at" INTEGER NOT NULL, "is_verified" INTEGER NOT NULL)';

  // Column names
  static const String ID = 'id';
  static const String NAME = 'name';
  static const String LOGIN_DURATION = 'login_duration';
  static const String PROFILE_URL = 'profile_url';
  static const String STATUS = 'status';
  static const String PRIORITY = 'priority';
  static const String CREATED_AT = 'created_at';
  static const String IS_VERIFIED = 'is_verified';

  /// Describes this table to `shared_sqlite_http_sync`.
  static const ({String table, Map<String, String> types}) sync = (
    table: tableName,
    types: {'created_at': 'dateTime', 'is_verified': 'boolean'},
  );
}

FreezedAdvancedUser _FreezedAdvancedUserFromMap(Map<String, Object?> map) {
  return FreezedAdvancedUser(
    id: map['id'] as int?,
    name: map['name'] as String,
    loginDuration: map['login_duration'] != null
        ? Duration(milliseconds: map['login_duration'] as int)
        : null,
    profileUrl: map['profile_url'] != null
        ? Uri.parse(map['profile_url'] as String)
        : null,
    status: UserStatus.values[map['status'] as int],
    priority: map['priority'] != null
        ? Priority.values[map['priority'] as int]
        : null,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    isVerified: (map['is_verified'] as int) == 1,
  );
}

/// Generated query builder for [FreezedAdvancedUser].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class FreezedAdvancedUserQueryBuilder {
  final SharedSqliteExecutor _database;
  final List<String> _whereConditions = [];
  final List<Object?> _whereArgs = [];
  final List<String> _orderBy = [];
  int? _limit;
  int? _offset;

  FreezedAdvancedUserQueryBuilder(this._database);

  /// Filter where id equals [value].
  FreezedAdvancedUserQueryBuilder idEqualTo(int? value) {
    if (value == null) {
      _whereConditions.add('"id" IS NULL');
    } else {
      _whereConditions.add('"id" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where id is greater than [value].
  FreezedAdvancedUserQueryBuilder idGreaterThan(int value) {
    _whereConditions.add('"id" > ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is less than [value].
  FreezedAdvancedUserQueryBuilder idLessThan(int value) {
    _whereConditions.add('"id" < ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is between [min] and [max].
  FreezedAdvancedUserQueryBuilder idBetween(int min, int max) {
    _whereConditions.add('"id" BETWEEN ? AND ?');
    _whereArgs.add(min);
    _whereArgs.add(max);
    return this;
  }

  /// Filter where id is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder idIn(Iterable<int> values) =>
      _addIn('"id"', values);

  /// Filter where id is null.
  FreezedAdvancedUserQueryBuilder idIsNull() {
    _whereConditions.add('"id" IS NULL');
    return this;
  }

  /// Filter where id is not null.
  FreezedAdvancedUserQueryBuilder idIsNotNull() {
    _whereConditions.add('"id" IS NOT NULL');
    return this;
  }

  /// Filter where name equals [value].
  FreezedAdvancedUserQueryBuilder nameEqualTo(String value) {
    _whereConditions.add('"name" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where name contains [value].
  FreezedAdvancedUserQueryBuilder nameContains(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name starts with [value].
  FreezedAdvancedUserQueryBuilder nameStartsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name ends with [value].
  FreezedAdvancedUserQueryBuilder nameEndsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where name is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder nameIn(Iterable<String> values) =>
      _addIn('"name"', values);

  /// Filter where loginDuration equals [value].
  FreezedAdvancedUserQueryBuilder loginDurationEqualTo(Duration? value) {
    if (value == null) {
      _whereConditions.add('"login_duration" IS NULL');
    } else {
      _whereConditions.add('"login_duration" = ?');
      _whereArgs.add(value.inMilliseconds);
    }
    return this;
  }

  /// Filter where loginDuration is greater than [value].
  FreezedAdvancedUserQueryBuilder loginDurationGreaterThan(Duration value) {
    _whereConditions.add('"login_duration" > ?');
    _whereArgs.add(value.inMilliseconds);
    return this;
  }

  /// Filter where loginDuration is less than [value].
  FreezedAdvancedUserQueryBuilder loginDurationLessThan(Duration value) {
    _whereConditions.add('"login_duration" < ?');
    _whereArgs.add(value.inMilliseconds);
    return this;
  }

  /// Filter where loginDuration is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder loginDurationIn(Iterable<Duration> values) =>
      _addIn('"login_duration"', values.map((value) => value.inMilliseconds));

  /// Filter where loginDuration is null.
  FreezedAdvancedUserQueryBuilder loginDurationIsNull() {
    _whereConditions.add('"login_duration" IS NULL');
    return this;
  }

  /// Filter where loginDuration is not null.
  FreezedAdvancedUserQueryBuilder loginDurationIsNotNull() {
    _whereConditions.add('"login_duration" IS NOT NULL');
    return this;
  }

  /// Filter where profileUrl is null.
  FreezedAdvancedUserQueryBuilder profileUrlIsNull() {
    _whereConditions.add('"profile_url" IS NULL');
    return this;
  }

  /// Filter where profileUrl is not null.
  FreezedAdvancedUserQueryBuilder profileUrlIsNotNull() {
    _whereConditions.add('"profile_url" IS NOT NULL');
    return this;
  }

  /// Filter where status equals [value].
  FreezedAdvancedUserQueryBuilder statusEqualTo(UserStatus value) {
    _whereConditions.add('"status" = ?');
    _whereArgs.add(value.index);
    return this;
  }

  /// Filter where status is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder statusIn(Iterable<UserStatus> values) =>
      _addIn('"status"', values.map((value) => value.index));

  /// Filter where priority equals [value].
  FreezedAdvancedUserQueryBuilder priorityEqualTo(Priority? value) {
    if (value == null) {
      _whereConditions.add('"priority" IS NULL');
    } else {
      _whereConditions.add('"priority" = ?');
      _whereArgs.add(value.index);
    }
    return this;
  }

  /// Filter where priority is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder priorityIn(Iterable<Priority> values) =>
      _addIn('"priority"', values.map((value) => value.index));

  /// Filter where priority is null.
  FreezedAdvancedUserQueryBuilder priorityIsNull() {
    _whereConditions.add('"priority" IS NULL');
    return this;
  }

  /// Filter where priority is not null.
  FreezedAdvancedUserQueryBuilder priorityIsNotNull() {
    _whereConditions.add('"priority" IS NOT NULL');
    return this;
  }

  /// Filter where createdAt equals [value].
  FreezedAdvancedUserQueryBuilder createdAtEqualTo(DateTime value) {
    _whereConditions.add('"created_at" = ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is after [value].
  FreezedAdvancedUserQueryBuilder createdAtAfter(DateTime value) {
    _whereConditions.add('"created_at" > ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is before [value].
  FreezedAdvancedUserQueryBuilder createdAtBefore(DateTime value) {
    _whereConditions.add('"created_at" < ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is between [start] and [end].
  FreezedAdvancedUserQueryBuilder createdAtBetween(
    DateTime start,
    DateTime end,
  ) {
    _whereConditions.add('"created_at" BETWEEN ? AND ?');
    _whereArgs.add(start.millisecondsSinceEpoch);
    _whereArgs.add(end.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  FreezedAdvancedUserQueryBuilder createdAtIn(Iterable<DateTime> values) =>
      _addIn(
        '"created_at"',
        values.map((value) => value.millisecondsSinceEpoch),
      );

  /// Filter where isVerified is true.
  FreezedAdvancedUserQueryBuilder isVerifiedIsTrue() {
    _whereConditions.add('"is_verified" = ?');
    _whereArgs.add(1);
    return this;
  }

  /// Filter where isVerified is false.
  FreezedAdvancedUserQueryBuilder isVerifiedIsFalse() {
    _whereConditions.add('"is_verified" = ?');
    _whereArgs.add(0);
    return this;
  }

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
  FreezedAdvancedUserQueryBuilder anyOf(
    List<void Function(FreezedAdvancedUserQueryBuilder q)> alternatives,
  ) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    for (final addFilters in alternatives) {
      final query = FreezedAdvancedUserQueryBuilder(_database);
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

  FreezedAdvancedUserQueryBuilder _addIn(
    String column,
    Iterable<Object> values,
  ) {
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
  FreezedAdvancedUserQueryBuilder sortByIdAsc() {
    _orderBy
      ..clear()
      ..add('"id" ASC');
    return this;
  }

  /// Sort by id in descending order.
  FreezedAdvancedUserQueryBuilder sortByIdDesc() {
    _orderBy
      ..clear()
      ..add('"id" DESC');
    return this;
  }

  /// Then sort by id in ascending order.
  FreezedAdvancedUserQueryBuilder thenByIdAsc() {
    _orderBy.add('"id" ASC');
    return this;
  }

  /// Then sort by id in descending order.
  FreezedAdvancedUserQueryBuilder thenByIdDesc() {
    _orderBy.add('"id" DESC');
    return this;
  }

  /// Sort by name in ascending order.
  FreezedAdvancedUserQueryBuilder sortByNameAsc() {
    _orderBy
      ..clear()
      ..add('"name" ASC');
    return this;
  }

  /// Sort by name in descending order.
  FreezedAdvancedUserQueryBuilder sortByNameDesc() {
    _orderBy
      ..clear()
      ..add('"name" DESC');
    return this;
  }

  /// Then sort by name in ascending order.
  FreezedAdvancedUserQueryBuilder thenByNameAsc() {
    _orderBy.add('"name" ASC');
    return this;
  }

  /// Then sort by name in descending order.
  FreezedAdvancedUserQueryBuilder thenByNameDesc() {
    _orderBy.add('"name" DESC');
    return this;
  }

  /// Sort by loginDuration in ascending order.
  FreezedAdvancedUserQueryBuilder sortByLoginDurationAsc() {
    _orderBy
      ..clear()
      ..add('"login_duration" ASC');
    return this;
  }

  /// Sort by loginDuration in descending order.
  FreezedAdvancedUserQueryBuilder sortByLoginDurationDesc() {
    _orderBy
      ..clear()
      ..add('"login_duration" DESC');
    return this;
  }

  /// Then sort by loginDuration in ascending order.
  FreezedAdvancedUserQueryBuilder thenByLoginDurationAsc() {
    _orderBy.add('"login_duration" ASC');
    return this;
  }

  /// Then sort by loginDuration in descending order.
  FreezedAdvancedUserQueryBuilder thenByLoginDurationDesc() {
    _orderBy.add('"login_duration" DESC');
    return this;
  }

  /// Sort by profileUrl in ascending order.
  FreezedAdvancedUserQueryBuilder sortByProfileUrlAsc() {
    _orderBy
      ..clear()
      ..add('"profile_url" ASC');
    return this;
  }

  /// Sort by profileUrl in descending order.
  FreezedAdvancedUserQueryBuilder sortByProfileUrlDesc() {
    _orderBy
      ..clear()
      ..add('"profile_url" DESC');
    return this;
  }

  /// Then sort by profileUrl in ascending order.
  FreezedAdvancedUserQueryBuilder thenByProfileUrlAsc() {
    _orderBy.add('"profile_url" ASC');
    return this;
  }

  /// Then sort by profileUrl in descending order.
  FreezedAdvancedUserQueryBuilder thenByProfileUrlDesc() {
    _orderBy.add('"profile_url" DESC');
    return this;
  }

  /// Sort by status in ascending order.
  FreezedAdvancedUserQueryBuilder sortByStatusAsc() {
    _orderBy
      ..clear()
      ..add('"status" ASC');
    return this;
  }

  /// Sort by status in descending order.
  FreezedAdvancedUserQueryBuilder sortByStatusDesc() {
    _orderBy
      ..clear()
      ..add('"status" DESC');
    return this;
  }

  /// Then sort by status in ascending order.
  FreezedAdvancedUserQueryBuilder thenByStatusAsc() {
    _orderBy.add('"status" ASC');
    return this;
  }

  /// Then sort by status in descending order.
  FreezedAdvancedUserQueryBuilder thenByStatusDesc() {
    _orderBy.add('"status" DESC');
    return this;
  }

  /// Sort by priority in ascending order.
  FreezedAdvancedUserQueryBuilder sortByPriorityAsc() {
    _orderBy
      ..clear()
      ..add('"priority" ASC');
    return this;
  }

  /// Sort by priority in descending order.
  FreezedAdvancedUserQueryBuilder sortByPriorityDesc() {
    _orderBy
      ..clear()
      ..add('"priority" DESC');
    return this;
  }

  /// Then sort by priority in ascending order.
  FreezedAdvancedUserQueryBuilder thenByPriorityAsc() {
    _orderBy.add('"priority" ASC');
    return this;
  }

  /// Then sort by priority in descending order.
  FreezedAdvancedUserQueryBuilder thenByPriorityDesc() {
    _orderBy.add('"priority" DESC');
    return this;
  }

  /// Sort by createdAt in ascending order.
  FreezedAdvancedUserQueryBuilder sortByCreatedAtAsc() {
    _orderBy
      ..clear()
      ..add('"created_at" ASC');
    return this;
  }

  /// Sort by createdAt in descending order.
  FreezedAdvancedUserQueryBuilder sortByCreatedAtDesc() {
    _orderBy
      ..clear()
      ..add('"created_at" DESC');
    return this;
  }

  /// Then sort by createdAt in ascending order.
  FreezedAdvancedUserQueryBuilder thenByCreatedAtAsc() {
    _orderBy.add('"created_at" ASC');
    return this;
  }

  /// Then sort by createdAt in descending order.
  FreezedAdvancedUserQueryBuilder thenByCreatedAtDesc() {
    _orderBy.add('"created_at" DESC');
    return this;
  }

  /// Sort by isVerified in ascending order.
  FreezedAdvancedUserQueryBuilder sortByIsVerifiedAsc() {
    _orderBy
      ..clear()
      ..add('"is_verified" ASC');
    return this;
  }

  /// Sort by isVerified in descending order.
  FreezedAdvancedUserQueryBuilder sortByIsVerifiedDesc() {
    _orderBy
      ..clear()
      ..add('"is_verified" DESC');
    return this;
  }

  /// Then sort by isVerified in ascending order.
  FreezedAdvancedUserQueryBuilder thenByIsVerifiedAsc() {
    _orderBy.add('"is_verified" ASC');
    return this;
  }

  /// Then sort by isVerified in descending order.
  FreezedAdvancedUserQueryBuilder thenByIsVerifiedDesc() {
    _orderBy.add('"is_verified" DESC');
    return this;
  }

  /// Limit the number of results.
  FreezedAdvancedUserQueryBuilder limit(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _limit = value;
    return this;
  }

  /// Skip [value] results.
  FreezedAdvancedUserQueryBuilder offset(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _offset = value;
    return this;
  }

  /// Execute the query and return all matching records.
  Future<List<FreezedAdvancedUser>> findAll() async {
    final sql = toSql();
    final result = await _database.query(sql, _whereArgs);
    return result.toMapList().map(_FreezedAdvancedUserFromMap).toList();
  }

  /// Execute the query and return the first matching record.
  Future<FreezedAdvancedUser?> findFirst() async {
    final result = await _database.query(
      _buildQuery(limitOverride: 1),
      _whereArgs,
    );
    final rows = result.toMapList();
    return rows.isEmpty ? null : _FreezedAdvancedUserFromMap(rows.first);
  }

  /// Count the number of matching records.
  Future<int> count() async {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final sql =
        'SELECT COUNT(*) as count FROM "freezed_advanced_users"$whereClause';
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
  Stream<List<FreezedAdvancedUser>> watch({
    Duration pollInterval = const Duration(milliseconds: 500),
  }) {
    final database = _database;
    if (database is! SharedSqliteDatabase) {
      throw StateError('Watch the database, not a transaction.');
    }
    return database
        .watch(
          toSql(),
          const ['freezed_advanced_users'],
          arguments: arguments,
          pollInterval: pollInterval,
        )
        .map(
          (result) =>
              result.toMapList().map(_FreezedAdvancedUserFromMap).toList(),
        );
  }

  /// Delete all matching records.
  ///
  /// With a limit or offset, only the records that [findAll] would return
  /// are deleted.
  Future<int> deleteAll() async {
    if (_limit != null || _offset != null) {
      return _database.delete(
        'freezed_advanced_users',
        where: '"id" IN (${_buildQuery(columns: '"id"')})',
        whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
      );
    }
    final whereClause = _whereConditions.isEmpty
        ? null
        : _whereConditions.join(' AND ');
    return _database.delete(
      'freezed_advanced_users',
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
    return 'SELECT $columns FROM "freezed_advanced_users"$whereClause$orderClause$limitClause$offsetClause';
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Generated repository for [FreezedAdvancedUser].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class FreezedAdvancedUserRepository {
  /// The database, or the transaction to work in.
  final SharedSqliteExecutor database;

  const FreezedAdvancedUserRepository(this.database);

  /// Inserts a new FreezedAdvancedUser into the database.
  /// Returns the ID of the inserted row.
  Future<int?> insert(FreezedAdvancedUser entity) async {
    final rowId = await database.insert('freezed_advanced_users', {
      'id': ?entity.id,
      'name': entity.name,
      'login_duration': entity.loginDuration?.inMilliseconds,
      'profile_url': entity.profileUrl?.toString(),
      'status': entity.status.index,
      'priority': entity.priority?.index,
      'created_at': entity.createdAt.millisecondsSinceEpoch,
      'is_verified': entity.isVerified ? 1 : 0,
    });
    return rowId;
  }

  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<int>> insertBatch(List<FreezedAdvancedUser> entities) async {
    return database.insertAll('freezed_advanced_users', [
      for (final entity in entities)
        {
          'id': ?entity.id,
          'name': entity.name,
          'login_duration': entity.loginDuration?.inMilliseconds,
          'profile_url': entity.profileUrl?.toString(),
          'status': entity.status.index,
          'priority': entity.priority?.index,
          'created_at': entity.createdAt.millisecondsSinceEpoch,
          'is_verified': entity.isVerified ? 1 : 0,
        },
    ]);
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<FreezedAdvancedUser> entities) =>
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
    Future<int> Function(FreezedAdvancedUserRepository repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(FreezedAdvancedUserRepository(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };

  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<int> upsert(FreezedAdvancedUser entity) async {
    final id = entity.id;
    if (id == null) return (await insert(entity))!;
    await database.upsert(
      'freezed_advanced_users',
      {
        'id': id,
        'name': entity.name,
        'login_duration': entity.loginDuration?.inMilliseconds,
        'profile_url': entity.profileUrl?.toString(),
        'status': entity.status.index,
        'priority': entity.priority?.index,
        'created_at': entity.createdAt.millisecondsSinceEpoch,
        'is_verified': entity.isVerified ? 1 : 0,
      },
      conflictColumns: const ['id'],
    );
    return id;
  }

  /// Finds a FreezedAdvancedUser by its ID.
  /// Returns null if not found.
  Future<FreezedAdvancedUser?> findById(int? id) async {
    final result = await database.query(
      'SELECT * FROM "freezed_advanced_users" WHERE "id" = ? LIMIT 1',
      [id],
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return null;

    return _FreezedAdvancedUserFromMap(rows.first);
  }

  /// Finds all FreezedAdvancedUsers in the database.
  Future<List<FreezedAdvancedUser>> findAll() async {
    final result = await database.query(
      'SELECT * FROM "freezed_advanced_users"',
    );

    return result.toMapList().map(_FreezedAdvancedUserFromMap).toList();
  }

  /// Updates an existing FreezedAdvancedUser in the database.
  /// Returns the number of rows affected.
  Future<int> update(FreezedAdvancedUser entity) async {
    return database.update(
      'freezed_advanced_users',
      {
        'name': entity.name,
        'login_duration': entity.loginDuration?.inMilliseconds,
        'profile_url': entity.profileUrl?.toString(),
        'status': entity.status.index,
        'priority': entity.priority?.index,
        'created_at': entity.createdAt.millisecondsSinceEpoch,
        'is_verified': entity.isVerified ? 1 : 0,
      },
      where: '"id" = ?',
      whereArgs: [entity.id],
    );
  }

  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [FreezedAdvancedUserSchema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.
  Future<int> updatePartial(int id, Map<String, Object?> updates) async {
    return database.update(
      'freezed_advanced_users',
      updates,
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a FreezedAdvancedUser by its ID.
  /// Returns the number of rows deleted.
  Future<int> delete(int? id) async {
    return database.delete(
      'freezed_advanced_users',
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes all records from the table.
  /// Returns the number of rows deleted.
  Future<int> deleteAll() async {
    return database.delete('freezed_advanced_users');
  }

  /// Returns the total count of records in the table.
  Future<int> count() async {
    final result = await database.query(
      'SELECT COUNT(*) as count FROM "freezed_advanced_users"',
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return 0;

    return rows.first['count'] as int;
  }

  /// Creates a new query builder for type-safe queries.
  FreezedAdvancedUserQueryBuilder queryBuilder() {
    return FreezedAdvancedUserQueryBuilder(database);
  }

  /// Executes a custom query and returns the results as FreezedAdvancedUser objects.
  Future<List<FreezedAdvancedUser>> query(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    final result = await database.query(sql, arguments);
    return result.toMapList().map(_FreezedAdvancedUserFromMap).toList();
  }
}
