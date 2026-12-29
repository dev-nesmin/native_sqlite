import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite_android/shared_sqlite_android.dart';
import 'package:shared_sqlite_platform_interface/shared_sqlite_platform_interface.dart';

// The JNI calls need the Android runtime and are covered by the example's
// integration tests; the shared bridge logic is tested in the platform
// interface package.
void main() {
  test('registers itself as the platform implementation', () {
    SharedSqliteAndroid.registerWith();
    expect(SharedSqlitePlatform.instance, isA<SharedSqliteAndroid>());
  });

  test('rejects App Groups before calling Kotlin', () async {
    final platform = SharedSqliteAndroid();
    const group = 'group.dev.nesmin';
    final calls = [
      () => platform.openDatabase(
        DatabaseConfig(name: 'app', iosAppGroup: group),
      ),
      () => platform.getDatabasePath('app', iosAppGroup: group),
      () => platform.databaseExists('app', iosAppGroup: group),
      () => platform.importDatabase('app', Uint8List(0), iosAppGroup: group),
      () => platform.deleteDatabase('app', iosAppGroup: group),
    ];
    for (final call in calls) {
      await expectLater(call(), throwsUnsupportedError);
    }
  });
}
