import 'dart:io';

void main() {
  const packagePubspecs = [
    'shared_sqlite/shared_sqlite/pubspec.yaml',
    'shared_sqlite/shared_sqlite_platform_interface/pubspec.yaml',
    'shared_sqlite/shared_sqlite_android/pubspec.yaml',
    'shared_sqlite/shared_sqlite_ios/pubspec.yaml',
    'shared_sqlite/shared_sqlite_web/pubspec.yaml',
    'shared_sqlite_annotations/pubspec.yaml',
    'shared_sqlite_generator/pubspec.yaml',
  ];
  const podspec =
      'shared_sqlite/shared_sqlite_ios/ios/shared_sqlite_ios.podspec';
  const extensionConfig =
      'shared_sqlite/shared_sqlite/extension/devtools/config.yaml';

  final releaseVersion = _firstMatch(
    packagePubspecs.first,
    RegExp(r'^version:\s*([^\s]+)', multiLine: true),
  );
  for (final packagePubspec in packagePubspecs.skip(1)) {
    final packageVersion = _firstMatch(
      packagePubspec,
      RegExp(r'^version:\s*([^\s]+)', multiLine: true),
    );
    _checkVersion(packagePubspec, packageVersion, releaseVersion);
  }
  final podVersion = _firstMatch(
    podspec,
    RegExp(r"s\.version\s*=\s*'([^']+)'"),
  );
  _checkVersion(podspec, podVersion, releaseVersion);
  final extensionVersion = _firstMatch(
    extensionConfig,
    RegExp(r'^version:\s*([^\s]+)', multiLine: true),
  );
  _checkVersion(extensionConfig, extensionVersion, releaseVersion);
}

void _checkVersion(String path, String actual, String expected) {
  if (actual != expected) {
    stderr.writeln(
      'Version mismatch: $path is $actual but release version is $expected.',
    );
    exitCode = 1;
  }
}

String _firstMatch(String path, RegExp pattern) {
  final match = pattern.firstMatch(File(path).readAsStringSync());
  if (match == null) {
    stderr.writeln('Could not read a version from $path.');
    exit(1);
  }
  return match.group(1)!;
}
