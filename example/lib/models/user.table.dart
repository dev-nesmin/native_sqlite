// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, prefer_single_quotes, lines_longer_than_80_chars, depend_on_referenced_packages, unused_element, unused_import

// **************************************************************************
// TableGenerator
// **************************************************************************

part of 'user.dart';

/// Generated table schema for [User].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
abstract class UserSchema {
  static const String tableName = 'users';

  static const String createTableSql =
      'CREATE TABLE "users" ("id" INTEGER PRIMARY KEY AUTOINCREMENT, "name" TEXT NOT NULL, "email" TEXT NOT NULL UNIQUE, "phone_number" TEXT, "address" TEXT, "age" INTEGER NOT NULL DEFAULT 18, "is_active" INTEGER NOT NULL DEFAULT 1, "created_at" INTEGER NOT NULL, "updated_at" INTEGER)';

  static const List<String> indexSql = [
    'CREATE INDEX "idx_users_email" ON "users" ("email")',
    'CREATE INDEX "idx_users_created_at" ON "users" ("created_at")',
    'CREATE UNIQUE INDEX "idx_users_phone" ON "users" ("phone_number")',
  ];

  // Column names
  static const String ID = 'id';
  static const String NAME = 'name';
  static const String EMAIL = 'email';
  static const String PHONE_NUMBER = 'phone_number';
  static const String ADDRESS = 'address';
  static const String AGE = 'age';
  static const String IS_ACTIVE = 'is_active';
  static const String CREATED_AT = 'created_at';
  static const String UPDATED_AT = 'updated_at';

  /// Describes this table to `shared_sqlite_http_sync`.
  static const ({String table, Map<String, String> types}) sync = (
    table: tableName,
    types: {
      'is_active': 'boolean',
      'created_at': 'dateTime',
      'updated_at': 'dateTime',
    },
  );
}

User _UserFromMap(Map<String, Object?> map) {
  return User(
    id: map['id'] as int?,
    name: map['name'] as String,
    email: map['email'] as String,
    phoneNumber: map['phone_number'] as String?,
    address: map['address'] as String?,
    age: map['age'] as int,
    isActive: (map['is_active'] as int) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    updatedAt: map['updated_at'] != null
        ? DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int)
        : null,
  );
}

/// Generated query builder for [User].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class UserQueryBuilder {
  final SharedSqliteExecutor _database;
  final List<String> _whereConditions = [];
  final List<Object?> _whereArgs = [];
  final List<String> _orderBy = [];
  int? _limit;
  int? _offset;

  UserQueryBuilder(this._database);

  /// Filter where id equals [value].
  UserQueryBuilder idEqualTo(int? value) {
    if (value == null) {
      _whereConditions.add('"id" IS NULL');
    } else {
      _whereConditions.add('"id" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where id is greater than [value].
  UserQueryBuilder idGreaterThan(int value) {
    _whereConditions.add('"id" > ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is less than [value].
  UserQueryBuilder idLessThan(int value) {
    _whereConditions.add('"id" < ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is between [min] and [max].
  UserQueryBuilder idBetween(int min, int max) {
    _whereConditions.add('"id" BETWEEN ? AND ?');
    _whereArgs.add(min);
    _whereArgs.add(max);
    return this;
  }

  /// Filter where id is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder idIn(Iterable<int> values) => _addIn('"id"', values);

  /// Filter where id is null.
  UserQueryBuilder idIsNull() {
    _whereConditions.add('"id" IS NULL');
    return this;
  }

  /// Filter where id is not null.
  UserQueryBuilder idIsNotNull() {
    _whereConditions.add('"id" IS NOT NULL');
    return this;
  }

  /// Filter where name equals [value].
  UserQueryBuilder nameEqualTo(String value) {
    _whereConditions.add('"name" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where name contains [value].
  UserQueryBuilder nameContains(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name starts with [value].
  UserQueryBuilder nameStartsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where name ends with [value].
  UserQueryBuilder nameEndsWith(String value) {
    _whereConditions.add('"name" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where name is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder nameIn(Iterable<String> values) => _addIn('"name"', values);

  /// Filter where email equals [value].
  UserQueryBuilder emailEqualTo(String value) {
    _whereConditions.add('"email" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where email contains [value].
  UserQueryBuilder emailContains(String value) {
    _whereConditions.add('"email" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where email starts with [value].
  UserQueryBuilder emailStartsWith(String value) {
    _whereConditions.add('"email" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where email ends with [value].
  UserQueryBuilder emailEndsWith(String value) {
    _whereConditions.add('"email" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where email is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder emailIn(Iterable<String> values) =>
      _addIn('"email"', values);

  /// Filter where phoneNumber equals [value].
  UserQueryBuilder phoneNumberEqualTo(String? value) {
    if (value == null) {
      _whereConditions.add('"phone_number" IS NULL');
    } else {
      _whereConditions.add('"phone_number" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where phoneNumber contains [value].
  UserQueryBuilder phoneNumberContains(String value) {
    _whereConditions.add('"phone_number" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where phoneNumber starts with [value].
  UserQueryBuilder phoneNumberStartsWith(String value) {
    _whereConditions.add('"phone_number" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where phoneNumber ends with [value].
  UserQueryBuilder phoneNumberEndsWith(String value) {
    _whereConditions.add('"phone_number" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where phoneNumber is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder phoneNumberIn(Iterable<String> values) =>
      _addIn('"phone_number"', values);

  /// Filter where phoneNumber is null.
  UserQueryBuilder phoneNumberIsNull() {
    _whereConditions.add('"phone_number" IS NULL');
    return this;
  }

  /// Filter where phoneNumber is not null.
  UserQueryBuilder phoneNumberIsNotNull() {
    _whereConditions.add('"phone_number" IS NOT NULL');
    return this;
  }

  /// Filter where address equals [value].
  UserQueryBuilder addressEqualTo(String? value) {
    if (value == null) {
      _whereConditions.add('"address" IS NULL');
    } else {
      _whereConditions.add('"address" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where address contains [value].
  UserQueryBuilder addressContains(String value) {
    _whereConditions.add('"address" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where address starts with [value].
  UserQueryBuilder addressStartsWith(String value) {
    _whereConditions.add('"address" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where address ends with [value].
  UserQueryBuilder addressEndsWith(String value) {
    _whereConditions.add('"address" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where address is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder addressIn(Iterable<String> values) =>
      _addIn('"address"', values);

  /// Filter where address is null.
  UserQueryBuilder addressIsNull() {
    _whereConditions.add('"address" IS NULL');
    return this;
  }

  /// Filter where address is not null.
  UserQueryBuilder addressIsNotNull() {
    _whereConditions.add('"address" IS NOT NULL');
    return this;
  }

  /// Filter where age equals [value].
  UserQueryBuilder ageEqualTo(int value) {
    _whereConditions.add('"age" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where age is greater than [value].
  UserQueryBuilder ageGreaterThan(int value) {
    _whereConditions.add('"age" > ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where age is less than [value].
  UserQueryBuilder ageLessThan(int value) {
    _whereConditions.add('"age" < ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where age is between [min] and [max].
  UserQueryBuilder ageBetween(int min, int max) {
    _whereConditions.add('"age" BETWEEN ? AND ?');
    _whereArgs.add(min);
    _whereArgs.add(max);
    return this;
  }

  /// Filter where age is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder ageIn(Iterable<int> values) => _addIn('"age"', values);

  /// Filter where isActive is true.
  UserQueryBuilder isActiveIsTrue() {
    _whereConditions.add('"is_active" = ?');
    _whereArgs.add(1);
    return this;
  }

  /// Filter where isActive is false.
  UserQueryBuilder isActiveIsFalse() {
    _whereConditions.add('"is_active" = ?');
    _whereArgs.add(0);
    return this;
  }

  /// Filter where createdAt equals [value].
  UserQueryBuilder createdAtEqualTo(DateTime value) {
    _whereConditions.add('"created_at" = ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is after [value].
  UserQueryBuilder createdAtAfter(DateTime value) {
    _whereConditions.add('"created_at" > ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is before [value].
  UserQueryBuilder createdAtBefore(DateTime value) {
    _whereConditions.add('"created_at" < ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is between [start] and [end].
  UserQueryBuilder createdAtBetween(DateTime start, DateTime end) {
    _whereConditions.add('"created_at" BETWEEN ? AND ?');
    _whereArgs.add(start.millisecondsSinceEpoch);
    _whereArgs.add(end.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where createdAt is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder createdAtIn(Iterable<DateTime> values) => _addIn(
    '"created_at"',
    values.map((value) => value.millisecondsSinceEpoch),
  );

  /// Filter where updatedAt equals [value].
  UserQueryBuilder updatedAtEqualTo(DateTime? value) {
    if (value == null) {
      _whereConditions.add('"updated_at" IS NULL');
    } else {
      _whereConditions.add('"updated_at" = ?');
      _whereArgs.add(value.millisecondsSinceEpoch);
    }
    return this;
  }

  /// Filter where updatedAt is after [value].
  UserQueryBuilder updatedAtAfter(DateTime value) {
    _whereConditions.add('"updated_at" > ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where updatedAt is before [value].
  UserQueryBuilder updatedAtBefore(DateTime value) {
    _whereConditions.add('"updated_at" < ?');
    _whereArgs.add(value.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where updatedAt is between [start] and [end].
  UserQueryBuilder updatedAtBetween(DateTime start, DateTime end) {
    _whereConditions.add('"updated_at" BETWEEN ? AND ?');
    _whereArgs.add(start.millisecondsSinceEpoch);
    _whereArgs.add(end.millisecondsSinceEpoch);
    return this;
  }

  /// Filter where updatedAt is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  UserQueryBuilder updatedAtIn(Iterable<DateTime> values) => _addIn(
    '"updated_at"',
    values.map((value) => value.millisecondsSinceEpoch),
  );

  /// Filter where updatedAt is null.
  UserQueryBuilder updatedAtIsNull() {
    _whereConditions.add('"updated_at" IS NULL');
    return this;
  }

  /// Filter where updatedAt is not null.
  UserQueryBuilder updatedAtIsNotNull() {
    _whereConditions.add('"updated_at" IS NOT NULL');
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
  UserQueryBuilder anyOf(List<void Function(UserQueryBuilder q)> alternatives) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    for (final addFilters in alternatives) {
      final query = UserQueryBuilder(_database);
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

  UserQueryBuilder _addIn(String column, Iterable<Object> values) {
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
  UserQueryBuilder sortByIdAsc() {
    _orderBy
      ..clear()
      ..add('"id" ASC');
    return this;
  }

  /// Sort by id in descending order.
  UserQueryBuilder sortByIdDesc() {
    _orderBy
      ..clear()
      ..add('"id" DESC');
    return this;
  }

  /// Then sort by id in ascending order.
  UserQueryBuilder thenByIdAsc() {
    _orderBy.add('"id" ASC');
    return this;
  }

  /// Then sort by id in descending order.
  UserQueryBuilder thenByIdDesc() {
    _orderBy.add('"id" DESC');
    return this;
  }

  /// Sort by name in ascending order.
  UserQueryBuilder sortByNameAsc() {
    _orderBy
      ..clear()
      ..add('"name" ASC');
    return this;
  }

  /// Sort by name in descending order.
  UserQueryBuilder sortByNameDesc() {
    _orderBy
      ..clear()
      ..add('"name" DESC');
    return this;
  }

  /// Then sort by name in ascending order.
  UserQueryBuilder thenByNameAsc() {
    _orderBy.add('"name" ASC');
    return this;
  }

  /// Then sort by name in descending order.
  UserQueryBuilder thenByNameDesc() {
    _orderBy.add('"name" DESC');
    return this;
  }

  /// Sort by email in ascending order.
  UserQueryBuilder sortByEmailAsc() {
    _orderBy
      ..clear()
      ..add('"email" ASC');
    return this;
  }

  /// Sort by email in descending order.
  UserQueryBuilder sortByEmailDesc() {
    _orderBy
      ..clear()
      ..add('"email" DESC');
    return this;
  }

  /// Then sort by email in ascending order.
  UserQueryBuilder thenByEmailAsc() {
    _orderBy.add('"email" ASC');
    return this;
  }

  /// Then sort by email in descending order.
  UserQueryBuilder thenByEmailDesc() {
    _orderBy.add('"email" DESC');
    return this;
  }

  /// Sort by phoneNumber in ascending order.
  UserQueryBuilder sortByPhoneNumberAsc() {
    _orderBy
      ..clear()
      ..add('"phone_number" ASC');
    return this;
  }

  /// Sort by phoneNumber in descending order.
  UserQueryBuilder sortByPhoneNumberDesc() {
    _orderBy
      ..clear()
      ..add('"phone_number" DESC');
    return this;
  }

  /// Then sort by phoneNumber in ascending order.
  UserQueryBuilder thenByPhoneNumberAsc() {
    _orderBy.add('"phone_number" ASC');
    return this;
  }

  /// Then sort by phoneNumber in descending order.
  UserQueryBuilder thenByPhoneNumberDesc() {
    _orderBy.add('"phone_number" DESC');
    return this;
  }

  /// Sort by address in ascending order.
  UserQueryBuilder sortByAddressAsc() {
    _orderBy
      ..clear()
      ..add('"address" ASC');
    return this;
  }

  /// Sort by address in descending order.
  UserQueryBuilder sortByAddressDesc() {
    _orderBy
      ..clear()
      ..add('"address" DESC');
    return this;
  }

  /// Then sort by address in ascending order.
  UserQueryBuilder thenByAddressAsc() {
    _orderBy.add('"address" ASC');
    return this;
  }

  /// Then sort by address in descending order.
  UserQueryBuilder thenByAddressDesc() {
    _orderBy.add('"address" DESC');
    return this;
  }

  /// Sort by age in ascending order.
  UserQueryBuilder sortByAgeAsc() {
    _orderBy
      ..clear()
      ..add('"age" ASC');
    return this;
  }

  /// Sort by age in descending order.
  UserQueryBuilder sortByAgeDesc() {
    _orderBy
      ..clear()
      ..add('"age" DESC');
    return this;
  }

  /// Then sort by age in ascending order.
  UserQueryBuilder thenByAgeAsc() {
    _orderBy.add('"age" ASC');
    return this;
  }

  /// Then sort by age in descending order.
  UserQueryBuilder thenByAgeDesc() {
    _orderBy.add('"age" DESC');
    return this;
  }

  /// Sort by isActive in ascending order.
  UserQueryBuilder sortByIsActiveAsc() {
    _orderBy
      ..clear()
      ..add('"is_active" ASC');
    return this;
  }

  /// Sort by isActive in descending order.
  UserQueryBuilder sortByIsActiveDesc() {
    _orderBy
      ..clear()
      ..add('"is_active" DESC');
    return this;
  }

  /// Then sort by isActive in ascending order.
  UserQueryBuilder thenByIsActiveAsc() {
    _orderBy.add('"is_active" ASC');
    return this;
  }

  /// Then sort by isActive in descending order.
  UserQueryBuilder thenByIsActiveDesc() {
    _orderBy.add('"is_active" DESC');
    return this;
  }

  /// Sort by createdAt in ascending order.
  UserQueryBuilder sortByCreatedAtAsc() {
    _orderBy
      ..clear()
      ..add('"created_at" ASC');
    return this;
  }

  /// Sort by createdAt in descending order.
  UserQueryBuilder sortByCreatedAtDesc() {
    _orderBy
      ..clear()
      ..add('"created_at" DESC');
    return this;
  }

  /// Then sort by createdAt in ascending order.
  UserQueryBuilder thenByCreatedAtAsc() {
    _orderBy.add('"created_at" ASC');
    return this;
  }

  /// Then sort by createdAt in descending order.
  UserQueryBuilder thenByCreatedAtDesc() {
    _orderBy.add('"created_at" DESC');
    return this;
  }

  /// Sort by updatedAt in ascending order.
  UserQueryBuilder sortByUpdatedAtAsc() {
    _orderBy
      ..clear()
      ..add('"updated_at" ASC');
    return this;
  }

  /// Sort by updatedAt in descending order.
  UserQueryBuilder sortByUpdatedAtDesc() {
    _orderBy
      ..clear()
      ..add('"updated_at" DESC');
    return this;
  }

  /// Then sort by updatedAt in ascending order.
  UserQueryBuilder thenByUpdatedAtAsc() {
    _orderBy.add('"updated_at" ASC');
    return this;
  }

  /// Then sort by updatedAt in descending order.
  UserQueryBuilder thenByUpdatedAtDesc() {
    _orderBy.add('"updated_at" DESC');
    return this;
  }

  /// Limit the number of results.
  UserQueryBuilder limit(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _limit = value;
    return this;
  }

  /// Skip [value] results.
  UserQueryBuilder offset(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _offset = value;
    return this;
  }

  /// Execute the query and return all matching records.
  Future<List<User>> findAll() async {
    final sql = toSql();
    final result = await _database.query(sql, _whereArgs);
    return result.toMapList().map(_UserFromMap).toList();
  }

  /// Execute the query and return the first matching record.
  Future<User?> findFirst() async {
    final result = await _database.query(
      _buildQuery(limitOverride: 1),
      _whereArgs,
    );
    final rows = result.toMapList();
    return rows.isEmpty ? null : _UserFromMap(rows.first);
  }

  /// Count the number of matching records.
  Future<int> count() async {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final sql = 'SELECT COUNT(*) as count FROM "users"$whereClause';
    final result = await _database.query(sql, _whereArgs);
    final rows = result.toMapList();
    return rows.isEmpty ? 0 : rows.first['count'] as int;
  }

  /// Adds up age of the matching records, which is 0 if there are none.
  Future<int> sumAge() async => (await _aggregate('SUM', '"age"') ?? 0).toInt();

  /// The average age of the matching records, or null if there is none.
  Future<double?> avgAge() async =>
      (await _aggregate('AVG', '"age"'))?.toDouble();

  /// The smallest age of the matching records, or null if there is none.
  Future<int?> minAge() async => (await _aggregate('MIN', '"age"'))?.toInt();

  /// The largest age of the matching records, or null if there is none.
  Future<int?> maxAge() async => (await _aggregate('MAX', '"age"'))?.toInt();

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

  /// The earliest updatedAt of the matching records, or null if there is none.
  Future<DateTime?> minUpdatedAt() async {
    final millis = await _aggregate('MIN', '"updated_at"');
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis.toInt());
  }

  /// The latest updatedAt of the matching records, or null if there is none.
  Future<DateTime?> maxUpdatedAt() async {
    final millis = await _aggregate('MAX', '"updated_at"');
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
  Stream<List<User>> watch({
    Duration pollInterval = const Duration(milliseconds: 500),
  }) {
    final database = _database;
    if (database is! SharedSqliteDatabase) {
      throw StateError('Watch the database, not a transaction.');
    }
    return database
        .watch(
          toSql(),
          const ['users'],
          arguments: arguments,
          pollInterval: pollInterval,
        )
        .map((result) => result.toMapList().map(_UserFromMap).toList());
  }

  /// Delete all matching records.
  ///
  /// With a limit or offset, only the records that [findAll] would return
  /// are deleted.
  Future<int> deleteAll() async {
    if (_limit != null || _offset != null) {
      return _database.delete(
        'users',
        where: '"id" IN (${_buildQuery(columns: '"id"')})',
        whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
      );
    }
    final whereClause = _whereConditions.isEmpty
        ? null
        : _whereConditions.join(' AND ');
    return _database.delete(
      'users',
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
    return 'SELECT $columns FROM "users"$whereClause$orderClause$limitClause$offsetClause';
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Generated repository for [User].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class UserRepository {
  /// The database, or the transaction to work in.
  final SharedSqliteExecutor database;

  const UserRepository(this.database);

  /// Inserts a new User into the database.
  /// Returns the ID of the inserted row.
  Future<int?> insert(User entity) async {
    final rowId = await database.insert('users', {
      'id': ?entity.id,
      'name': entity.name,
      'email': entity.email,
      'phone_number': entity.phoneNumber,
      'address': entity.address,
      'age': entity.age,
      'is_active': entity.isActive ? 1 : 0,
      'created_at': entity.createdAt.millisecondsSinceEpoch,
      'updated_at': entity.updatedAt?.millisecondsSinceEpoch,
    });
    return rowId;
  }

  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<int>> insertBatch(List<User> entities) async {
    return database.insertAll('users', [
      for (final entity in entities)
        {
          'id': ?entity.id,
          'name': entity.name,
          'email': entity.email,
          'phone_number': entity.phoneNumber,
          'address': entity.address,
          'age': entity.age,
          'is_active': entity.isActive ? 1 : 0,
          'created_at': entity.createdAt.millisecondsSinceEpoch,
          'updated_at': entity.updatedAt?.millisecondsSinceEpoch,
        },
    ]);
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<User> entities) =>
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
    Future<int> Function(UserRepository repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(UserRepository(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };

  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<int> upsert(User entity) async {
    final id = entity.id;
    if (id == null) return (await insert(entity))!;
    await database.upsert(
      'users',
      {
        'id': id,
        'name': entity.name,
        'email': entity.email,
        'phone_number': entity.phoneNumber,
        'address': entity.address,
        'age': entity.age,
        'is_active': entity.isActive ? 1 : 0,
        'created_at': entity.createdAt.millisecondsSinceEpoch,
        'updated_at': entity.updatedAt?.millisecondsSinceEpoch,
      },
      conflictColumns: const ['id'],
    );
    return id;
  }

  /// Finds a User by its ID.
  /// Returns null if not found.
  Future<User?> findById(int? id) async {
    final result = await database.query(
      'SELECT * FROM "users" WHERE "id" = ? LIMIT 1',
      [id],
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return null;

    return _UserFromMap(rows.first);
  }

  /// Finds all Users in the database.
  Future<List<User>> findAll() async {
    final result = await database.query('SELECT * FROM "users"');

    return result.toMapList().map(_UserFromMap).toList();
  }

  /// Updates an existing User in the database.
  /// Returns the number of rows affected.
  Future<int> update(User entity) async {
    return database.update(
      'users',
      {
        'name': entity.name,
        'email': entity.email,
        'phone_number': entity.phoneNumber,
        'address': entity.address,
        'age': entity.age,
        'is_active': entity.isActive ? 1 : 0,
        'created_at': entity.createdAt.millisecondsSinceEpoch,
        'updated_at': entity.updatedAt?.millisecondsSinceEpoch,
      },
      where: '"id" = ?',
      whereArgs: [entity.id],
    );
  }

  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [UserSchema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.
  Future<int> updatePartial(int id, Map<String, Object?> updates) async {
    return database.update(
      'users',
      updates,
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a User by its ID.
  /// Returns the number of rows deleted.
  Future<int> delete(int? id) async {
    return database.delete('users', where: '"id" = ?', whereArgs: [id]);
  }

  /// Deletes all records from the table.
  /// Returns the number of rows deleted.
  Future<int> deleteAll() async {
    return database.delete('users');
  }

  /// Returns the total count of records in the table.
  Future<int> count() async {
    final result = await database.query(
      'SELECT COUNT(*) as count FROM "users"',
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return 0;

    return rows.first['count'] as int;
  }

  /// Creates a new query builder for type-safe queries.
  UserQueryBuilder queryBuilder() {
    return UserQueryBuilder(database);
  }

  /// Executes a custom query and returns the results as User objects.
  Future<List<User>> query(String sql, [List<Object?>? arguments]) async {
    final result = await database.query(sql, arguments);
    return result.toMapList().map(_UserFromMap).toList();
  }
}
