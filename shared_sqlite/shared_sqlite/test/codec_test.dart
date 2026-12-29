import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_sqlite/shared_sqlite.dart';

void main() {
  test('SharedSqliteCodec round-trips JSON values', () {
    final encoded = SharedSqliteCodec.jsonEncode({
      'name': 'shared_sqlite',
      'values': [1, true, null],
    });

    expect(SharedSqliteCodec.jsonDecode(encoded), {
      'name': 'shared_sqlite',
      'values': [1, true, null],
    });
  });

  test('SharedSqliteCodec validates BLOB values for generated parts', () {
    final value = Uint8List.fromList([0, 127, 255]);

    expect(SharedSqliteCodec.asBlob(value), same(value));
    expect(
      () => SharedSqliteCodec.asBlob('not a blob'),
      throwsA(isA<TypeError>()),
    );
  });
}
