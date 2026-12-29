import 'package:decimal/decimal.dart';

enum RecordType { sale, purchase, waste, payment }

class RecordItem {
  const RecordItem(this.name, this.qty, this.unit, this.subtotal);

  final String name;
  final Decimal qty;
  final String unit;
  final int subtotal;
}

/// Satu baris di Riwayat: transaksi stok atau pembayaran kasbon.
class Record {
  const Record({
    required this.id,
    required this.type,
    required this.at,
    required this.by,
    required this.amount,
    this.items = const [],
    this.debt = 0,
    this.customer,
    this.note,
    this.isPending = false,
    this.isVoided = false,
  });

  final String id;
  final RecordType type;
  final DateTime at;
  final String by;
  final int amount;
  final List<RecordItem> items;
  final int debt;
  final String? customer;
  final String? note;
  final bool isPending;
  final bool isVoided;
}
