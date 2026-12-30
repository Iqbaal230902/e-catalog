import 'package:decimal/decimal.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox_entry.dart';
import '../../products/domain/product.dart';

/// Satu baris belanja yang sedang diisi.
class PurchaseLine {
  PurchaseLine(this.product, {ProductUnit? unit, this.qtyText = '', this.total})
    : unit = unit ?? product.base;

  final Product product;
  ProductUnit unit;
  String qtyText;
  int? total;

  /// `null` berarti memakai hitungan server dari masa tahan segar.
  DateTime? expiresOn;

  Decimal? get qty {
    final value = parseQty(qtyText);
    return value != null && value > Decimal.zero ? value : null;
  }

  int? get costPerUnit => _cost(Decimal.one);
  int? get costPerBase => _cost(unit.factor);

  int? _cost(Decimal factor) {
    final (amount, paid) = (qty, total);
    if (amount == null || paid == null) return null;
    return (Decimal.fromInt(paid) / (amount * factor)).round().toInt();
  }

  /// Modal naik lebih dari 5%.
  bool get isCostlier {
    final (now, before) = (costPerBase, product.costRupiah);
    return now != null &&
        before != null &&
        before > 0 &&
        now * 100 > before * 105;
  }

  DateTime? get sellBefore =>
      expiresOn ??
      (product.isFresh
          ? DateTime.now().add(Duration(days: product.freshDays ?? 0))
          : null);
}

OutboxEntry purchaseEntry(
  List<PurchaseLine> lines, {
  String? supplierId,
  String? note,
  DateTime? at,
}) {
  final id = newRef();
  final time = recordTime(at);
  final stock = <String, Decimal>{};
  for (final line in lines) {
    stock[line.product.id] =
        (stock[line.product.id] ?? Decimal.zero) +
        (line.qty! * line.unit.factor).round(scale: 3);
  }
  return OutboxEntry(
    id: id,
    kind: OutboxKind.purchase,
    path: '/transactions/purchases',
    at: time,
    amount: lines.fold(0, (sum, line) => sum + line.total!),
    stock: stock,
    items: [
      for (final line in lines)
        OutboxItem(
          productId: line.product.id,
          unitId: line.unit.id,
          name: line.product.name,
          unit: line.unit.name,
          qty: line.qty!,
          amount: line.total!,
        ),
    ],
    body: {
      'clientRef': id,
      'occurredAt': time.toUtc().toIso8601String(),
      'supplierId': ?supplierId,
      'note': ?note,
      'items': [
        for (final line in lines)
          {
            'productId': line.product.id,
            'productUnitId': line.unit.id,
            'qty': line.qty.toString(),
            'subtotal': line.total,
            if (line.expiresOn case final date?) 'expiresOn': isoDate(date),
          },
      ],
    },
  );
}

/// Membuka lagi belanja yang ditolak server.
List<PurchaseLine> purchaseLinesOf(OutboxEntry entry, List<Product> products) =>
    [
      for (final item in (entry.body['items'] as List).cast<Json>())
        for (final product in products)
          if (product.id == item['productId'])
            PurchaseLine(
              product,
              unit: product.unitById(item['productUnitId'] as String),
              qtyText: editableQty(Decimal.parse(item['qty'] as String)),
              total: item['subtotal'] as int,
            )..expiresOn = DateTime.tryParse('${item['expiresOn']}'),
    ];
