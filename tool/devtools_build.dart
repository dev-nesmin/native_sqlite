import 'dart:io';

const _bootstrap =
    'shared_sqlite/shared_sqlite/extension/devtools/build/flutter_bootstrap.js';
const _record = 'shared_sqlite_inspector/build_inputs.txt';

/// Everything the compiled DevTools extension is built from.
const _inputs = [
  'shared_sqlite_inspector/lib',
  'shared_sqlite_inspector/web',
  'shared_sqlite_inspector/pubspec.yaml',
  'shared_sqlite/shared_sqlite/lib/inspector_protocol.dart',
  'pubspec.lock',
];

/// Keeps the committed DevTools extension build in step with its sources.
///
/// `finish` completes a new build: it replaces Flutter's random service-worker
/// token and records the inputs. `check` fails if an input changed since then.
/// The compiled files can't be compared directly, because dart2js orders its
/// output differently on each machine.
void main(List<String> arguments) {
  switch (arguments) {
    case ['finish']:
      _normalizeServiceWorkerToken();
      File(_record).writeAsStringSync(_describeInputs());
    case ['check']:
      final current = _describeInputs().split('\n').toSet();
      final recorded = File(_record).readAsStringSync().split('\n').toSet();
      final changed = {
        ...current.difference(recorded),
        ...recorded.difference(current),
      };
      if (changed.isEmpty) return;
      stderr
        ..writeln('The DevTools extension is out of date. Changed inputs:')
        ..writeAll({for (final line in changed) line.split(' ').last}, '\n')
        ..writeln('\nRebuild it as described in shared_sqlite_inspector.');
      exitCode = 1;
    default:
      stderr.writeln('Usage: dart tool/devtools_build.dart <finish|check>');
      exitCode = 64;
  }
}

void _normalizeServiceWorkerToken() {
  final file = File(_bootstrap);
  final token = RegExp('serviceWorkerVersion: "[^"]+"');
  final source = file.readAsStringSync();
  if (!token.hasMatch(source)) {
    throw StateError('Could not find the Flutter service-worker build token.');
  }
  file.writeAsStringSync(
    source.replaceFirst(token, 'serviceWorkerVersion: "shared-sqlite-v1"'),
  );
}

/// The Dart version and one `<git blob id> <path>` line per input file.
String _describeInputs() {
  final files = _git(['ls-files', '-co', '--exclude-standard', ..._inputs])
    ..sort();
  final ids = _git(['hash-object', ...files]);
  return [
    '${Platform.version.split(' ').first} dart',
    for (final (index, file) in files.indexed) '${ids[index]} $file',
    '',
  ].join('\n');
}

List<String> _git(List<String> arguments) {
  final result = Process.runSync('git', arguments);
  if (result.exitCode != 0) {
    throw ProcessException('git', arguments, '${result.stderr}');
  }
  return (result.stdout as String).trim().split('\n');
}
