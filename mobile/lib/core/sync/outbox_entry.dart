import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../network/api_client.dart';

const _uuid = Uuid();

/// UUID buatan HP untuk `clientRef` dan pelanggan baru.
String newRef() => _uuid.v4();

enum OutboxKind {
  customer([]),
  sale(['allowNegative', 'allowOverLimit']),
  purchase([]),
  waste(['allowNegative']),
  payment(['allowOverpay']);

  const OutboxKind(this.offlineFlags);

  /// Kejadiannya sudah lewat, jadi dari antrean tidak ada lagi yang ditanyakan.
  final List<String> offlineFlags;
}

enum OutboxStatus {
  pending,

  /// Ditolak server, menunggu diperbaiki atau dihapus.
  failed,

  /// Dibatalkan saat belum jelas apakah kirimannya sampai. Dikirim ulang untuk
  /// mendapat id-nya, lalu dibatalkan di server.
  cancelling,
}

/// Satu baris barang untuk ditampilkan dan untuk membuka lagi formulirnya.
class OutboxItem {
  const OutboxItem({
    required this.productId,
    required this.unitId,
    required this.name,
    required this.unit,
    required this.qty,
    required this.amount,
  });

  factory OutboxItem.fromJson(Json json) => OutboxItem(
    productId: json['productId'] as String,
    unitId: json['unitId'] as String,
    name: json['name'] as String,
    unit: json['unit'] as String,
    qty: Decimal.parse(json['qty'] as String),
    amount: json['amount'] as int,
  );

  final String productId;
  final String unitId;
  final String name;
  final String unit;
  final Decimal qty;
  final int amount;

  Json toJson() => {
    'productId': productId,
    'unitId': unitId,
    'name': name,
    'unit': unit,
    'qty': qty.toString(),
    'amount': amount,
  };
}

class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.kind,
    required this.path,
    required this.body,
    required this.at,
    this.amount = 0,
    this.debt = 0,
    this.customerId,
    this.customerName,
    this.items = const [],
    this.stock = const {},
    this.status = OutboxStatus.pending,
    this.mayHaveArrived = false,
    this.errorCode,
    this.errorDetails = const {},
  });

  factory OutboxEntry.fromJson(Json json, OutboxStatus status) => OutboxEntry(
    id: json['id'] as String,
    kind: OutboxKind.values.byName(json['kind'] as String),
    path: json['path'] as String,
    body: json['body'] as Json,
    at: DateTime.parse(json['at'] as String).toLocal(),
    amount: json['amount'] as int,
    debt: json['debt'] as int,
    customerId: json['customerId'] as String?,
    customerName: json['customerName'] as String?,
    items: [
      for (final item in json['items'] as List)
        OutboxItem.fromJson(item as Json),
    ],
    stock: {
      for (final MapEntry(:key, :value) in (json['stock'] as Json).entries)
        key: Decimal.parse(value as String),
    },
    status: status,
    mayHaveArrived: json['mayHaveArrived'] as bool,
    errorCode: json['errorCode'] as String?,
    errorDetails: json['errorDetails'] as Json,
  );

  final String id;
  final OutboxKind kind;
  final String path;

  /// Persis yang dikirim. Tidak boleh berubah selama `clientRef`-nya sama.
  final Json body;
  final DateTime at;
  final int amount;

  /// Perubahan saldo pelanggan: positif menambah kasbon.
  final int debt;
  final String? customerId;
  final String? customerName;
  final List<OutboxItem> items;

  /// Perubahan stok per barang dalam satuan dasar.
  final Map<String, Decimal> stock;
  final OutboxStatus status;
  final bool mayHaveArrived;
  final String? errorCode;
  final Json errorDetails;

  OutboxEntry copyWith({
    Json? body,
    OutboxStatus? status,
    bool? mayHaveArrived,
    String? errorCode,
    Json? errorDetails,
  }) => OutboxEntry(
    id: id,
    kind: kind,
    path: path,
    body: body ?? this.body,
    at: at,
    amount: amount,
    debt: debt,
    customerId: customerId,
    customerName: customerName,
    items: items,
    stock: stock,
    status: status ?? this.status,
    mayHaveArrived: mayHaveArrived ?? this.mayHaveArrived,
    errorCode: errorCode ?? this.errorCode,
    errorDetails: errorDetails ?? this.errorDetails,
  );

  /// Mengizinkan satu hal setelah pengguna setuju, misalnya "Tetap catat".
  OutboxEntry allowing(String flag) => copyWith(body: {...body, flag: true});

  Json get offlineBody => {
    ...body,
    for (final flag in kind.offlineFlags) flag: true,
  };

  Json toJson() => {
    'id': id,
    'kind': kind.name,
    'path': path,
    'body': body,
    'at': at.toUtc().toIso8601String(),
    'amount': amount,
    'debt': debt,
    'customerId': customerId,
    'customerName': customerName,
    'items': [for (final item in items) item.toJson()],
    'stock': {
      for (final MapEntry(:key, :value) in stock.entries) key: value.toString(),
    },
    'mayHaveArrived': mayHaveArrived,
    'errorCode': errorCode,
    'errorDetails': errorDetails,
  };
}

/// Waktu kejadian sampai milidetik, seperti yang disimpan server.
DateTime recordTime([DateTime? at]) => DateTime.fromMillisecondsSinceEpoch(
  (at ?? DateTime.now()).millisecondsSinceEpoch,
);
