// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, prefer_single_quotes, lines_longer_than_80_chars, depend_on_referenced_packages, unused_element, unused_import

// **************************************************************************
// TableGenerator
// **************************************************************************

part of 'patient.dart';

/// Generated table schema for [Patient].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
abstract class PatientSchema {
  static const String tableName = 'patients';

  static const String createTableSql =
      'CREATE TABLE "patients" ("id" INTEGER PRIMARY KEY AUTOINCREMENT, "full_name" TEXT ENCRYPTED NOT NULL, "city" TEXT NOT NULL, "birth_date" INTEGER ENCRYPTED NOT NULL, "weight" REAL ENCRYPTED, "is_insured" INTEGER ENCRYPTED NOT NULL, "allergies" TEXT ENCRYPTED NOT NULL)';

  static const List<String> indexSql = [
    'CREATE INDEX "idx_patients_city" ON "patients" ("city")',
  ];

  // Column names
  static const String ID = 'id';
  static const String FULL_NAME = 'full_name';
  static const String CITY = 'city';
  static const String BIRTH_DATE = 'birth_date';
  static const String WEIGHT = 'weight';
  static const String IS_INSURED = 'is_insured';
  static const String ALLERGIES = 'allergies';

  /// Columns stored encrypted. The repository handles them.
  ///
  /// For your own SQL, see [SharedSqliteDatabase.encryptRow] and
  /// [SharedSqliteDatabase.decryptRows].
  static const Set<String> encryptedColumns = {
    'full_name',
    'birth_date',
    'weight',
    'is_insured',
    'allergies',
  };

  /// Describes this table to `shared_sqlite_http_sync`.
  static const ({String table, Map<String, String> types}) sync = (
    table: tableName,
    types: {
      'birth_date': 'dateTime',
      'is_insured': 'boolean',
      'allergies': 'json',
    },
  );
}

Patient _PatientFromMap(Map<String, Object?> map) {
  return Patient(
    id: map['id'] as int?,
    fullName: map['full_name'] as String,
    city: map['city'] as String,
    birthDate: DateTime.fromMillisecondsSinceEpoch(map['birth_date'] as int),
    weight: map['weight'] as double?,
    isInsured: (map['is_insured'] as int) == 1,
    allergies: (SharedSqliteCodec.jsonDecode(
      map['allergies'] as String,
    ) as List).cast<String>(),
  );
}

/// Generated query builder for [Patient].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class PatientQueryBuilder {
  final SharedSqliteExecutor _database;
  final List<String> _whereConditions = [];
  final List<Object?> _whereArgs = [];
  final List<String> _orderBy = [];
  int? _limit;
  int? _offset;

  PatientQueryBuilder(this._database);

  /// Filter where id equals [value].
  PatientQueryBuilder idEqualTo(int? value) {
    if (value == null) {
      _whereConditions.add('"id" IS NULL');
    } else {
      _whereConditions.add('"id" = ?');
      _whereArgs.add(value);
    }
    return this;
  }

  /// Filter where id is greater than [value].
  PatientQueryBuilder idGreaterThan(int value) {
    _whereConditions.add('"id" > ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is less than [value].
  PatientQueryBuilder idLessThan(int value) {
    _whereConditions.add('"id" < ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where id is between [min] and [max].
  PatientQueryBuilder idBetween(int min, int max) {
    _whereConditions.add('"id" BETWEEN ? AND ?');
    _whereArgs.add(min);
    _whereArgs.add(max);
    return this;
  }

  /// Filter where id is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  PatientQueryBuilder idIn(Iterable<int> values) => _addIn('"id"', values);

  /// Filter where id is null.
  PatientQueryBuilder idIsNull() {
    _whereConditions.add('"id" IS NULL');
    return this;
  }

  /// Filter where id is not null.
  PatientQueryBuilder idIsNotNull() {
    _whereConditions.add('"id" IS NOT NULL');
    return this;
  }

  /// Filter where city equals [value].
  PatientQueryBuilder cityEqualTo(String value) {
    _whereConditions.add('"city" = ?');
    _whereArgs.add(value);
    return this;
  }

  /// Filter where city contains [value].
  PatientQueryBuilder cityContains(String value) {
    _whereConditions.add('"city" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}%');
    return this;
  }

  /// Filter where city starts with [value].
  PatientQueryBuilder cityStartsWith(String value) {
    _whereConditions.add('"city" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('${_escapeLike(value)}%');
    return this;
  }

  /// Filter where city ends with [value].
  PatientQueryBuilder cityEndsWith(String value) {
    _whereConditions.add('"city" LIKE ? ESCAPE \'\\\'');
    _whereArgs.add('%${_escapeLike(value)}');
    return this;
  }

  /// Filter where city is one of [values]. Nothing matches an empty list.
  ///
  /// Android 11 and older allow 999 values in one query.
  PatientQueryBuilder cityIn(Iterable<String> values) =>
      _addIn('"city"', values);

  /// Filter where weight is null.
  PatientQueryBuilder weightIsNull() {
    _whereConditions.add('"weight" IS NULL');
    return this;
  }

  /// Filter where weight is not null.
  PatientQueryBuilder weightIsNotNull() {
    _whereConditions.add('"weight" IS NOT NULL');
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
  PatientQueryBuilder anyOf(
    List<void Function(PatientQueryBuilder q)> alternatives,
  ) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    for (final addFilters in alternatives) {
      final query = PatientQueryBuilder(_database);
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

  PatientQueryBuilder _addIn(String column, Iterable<Object> values) {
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
  PatientQueryBuilder sortByIdAsc() {
    _orderBy
      ..clear()
      ..add('"id" ASC');
    return this;
  }

  /// Sort by id in descending order.
  PatientQueryBuilder sortByIdDesc() {
    _orderBy
      ..clear()
      ..add('"id" DESC');
    return this;
  }

  /// Then sort by id in ascending order.
  PatientQueryBuilder thenByIdAsc() {
    _orderBy.add('"id" ASC');
    return this;
  }

  /// Then sort by id in descending order.
  PatientQueryBuilder thenByIdDesc() {
    _orderBy.add('"id" DESC');
    return this;
  }

  /// Sort by city in ascending order.
  PatientQueryBuilder sortByCityAsc() {
    _orderBy
      ..clear()
      ..add('"city" ASC');
    return this;
  }

  /// Sort by city in descending order.
  PatientQueryBuilder sortByCityDesc() {
    _orderBy
      ..clear()
      ..add('"city" DESC');
    return this;
  }

  /// Then sort by city in ascending order.
  PatientQueryBuilder thenByCityAsc() {
    _orderBy.add('"city" ASC');
    return this;
  }

  /// Then sort by city in descending order.
  PatientQueryBuilder thenByCityDesc() {
    _orderBy.add('"city" DESC');
    return this;
  }

  /// Limit the number of results.
  PatientQueryBuilder limit(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _limit = value;
    return this;
  }

  /// Skip [value] results.
  PatientQueryBuilder offset(int value) {
    if (value < 0)
      throw ArgumentError.value(value, 'value', 'must not be negative');
    _offset = value;
    return this;
  }

  /// Execute the query and return all matching records.
  Future<List<Patient>> findAll() async {
    final sql = toSql();
    final result = await _database.query(sql, _whereArgs);
    return (await _database.decryptRows(
      result.toMapList(),
      PatientSchema.encryptedColumns,
    )).map(_PatientFromMap).toList();
  }

  /// Execute the query and return the first matching record.
  Future<Patient?> findFirst() async {
    final result = await _database.query(
      _buildQuery(limitOverride: 1),
      _whereArgs,
    );
    final rows = await _database.decryptRows(
      result.toMapList(),
      PatientSchema.encryptedColumns,
    );
    return rows.isEmpty ? null : _PatientFromMap(rows.first);
  }

  /// Count the number of matching records.
  Future<int> count() async {
    final whereClause = _whereConditions.isEmpty
        ? ''
        : ' WHERE ${_whereConditions.join(' AND ')}';
    final sql = 'SELECT COUNT(*) as count FROM "patients"$whereClause';
    final result = await _database.query(sql, _whereArgs);
    final rows = result.toMapList();
    return rows.isEmpty ? 0 : rows.first['count'] as int;
  }

  /// Emits the matching records now and again whenever they change.
  ///
  /// Later changes to this builder don't affect the stream. Throws a
  /// [StateError] in a transaction. See [SharedSqliteDatabase.watch].
  Stream<List<Patient>> watch({
    Duration pollInterval = const Duration(milliseconds: 500),
  }) {
    final database = _database;
    if (database is! SharedSqliteDatabase) {
      throw StateError('Watch the database, not a transaction.');
    }
    return database
        .watch(
          toSql(),
          const ['patients'],
          arguments: arguments,
          pollInterval: pollInterval,
        )
        .asyncMap(
          (result) async => (await database.decryptRows(
            result.toMapList(),
            PatientSchema.encryptedColumns,
          )).map(_PatientFromMap).toList(),
        );
  }

  /// Delete all matching records.
  ///
  /// With a limit or offset, only the records that [findAll] would return
  /// are deleted.
  Future<int> deleteAll() async {
    if (_limit != null || _offset != null) {
      return _database.delete(
        'patients',
        where: '"id" IN (${_buildQuery(columns: '"id"')})',
        whereArgs: _whereArgs.isEmpty ? null : _whereArgs,
      );
    }
    final whereClause = _whereConditions.isEmpty
        ? null
        : _whereConditions.join(' AND ');
    return _database.delete(
      'patients',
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
    return 'SELECT $columns FROM "patients"$whereClause$orderClause$limitClause$offsetClause';
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Generated repository for [Patient].
///
/// Regenerate with `flutter pub run build_runner build` after changing the model.
class PatientRepository {
  /// The database, or the transaction to work in.
  final SharedSqliteExecutor database;

  const PatientRepository(this.database);

  /// Inserts a new Patient into the database.
  /// Returns the ID of the inserted row.
  Future<int?> insert(Patient entity) async {
    final rowId = await database.insert(
      'patients',
      await database.encryptRow({
        'id': ?entity.id,
        'full_name': entity.fullName,
        'city': entity.city,
        'birth_date': entity.birthDate.millisecondsSinceEpoch,
        'weight': entity.weight,
        'is_insured': entity.isInsured ? 1 : 0,
        'allergies': SharedSqliteCodec.jsonEncode(entity.allergies),
      }, PatientSchema.encryptedColumns),
    );
    return rowId;
  }

  /// Inserts all [entities] and returns their IDs in order.
  ///
  /// Either all of them are inserted or none. Much faster than calling
  /// [insert] for each.
  Future<List<int>> insertBatch(List<Patient> entities) async {
    return database.insertAll(
      'patients',
      await database.encryptRows([
        for (final entity in entities)
          {
            'id': ?entity.id,
            'full_name': entity.fullName,
            'city': entity.city,
            'birth_date': entity.birthDate.millisecondsSinceEpoch,
            'weight': entity.weight,
            'is_insured': entity.isInsured ? 1 : 0,
            'allergies': SharedSqliteCodec.jsonEncode(entity.allergies),
          },
      ], PatientSchema.encryptedColumns),
    );
  }

  /// Updates all [entities] and returns the number of rows affected.
  ///
  /// If one fails, none is updated.
  Future<int> updateBatch(List<Patient> entities) =>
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
    Future<int> Function(PatientRepository repository) action,
  ) => switch (database) {
    final SharedSqliteDatabase database => database.transaction(
      (transaction) => action(PatientRepository(transaction)),
    ),
    SharedSqliteTransaction() => action(this),
  };

  /// Inserts [entity], or updates the row that has its ID. Returns the ID.
  ///
  /// A conflict with another unique column is still an error.
  Future<int> upsert(Patient entity) async {
    final id = entity.id;
    if (id == null) return (await insert(entity))!;
    await database.upsert(
      'patients',
      await database.encryptRow({
        'id': id,
        'full_name': entity.fullName,
        'city': entity.city,
        'birth_date': entity.birthDate.millisecondsSinceEpoch,
        'weight': entity.weight,
        'is_insured': entity.isInsured ? 1 : 0,
        'allergies': SharedSqliteCodec.jsonEncode(entity.allergies),
      }, PatientSchema.encryptedColumns),
      conflictColumns: const ['id'],
    );
    return id;
  }

  /// Finds a Patient by its ID.
  /// Returns null if not found.
  Future<Patient?> findById(int? id) async {
    final result = await database.query(
      'SELECT * FROM "patients" WHERE "id" = ? LIMIT 1',
      [id],
    );

    final rows = await database.decryptRows(
      result.toMapList(),
      PatientSchema.encryptedColumns,
    );
    if (rows.isEmpty) return null;

    return _PatientFromMap(rows.first);
  }

  /// Finds all Patients in the database.
  Future<List<Patient>> findAll() async {
    final result = await database.query('SELECT * FROM "patients"');

    return (await database.decryptRows(
      result.toMapList(),
      PatientSchema.encryptedColumns,
    )).map(_PatientFromMap).toList();
  }

  /// Updates an existing Patient in the database.
  /// Returns the number of rows affected.
  Future<int> update(Patient entity) async {
    return database.update(
      'patients',
      await database.encryptRow({
        'full_name': entity.fullName,
        'city': entity.city,
        'birth_date': entity.birthDate.millisecondsSinceEpoch,
        'weight': entity.weight,
        'is_insured': entity.isInsured ? 1 : 0,
        'allergies': SharedSqliteCodec.jsonEncode(entity.allergies),
      }, PatientSchema.encryptedColumns),
      where: '"id" = ?',
      whereArgs: [entity.id],
    );
  }

  /// Updates only the columns in [updates] of the row with this [id].
  /// Returns the number of rows affected.
  ///
  /// The keys are column names, such as those in [PatientSchema]. Pass the values as
  /// they are stored, for example a date as `millisecondsSinceEpoch`.
  /// Encrypted columns are encrypted for you.
  Future<int> updatePartial(int id, Map<String, Object?> updates) async {
    return database.update(
      'patients',
      await database.encryptRow(updates, PatientSchema.encryptedColumns),
      where: '"id" = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a Patient by its ID.
  /// Returns the number of rows deleted.
  Future<int> delete(int? id) async {
    return database.delete('patients', where: '"id" = ?', whereArgs: [id]);
  }

  /// Deletes all records from the table.
  /// Returns the number of rows deleted.
  Future<int> deleteAll() async {
    return database.delete('patients');
  }

  /// Returns the total count of records in the table.
  Future<int> count() async {
    final result = await database.query(
      'SELECT COUNT(*) as count FROM "patients"',
    );

    final rows = result.toMapList();
    if (rows.isEmpty) return 0;

    return rows.first['count'] as int;
  }

  /// Creates a new query builder for type-safe queries.
  PatientQueryBuilder queryBuilder() {
    return PatientQueryBuilder(database);
  }

  /// Executes a custom query and returns the results as Patient objects.
  Future<List<Patient>> query(String sql, [List<Object?>? arguments]) async {
    final result = await database.query(sql, arguments);
    return (await database.decryptRows(
      result.toMapList(),
      PatientSchema.encryptedColumns,
    )).map(_PatientFromMap).toList();
  }
}
