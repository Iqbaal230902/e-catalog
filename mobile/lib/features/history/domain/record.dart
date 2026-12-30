import 'package:decimal/decimal.dart';

import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox_entry.dart';

enum RecordType {
  sale('SALE'),
  purchase('PURCHASE'),
  waste('WASTE'),
  opening('OPENING'),
  adjustment('ADJUSTMENT'),
  payment('PAYMENT'),
  oldDebt('OPENING'),
  writeOff('WRITE_OFF');

  const RecordType(this.code);

  final String code;

  /// Catatan kasbon punya alamat API sendiri.
  bool get isDebtRecord => index >= payment.index;

  /// Jenis yang bisa dicatat, dan karena itu dibatalkan, lewat antrean.
  OutboxKind get kind => isDebtRecord ? OutboxKind.payment : OutboxKind.sale;

  static RecordType of(String code, {required bool isDebtRecord}) => values
      .firstWhere((t) => t.code == code && t.isDebtRecord == isDebtRecord);
}

class RecordItem {
  const RecordItem({
    required this.name,
    required this.qty,
    required this.unit,
    required this.subtotal,
    this.wasteReason,
  });

  final String name;
  final Decimal qty;
  final String unit;
  final int subtotal;
  final String? wasteReason;
}

/// Satu baris di Riwayat: transaksi stok, catatan kasbon, atau antrean di HP.
class Record {
  const Record({
    required this.id,
    required this.type,
    required this.at,
    required this.by,
    required this.byId,
    required this.amount,
    this.title = '',
    this.items = const [],
    this.debt = 0,
    this.customer,
    this.supplier,
    this.note,
    this.isPending = false,
    this.isVoided = false,
    this.canVoid = false,
    this.voidedBy,
    this.voidReason,
  });

  /// Dari `GET /transactions` (ringkas) atau `GET /transactions/{id}` (lengkap).
  factory Record.fromTransaction(Json json) => Record(
    id: json['id'] as String,
    type: RecordType.of(json['type'] as String, isDebtRecord: false),
    at: DateTime.parse(json['occurredAt'] as String).toLocal(),
    by: _name(json['createdBy'])!,
    byId: (json['createdBy'] as Json)['id'] as String,
    amount: json['totalAmount'] as int,
    debt: json['debtAmount'] as int,
    customer: _name(json['customer']),
    supplier: _name(json['supplier']),
    title: json['summary'] as String? ?? '',
    note: json['note'] as String?,
    isVoided: json['status'] == 'VOIDED',
    canVoid: json['canVoid'] as bool? ?? false,
    voidedBy: _name((json['void'] as Json?)?['by']),
    voidReason: (json['void'] as Json?)?['reason'] as String?,
    items: [
      for (final item in (json['items'] as List? ?? const []).cast<Json>())
        RecordItem(
          name: item['productName'] as String,
          qty: Decimal.parse(item['qty'] as String),
          unit: item['unitName'] as String,
          subtotal: item['subtotal'] as int,
          wasteReason: item['wasteReason'] as String?,
        ),
    ],
  );

  factory Record.fromDebtRecord(Json json) => Record(
    id: json['id'] as String,
    type: RecordType.of(json['type'] as String, isDebtRecord: true),
    at: DateTime.parse(json['occurredAt'] as String).toLocal(),
    by: _name(json['createdBy'])!,
    byId: (json['createdBy'] as Json)['id'] as String,
    amount: json['amount'] as int,
    customer: _name(json['customer']),
    note: json['note'] as String?,
    isVoided: json['status'] == 'VOIDED',
    canVoid: json['canVoid'] as bool,
    voidedBy: _name((json['void'] as Json?)?['by']),
    voidReason: (json['void'] as Json?)?['reason'] as String?,
  );

  factory Record.fromEntry(OutboxEntry entry) => Record(
    id: entry.id,
    type: switch (entry.kind) {
      OutboxKind.purchase => RecordType.purchase,
      OutboxKind.waste => RecordType.waste,
      OutboxKind.payment => RecordType.payment,
      OutboxKind.sale || OutboxKind.customer => RecordType.sale,
    },
    at: entry.at,
    by: '',
    byId: '',
    amount: entry.amount,
    debt: entry.kind == OutboxKind.sale ? entry.debt : 0,
    customer: entry.customerName,
    title: _summary([for (final item in entry.items) item.name]),
    isPending: true,
  );

  static String? _name(Object? person) => (person as Json?)?['name'] as String?;

  static String _summary(List<String> names) {
    final unique = names.toSet().toList();
    final more = unique.length - 2;
    return unique.take(2).join(', ') + (more > 0 ? ' +$more lainnya' : '');
  }

  final String id;
  final RecordType type;
  final DateTime at;
  final String by;
  final String byId;
  final int amount;
  final String title;
  final List<RecordItem> items;
  final int debt;
  final String? customer;
  final String? supplier;
  final String? note;
  final bool isPending;
  final bool isVoided;
  final bool canVoid;
  final String? voidedBy;
  final String? voidReason;
}
