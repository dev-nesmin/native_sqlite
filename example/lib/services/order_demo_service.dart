import 'package:shared_sqlite/shared_sqlite.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/user.dart';

/// Transaction and batch examples shared by the UI and host tests.
final class OrderDemoService {
  const OrderDemoService(this.database);

  final SharedSqliteDatabase database;

  /// Creates an order and decrements stock as one atomic operation.
  ///
  /// [forceFailure] exists solely for the rollback demonstration and tests.
  Future<int> placeOrder({
    required int userId,
    required int productId,
    required int quantity,
    required double totalPrice,
    OrderStatus status = OrderStatus.pending,
    String? notes,
    bool forceFailure = false,
  }) {
    if (quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'must be positive');
    }

    return database.transaction((transaction) async {
      final changed = await transaction.execute(
        'UPDATE "${ProductSchema.tableName}" '
        'SET "${ProductSchema.STOCK}" = "${ProductSchema.STOCK}" - ? '
        'WHERE "${ProductSchema.ID}" = ? '
        'AND "${ProductSchema.STOCK}" >= ?',
        [quantity, productId, quantity],
      );
      if (changed != 1) {
        throw StateError('Product is missing or has insufficient stock.');
      }

      final orderId = await OrderRepository(transaction).insert(
        Order(
          userId: userId,
          productId: productId,
          quantity: quantity,
          totalPrice: totalPrice,
          status: status,
          notes: notes,
        ),
      );

      if (forceFailure) {
        throw StateError('Forced failure after both writes.');
      }
      return orderId!;
    });
  }

  Future<int> stockFor(int productId) async {
    final result = await database.query(
      'SELECT "${ProductSchema.STOCK}" '
      'FROM "${ProductSchema.tableName}" '
      'WHERE "${ProductSchema.ID}" = ?',
      [productId],
    );
    final rows = result.toMapList();
    if (rows.isEmpty) throw StateError('Product $productId does not exist.');
    return rows.single[ProductSchema.STOCK] as int;
  }

  /// Inserts [count] users in one native batch.
  Future<int> insertUsersBatch({
    required int count,
    required String uniquePrefix,
  }) async {
    if (count < 0) {
      throw ArgumentError.value(count, 'count', 'must not be negative');
    }

    final ids = await UserRepository(database).insertBatch([
      for (var index = 0; index < count; index++)
        User(
          name: 'Batch User $index',
          email: '$uniquePrefix-$index@example.com',
          age: 18 + (index % 70),
        ),
    ]);
    return ids.length;
  }
}
