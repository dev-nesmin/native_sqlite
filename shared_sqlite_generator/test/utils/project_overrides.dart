import 'dart:io';

import 'package:path/path.dart' as p;

/// Redirects the builders' `dart:io` access to project files (generated
/// schemas and the configuration) into [project], so tests don't need to
/// change the process-wide working directory.
final class ProjectOverrides extends IOOverrides {
  ProjectOverrides(this.project);

  final Directory project;

  String _resolve(String path) =>
      path.startsWith('lib/generated') ||
          path == 'shared_sqlite_config.yaml' ||
          path == 'pubspec.yaml'
      ? p.join(project.path, path)
      : path;

  @override
  File createFile(String path) => super.createFile(_resolve(path));

  @override
  Directory createDirectory(String path) =>
      super.createDirectory(_resolve(path));
}
