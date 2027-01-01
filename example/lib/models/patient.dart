import 'package:flutter/foundation.dart';
import 'package:shared_sqlite/shared_sqlite.dart';

part 'patient.table.dart';

/// Every field of an encrypted table is encrypted, except the keys and those
/// marked with `@Encrypted(false)`. This can't be changed after the release.
@DbTable(
  name: 'patients',
  encrypted: true,
  indexes: [
    ['city'],
  ],
)
class Patient {
  @PrimaryKey(autoIncrement: true)
  final int? id;

  final String fullName;

  /// Readable, so that patients can be found by city.
  @Encrypted(false)
  final String city;

  final DateTime birthDate;
  final double? weight;
  final bool isInsured;

  @JsonField()
  final List<String> allergies;

  const Patient({
    this.id,
    required this.fullName,
    required this.city,
    required this.birthDate,
    this.weight,
    required this.isInsured,
    this.allergies = const [],
  });

  /// Only phones protect the key, so other platforms reject encrypted fields.
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}
