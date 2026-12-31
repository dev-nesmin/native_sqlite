import 'dart:io';

/// Every published package, in the order pub.dev needs them: a package comes
/// after the packages it depends on.
const _packages = [
  'shared_sqlite_annotations',
  'shared_sqlite/shared_sqlite_platform_interface',
  'shared_sqlite/shared_sqlite_android',
  'shared_sqlite/shared_sqlite_ios',
  'shared_sqlite/shared_sqlite_web',
  'shared_sqlite/shared_sqlite',
  'shared_sqlite/shared_sqlite_http_sync',
  'shared_sqlite_generator',
];
const _podspecs = [
  'shared_sqlite/shared_sqlite_ios/ios/shared_sqlite_ios.podspec',
  'shared_sqlite/shared_sqlite_http_sync/ios/shared_sqlite_http_sync.podspec',
];
const _extensionConfig =
    'shared_sqlite/shared_sqlite/extension/devtools/config.yaml';
const _readmes = [
  'shared_sqlite/shared_sqlite/README.md',
  'shared_sqlite/shared_sqlite_http_sync/README.md',
  'shared_sqlite_generator/README.md',
];

final _version = RegExp(r'^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$');
final _pubspecVersion = RegExp(r'^(version:\s*)(\S+)', multiLine: true);
final _podVersion = RegExp(r"(s\.version\s*=\s*')([^']+)");

/// A caret constraint on one of this repository's packages.
final _constraint = RegExp(
  r'^(  shared_sqlite\w*:\s*\^)(\S+)',
  multiLine: true,
);

/// Keeps all packages on one version.
///
/// `set <version>` writes a new version everywhere and starts its changelog
/// entries. `check [version]` fails if any file disagrees with the others, or
/// with the given version. `packages` prints the publishing order.
void main(List<String> arguments) {
  switch (arguments) {
    case ['set', final version] when _version.hasMatch(version):
      _set(version);
    case ['check']:
      _check(_read(_pubspec(_packages.first), _pubspecVersion).single);
    case ['check', final version]:
      _check(version);
    case ['packages']:
      _packages.forEach(stdout.writeln);
    default:
      stderr.writeln(
        'Usage: dart tool/release.dart <set 1.2.3 | check [1.2.3] | packages>',
      );
      exitCode = 64;
  }
}

/// The files that contain the version, with the pattern that finds it.
Iterable<(String, RegExp)> get _locations sync* {
  for (final package in _packages) {
    yield (_pubspec(package), _pubspecVersion);
    yield (_pubspec(package), _constraint);
  }
  for (final podspec in _podspecs) {
    yield (podspec, _podVersion);
  }
  yield (_extensionConfig, _pubspecVersion);
  for (final readme in _readmes) {
    yield (readme, _constraint);
  }
}

void _set(String version) {
  for (final (path, pattern) in _locations) {
    final file = File(path);
    file.writeAsStringSync(
      file.readAsStringSync().replaceAllMapped(
        pattern,
        (match) => '${match[1]}$version',
      ),
    );
  }
  for (final package in _packages) {
    final changelog = File('$package/CHANGELOG.md');
    final text = changelog.readAsStringSync();
    if (_hasEntry(text, version)) continue;
    changelog.writeAsStringSync(
      '## $version\n\n- Update to shared_sqlite $version.\n\n$text',
    );
  }
  stdout.writeln('Set $version. Now describe the changes in each CHANGELOG.');
}

void _check(String version) {
  final problems = [
    for (final (path, pattern) in _locations)
      for (final found in _read(path, pattern))
        if (found != version) '$path has $found',
    for (final package in _packages)
      if (!_hasEntry(File('$package/CHANGELOG.md').readAsStringSync(), version))
        '$package/CHANGELOG.md has no entry',
  ];
  if (problems.isEmpty) {
    stdout.writeln('All packages are at $version.');
    return;
  }
  stderr
    ..writeln('Expected version $version everywhere, but:')
    ..writeAll(problems.map((problem) => '  $problem\n'));
  exitCode = 1;
}

String _pubspec(String package) => '$package/pubspec.yaml';

bool _hasEntry(String changelog, String version) =>
    changelog.split('\n').contains('## $version');

/// The versions in [path]. Only constraints may be absent.
List<String> _read(String path, RegExp pattern) {
  final found = [
    for (final match in pattern.allMatches(File(path).readAsStringSync()))
      match[2]!,
  ];
  if (found.isEmpty && pattern != _constraint) {
    throw StateError('Could not read a version from $path.');
  }
  return found;
}
