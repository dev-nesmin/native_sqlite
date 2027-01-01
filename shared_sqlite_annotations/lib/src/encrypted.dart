/// Stores a field encrypted, on Android and iOS.
///
/// The generated Dart, Kotlin and Swift code encrypts the value before it is
/// written and decrypts it after it is read. The plugin creates the key on the
/// device and protects it with the Android Keystore or the iOS Keychain.
///
/// ```dart
/// @DbTable(name: 'patients')
/// class Patient {
///   @PrimaryKey(autoIncrement: true)
///   final int? id;
///
///   final String city;
///
///   @Encrypted()
///   final String diagnosis;
///
///   const Patient({this.id, required this.city, required this.diagnosis});
/// }
/// ```
///
/// Use `@DbTable(encrypted: true)` for a whole table, and `@Encrypted(false)`
/// for a field of it that has to stay readable, such as one you search by.
///
/// **Decide before your first release.** Encryption can't be turned on for an
/// existing field or table, and can't be turned off again. The generator
/// rejects such a change, because the stored values can't be converted.
///
/// An encrypted field can't be a primary key, a foreign key, unique, part of
/// an index or have a `defaultValue`, and queries can't filter or sort by it.
/// A `null` is stored as it is, so it is visible that a value is missing.
class Encrypted {
  /// Encrypts the field, or keeps it readable if [enabled] is false.
  const Encrypted([this.enabled = true]);

  /// Whether the field is stored encrypted.
  final bool enabled;
}
