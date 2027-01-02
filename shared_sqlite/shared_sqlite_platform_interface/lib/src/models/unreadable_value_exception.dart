/// An encrypted value can't be decrypted on this device, now or later.
///
/// Its key is gone, for example because the database comes from a backup of
/// another device, or the stored value was changed or never encrypted. Trying
/// again doesn't help: delete the row, and load it again if you can. Every
/// other failure, such as a key store that is unavailable for a moment, has
/// another type.
final class UnreadableValueException implements Exception {
  /// Creates an exception with a [message] that contains no stored data.
  const UnreadableValueException(this.message);

  /// Marks this exception in the replies of Kotlin and Swift, where SQLite's
  /// own codes are positive.
  static const nativeCode = -2;

  /// Why the value can't be read.
  final String message;

  @override
  String toString() => 'UnreadableValueException: $message';
}
