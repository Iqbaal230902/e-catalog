import 'package:decimal/decimal.dart';

import '../../../core/sync/outbox_entry.dart';
import '../../products/domain/product.dart';

OutboxEntry wasteEntry({
  required Product product,
  required ProductUnit unit,
  required Decimal qty,
  required String reason,
  String? note,
  DateTime? at,
}) {
  final id = newRef();
  final time = recordTime(at);
  return OutboxEntry(
    id: id,
    kind: OutboxKind.waste,
    path: '/transactions/wastes',
    at: time,
    stock: {product.id: -(qty * unit.factor).round(scale: 3)},
    items: [
      OutboxItem(
        productId: product.id,
        unitId: unit.id,
        name: product.name,
        unit: unit.name,
        qty: qty,
        amount: 0,
      ),
    ],
    body: {
      'clientRef': id,
      'occurredAt': time.toUtc().toIso8601String(),
      'note': ?note,
      'items': [
        {
          'productId': product.id,
          'productUnitId': unit.id,
          'qty': qty.toString(),
          'reason': reason,
        },
      ],
    },
  );
}
