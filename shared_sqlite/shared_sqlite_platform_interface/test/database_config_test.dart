import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

void main() {
  test('accepts only absolute directories', () {
    DatabaseConfig validate(String directory) =>
        DatabaseConfig(name: 'app', directory: directory);

    for (final directory in [
      '/data',
      r'C:\data',
      'C:/data',
      r'\\server\data',
    ]) {
      expect(() => validate(directory), returnsNormally, reason: directory);
    }
    for (final directory in ['', 'data', r'C:data', r'\data', '../data']) {
      expect(() => validate(directory), throwsArgumentError, reason: directory);
    }
  });
}
