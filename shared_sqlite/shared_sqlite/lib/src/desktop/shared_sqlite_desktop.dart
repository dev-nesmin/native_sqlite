import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';
import 'package:sqlite3/open.dart' as sqlite3;

import '../testing/shared_sqlite_ffi.dart';

/// Dart-only SQLite implementation for Windows and Linux Flutter apps.
///
/// It uses the same `package:sqlite3` FFI backend and conformance-tested
/// behavior as [SharedSqliteFfi], while storing databases in a persistent
/// per-user data directory instead of a temporary test directory.
final class SharedSqliteDesktop extends SharedSqliteFfi {
  /// Creates a desktop backend, optionally overriding its storage [directory].
  SharedSqliteDesktop({String? directory})
    : super(directory: directory ?? defaultDirectory.path);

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

  /// Absolute path of the SQLite library to load on Windows: a `sqlite3.dll`
  /// next to [executable], otherwise the copy that ships with Windows.
  ///
  /// `package:sqlite3` asks for `sqlite3.dll` by name only, which lets Windows
  /// load it from the working directory or `PATH`.
  @visibleForTesting
  static String windowsLibraryPath({
    required String executable,
    required String systemRoot,
    required bool Function(String path) exists,
  }) {
    final directory = executable.substring(0, executable.lastIndexOf(r'\'));
    final bundled = '$directory\\sqlite3.dll';
    return exists(bundled) ? bundled : '$systemRoot\\System32\\winsqlite3.dll';
  }

  static DynamicLibrary _openWindowsLibrary() => DynamicLibrary.open(
    windowsLibraryPath(
      executable: Platform.resolvedExecutable,
      systemRoot: Platform.environment['SystemRoot'] ?? r'C:\Windows',
      exists: (path) => File(path).existsSync(),
    ),
  );

  /// Registers this Dart-only desktop implementation with Flutter.
  ///
  /// This runs before `main`, so an app can still choose its own library with
  /// `open.overrideFor` from `package:sqlite3/open.dart`.
  static void registerWith() {
    sqlite3.open.overrideFor(
      sqlite3.OperatingSystem.windows,
      _openWindowsLibrary,
    );
    SharedSqlitePlatform.instance = SharedSqliteDesktop();
  }
}
