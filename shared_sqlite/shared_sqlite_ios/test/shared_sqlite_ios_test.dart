import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite_ios/shared_sqlite_ios.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

// The FFI calls need the Swift runtime and are covered by the example's
// integration tests; the shared bridge logic is tested in the platform
// interface package.
void main() {
  test('registers itself as the platform implementation', () {
    SharedSqliteIOS.registerWith();
    expect(SharedSqlitePlatform.instance, isA<SharedSqliteIOS>());
  });
}
