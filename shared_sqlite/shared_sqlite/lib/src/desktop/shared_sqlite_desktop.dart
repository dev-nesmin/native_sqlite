import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

import '../testing/shared_sqlite_ffi.dart';

/// Dart-only SQLite implementation for macOS, Windows and Linux Flutter
/// apps.
///
/// It uses the same `package:sqlite3` FFI backend and conformance-tested
/// behavior as [SharedSqliteFfi], while storing databases in a persistent
/// per-user data directory instead of a temporary test directory.
final class SharedSqliteDesktop extends SharedSqliteFfi {
  /// Creates a desktop backend, optionally overriding its storage [directory].
  SharedSqliteDesktop({String? directory})
    : super(directory: directory ?? defaultDirectory.path);

  // The inherited methods only imitate encryption, for tests.
  @override
  Future<List<Object?>> encryptValues(
    String databaseName,
    List<Object?> values,
  ) async => throw UnsupportedError(_noEncryption);

  @override
  Future<List<Object?>> decryptValues(
    String databaseName,
    List<Object?> values,
  ) async => throw UnsupportedError(_noEncryption);

  static const _noEncryption =
      'Encrypted fields are only supported on Android and iOS.';

  /// Default persistent directory used by the desktop implementation.
  ///
  /// It is named after the app's executable, so different apps of one user do
  /// not share databases.
  static Directory get defaultDirectory {
    final environment = Platform.environment;
    if (Platform.isWindows) {
      final base =
          environment['APPDATA'] ??
          '${environment['USERPROFILE'] ?? Directory.current.path}'
              '${Platform.pathSeparator}AppData'
              '${Platform.pathSeparator}Roaming';
      return _appDirectory(base);
    }
    if (Platform.isLinux) {
      final home = environment['HOME'] ?? Directory.current.path;
      final base =
          environment['XDG_DATA_HOME'] ??
          '$home${Platform.pathSeparator}.local'
              '${Platform.pathSeparator}share';
      return _appDirectory(base);
    }
    if (Platform.isMacOS) {
      // In a sandboxed app, HOME is the app's own container.
      final home = environment['HOME'] ?? Directory.current.path;
      return _appDirectory('$home/Library/Application Support');
    }
    return Directory(
      '${Directory.current.path}${Platform.pathSeparator}.shared_sqlite',
    );
  }

  static Directory _appDirectory(String base) => Directory(
    [
      base,
      executableName(Platform.resolvedExecutable),
      'shared_sqlite',
    ].join(Platform.pathSeparator),
  );

  /// File name of [executable] without its directory and `.exe` extension.
  @visibleForTesting
  static String executableName(String executable) => executable
      .split(RegExp(r'[\\/]'))
      .last
      .replaceFirst(RegExp(r'\.exe$', caseSensitive: false), '');

  /// Registers this Dart-only desktop implementation with Flutter.
  static void registerWith() {
    SharedSqlitePlatform.instance = SharedSqliteDesktop();
  }
}
