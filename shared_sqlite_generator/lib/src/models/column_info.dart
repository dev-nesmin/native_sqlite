import 'package:analyzer/dart/element/type.dart';
import 'package:shared_sqlite_generator/src/helpers/type_utils.dart';

/// Information about a column/field in a table.
class ColumnInfo {
  ColumnInfo({
    required this.dartName,
    required this.sqlName,
    required this.dartType,
    required this.sqlType,
    required this.isPrimaryKey,
    required this.isAutoIncrement,
    required this.isNullable,
    required this.isUnique,
    this.defaultValue,
    this.foreignKeyTable,
    this.foreignKeyColumn,
    this.foreignKeyOnDelete,
    this.foreignKeyOnUpdate,
    this.enumType = 'ordinal',
    this.converterExpression,
    this.converterStorageType,
    this.isJsonField = false,
    this.useLocalUuid = false,
    this.isEncrypted = false,
  });

  /// The Dart field name.
  final String dartName;

  /// The SQL column name.
  final String sqlName;

  /// The Dart type.
  final DartType dartType;

  /// The SQL type.
  final SqlType sqlType;

  /// Whether this is a primary key column.
  final bool isPrimaryKey;

  /// Whether this is an auto-increment column.
  final bool isAutoIncrement;

  /// Whether this column can be null.
  final bool isNullable;

  /// Whether this column has a unique constraint.
  final bool isUnique;

  /// The default value for this column.
  final String? defaultValue;

  /// The foreign key table name (if this is a foreign key).
  final String? foreignKeyTable;

  /// The foreign key column name (if this is a foreign key).
  final String? foreignKeyColumn;

  /// The foreign key ON DELETE action.
  final String? foreignKeyOnDelete;

  /// The foreign key ON UPDATE action.
  final String? foreignKeyOnUpdate;

  /// The enum storage type ('ordinal', 'name', or 'value').
  final String enumType;

  /// The type converter expression (e.g., 'const ColorConverter()').
  /// If present, this will be used for serialization/deserialization.
  final String? converterExpression;

  /// The SQL-facing Dart type `S` from `TypeConverter<DartType, S>`.
  final DartType? converterStorageType;

  /// Whether this field should be serialized as JSON.
  final bool isJsonField;

  /// Whether this column uses a locally generated UUID.
  final bool useLocalUuid;

  /// Whether the value is stored encrypted.
  final bool isEncrypted;

  /// Whether this column has a foreign key constraint.
  bool get hasForeignKey => foreignKeyTable != null;

  /// Whether this column uses a custom type converter.
  bool get hasConverter => converterExpression != null;

  /// Gets the serialization expression for this column.
  String serializeExpression(String accessor) {
    if (hasConverter) {
      // Use custom converter
      final nullCheck = isNullable ? '$accessor != null ? ' : '';
      final nullSuffix = isNullable ? ' : null' : '';
      // Use ! for nullable values since we already checked != null
      final bang = isNullable ? '!' : '';
      return '$nullCheck$converterExpression.toSql($accessor$bang)$nullSuffix';
    }

    if (isJsonField) {
      // Use JSON encoding
      final nullCheck = isNullable ? '$accessor != null ? ' : '';
      final nullSuffix = isNullable ? ' : null' : '';
      final baseType = TypeUtils.getBaseTypeName(dartType);

      if (_isJsonNative(dartType)) {
        return '${nullCheck}SharedSqliteCodec.jsonEncode($accessor)$nullSuffix';
      } else if (baseType.startsWith('List<')) {
        // List of custom objects - need to map to toJson()
        // Use ! for nullable lists since we already checked != null
        final bang = isNullable ? '!' : '';
        return '${nullCheck}SharedSqliteCodec.jsonEncode($accessor$bang.map((e) => e.toJson()).toList())$nullSuffix';
      } else {
        // Custom object with toJson() method
        // Use ! for nullable objects since we already checked != null
        final bang = isNullable ? '!' : '';
        return '${nullCheck}SharedSqliteCodec.jsonEncode($accessor$bang.toJson())$nullSuffix';
      }
    }

    return TypeUtils.generateSerializeExpression(
      dartType,
      accessor,
      enumType: enumType,
    );
  }

  /// Gets the deserialization expression for this column.
  String deserializeExpression(String accessor) {
    if (hasConverter) {
      // Use custom converter
      // Need to cast the map value to the SQL storage type
      final nullCheck = isNullable ? '$accessor != null ? ' : '';
      final nullSuffix = isNullable ? ' : null' : '';
      final storedValue = sqlType == SqlType.blob
          ? 'SharedSqliteCodec.asBlob($accessor)'
          : '$accessor as ${_getSqlDartType()}';
      return '$nullCheck$converterExpression.fromSql($storedValue)$nullSuffix';
    }

    if (isJsonField) {
      // Use JSON decoding
      final nullCheck = isNullable ? '$accessor != null ? ' : '';
      final nullSuffix = isNullable ? ' : null' : '';
      final baseType = TypeUtils.getBaseTypeName(dartType);

      if (_isJsonNative(dartType)) {
        final decoded = 'SharedSqliteCodec.jsonDecode($accessor as String)';
        return '$nullCheck${_castJson(dartType, decoded)}$nullSuffix';
      } else if (baseType.startsWith('List<')) {
        // List of custom objects - need to extract inner type and map fromJson
        // Extract the inner type from List<Type>
        final innerType = baseType.substring(
          5,
          baseType.length - 1,
        ); // Remove 'List<' and '>'
        return '$nullCheck(SharedSqliteCodec.jsonDecode($accessor as String) as List).map((e) => $innerType.fromJson(e as Map<String, dynamic>)).toList()$nullSuffix';
      } else {
        // Custom object with fromJson() factory constructor
        return '$nullCheck$baseType.fromJson(SharedSqliteCodec.jsonDecode($accessor as String) as Map<String, dynamic>)$nullSuffix';
      }
    }

    return TypeUtils.generateDeserializeExpression(
      dartType,
      accessor,
      enumType: enumType,
    );
  }

  /// Whether `dart:convert` reads and writes [type] without `toJson` and
  /// `fromJson`.
  static bool _isJsonNative(DartType type) {
    if (type is DynamicType || type.isDartCoreMap) return true;
    if (type.isDartCoreList) return _isJsonNative(_typeArguments(type).single);
    return _isJsonScalar(type);
  }

  static bool _isJsonScalar(DartType type) =>
      type.isDartCoreObject ||
      type.isDartCoreString ||
      type.isDartCoreInt ||
      type.isDartCoreDouble ||
      type.isDartCoreNum ||
      type.isDartCoreBool;

  static List<DartType> _typeArguments(DartType type) =>
      (type as InterfaceType).typeArguments;

  /// Whether `jsonDecode` itself returns [type], so that a cast is enough.
  static bool _isDecodedType(DartType type) {
    if (type is DynamicType || _isJsonScalar(type)) return true;
    if (!type.isDartCoreList && !type.isDartCoreMap) return false;
    return _typeArguments(type).last is DynamicType;
  }

  /// Converts the `jsonDecode` result [value] to the JSON-native [type],
  /// whose nullability the caller has handled.
  ///
  /// `jsonDecode` returns `List<dynamic>` and `Map<String, dynamic>`, which
  /// are not subtypes of e.g. `List<int>`.
  static String _castJson(DartType type, String value) {
    if (type is DynamicType) return value;
    if (_isDecodedType(type)) {
      return '$value as ${TypeUtils.getBaseTypeName(type)}';
    }
    final arguments = _typeArguments(type);
    final names = arguments.map((t) => t.getDisplayString()).join(', ');
    final element = arguments.last;
    if (_isDecodedType(element) || !_isJsonNative(element)) {
      final collection = type.isDartCoreList ? 'List' : 'Map';
      return '($value as $collection).cast<$names>()';
    }
    final cast = _castJson(element, 'e');
    final convert = TypeUtils.isNullable(element)
        ? 'e == null ? null : $cast'
        : cast;
    return type.isDartCoreList
        ? '($value as List).map((e) => $convert).toList()'
        : '($value as Map).map((k, e) => MapEntry(k as '
              '${arguments.first.getDisplayString()}, $convert))';
  }

  /// Gets the display type name.
  String get typeDisplayName => dartType.getDisplayString();

  /// Gets the Dart type that corresponds to the SQL storage type.
  /// Used for casting when deserializing with converters.
  String _getSqlDartType() {
    final converterType = converterStorageType;
    if (converterType != null) {
      final baseType = TypeUtils.getBaseTypeName(converterType);
      return baseType;
    }
    switch (sqlType) {
      case SqlType.integer:
        return 'int';
      case SqlType.real:
        return 'double';
      case SqlType.text:
        return 'String';
      case SqlType.blob:
        return 'Uint8List';
      case SqlType.numeric:
        return 'num';
    }
  }

  @override
  String toString() {
    return 'ColumnInfo($dartName: $sqlName $sqlType, PK: $isPrimaryKey)';
  }
}
