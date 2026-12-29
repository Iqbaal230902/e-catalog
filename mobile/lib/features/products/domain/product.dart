import 'package:decimal/decimal.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_client.dart';

enum StockStatus { out, low, ok }

class ProductUnit {
  const ProductUnit({
    required this.id,
    required this.name,
    required this.factor,
    required this.price,
    this.barcode,
    this.isArchived = false,
  });

  factory ProductUnit.fromJson(Json json) => ProductUnit(
    id: json['id'] as String,
    name: json['name'] as String,
    factor: Decimal.parse(json['factor'] as String),
    price: json['sellPrice'] as int,
    barcode: json['barcode'] as String?,
    isArchived: json['archived'] as bool,
  );

  final String id;
  final String name;
  final Decimal factor;
  final int price;
  final String? barcode;
  final bool isArchived;
}

class Product {
  Product({
    required this.id,
    required this.name,
    required this.isFresh,
    required this.categoryId,
    required this.units,
    required this.stock,
    required this.minStock,
    this.avgCost,
    this.freshDays,
    this.nearestExpiry,
    this.imageUrl,
    this.isArchived = false,
    Decimal? dailySales,
    this.receivedDaysAgo,
  }) : dailySales = dailySales ?? Decimal.zero;

  factory Product.fromJson(Json json) {
    final units = [
      for (final unit in json['units'] as List<dynamic>)
        (unit as Json, ProductUnit.fromJson(unit)),
    ];
    final cost = json['avgCost'] as String?;
    final expiry = json['nearestExpiry'] as String?;
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      isFresh: json['kind'] == 'FRESH',
      categoryId: json['categoryId'] as String?,
      units: [
        for (final (raw, unit) in units)
          if (raw['isBase'] as bool) unit,
        for (final (raw, unit) in units)
          if (!(raw['isBase'] as bool)) unit,
      ],
      stock: Decimal.parse(json['stockQty'] as String),
      minStock: Decimal.parse(json['minStock'] as String),
      avgCost: cost == null ? null : Decimal.parse(cost),
      freshDays: json['freshDays'] as int?,
      nearestExpiry: expiry == null ? null : DateTime.parse(expiry),
      imageUrl: json['imageUrl'] as String?,
      isArchived: json['archived'] as bool,
    );
  }

  final String id;
  final String name;
  final bool isFresh;
  final String? categoryId;

  /// Termasuk yang diarsipkan. Satuan dasar selalu pertama.
  final List<ProductUnit> units;
  final Decimal stock;
  final Decimal minStock;

  /// Modal per satuan dasar. `null` untuk penjaga.
  final Decimal? avgCost;
  final int? freshDays;

  /// Tanggal tanpa jam, dari batch yang paling cepat kedaluwarsa.
  final DateTime? nearestExpiry;
  final String? imageUrl;
  final bool isArchived;

  /// Baru ada di data contoh, dari API saran belanja di Sprint 4.
  final Decimal dailySales;
  final int? receivedDaysAgo;

  ProductUnit get base => units.first;

  List<ProductUnit> get activeUnits => [
    for (final unit in units)
      if (!unit.isArchived) unit,
  ];

  List<ProductUnit> get otherUnits => activeUnits.skip(1).toList();

  /// Dibulatkan ke Rupiah, hanya untuk ditampilkan.
  int? get costRupiah => unitCost(base);

  int? unitCost(ProductUnit unit) {
    final cost = avgCost;
    if (cost == null) return null;
    return (cost * unit.factor).round().toBigInt().toInt();
  }

  /// Negatif berarti sudah lewat tanggal.
  int? get expiresInDays => switch (nearestExpiry) {
    null => null,
    final date => daysBetween(DateTime.now(), date),
  };

  /// Barang timbang memakai lembar jumlah, bukan +1 per ketukan.
  bool get isWeighed => base.name.toLowerCase() == 'kg';

  StockStatus get status {
    if (stock <= Decimal.zero) return StockStatus.out;
    return stock <= minStock ? StockStatus.low : StockStatus.ok;
  }

  /// Batas peringatan: 1 hari untuk segar, 7 hari untuk kemasan.
  bool get needsSelling =>
      stock > Decimal.zero &&
      expiresInDays != null &&
      expiresInDays! <= (isFresh ? 1 : 7);

  bool get runsOutSoon => status == StockStatus.ok && stock < dailySales;

  bool hasBarcode(String code) => activeUnits.any(
    (unit) => unit.barcode?.toLowerCase() == code.toLowerCase(),
  );

  /// Saran belanja, prd-backend.md bagian 7.
  Decimal get suggestedQty {
    final days = isFresh ? ((freshDays ?? 2) < 2 ? 1 : 2) : 7;
    final byMinimum = minStock * Decimal.fromInt(2);
    final bySales = dailySales * Decimal.fromInt(days);
    final target = byMinimum > bySales ? byMinimum : bySales;
    final needed = (target - (stock < Decimal.zero ? Decimal.zero : stock))
        .ceil();
    return needed < Decimal.one ? Decimal.one : needed;
  }

  Product withoutCost() => Product(
    id: id,
    name: name,
    isFresh: isFresh,
    categoryId: categoryId,
    units: units,
    stock: stock,
    minStock: minStock,
    dailySales: dailySales,
    receivedDaysAgo: receivedDaysAgo,
    freshDays: freshDays,
    nearestExpiry: nearestExpiry,
  );
}

class Category {
  const Category({required this.id, required this.name});

  final String id;
  final String name;
}

/// Satu baris riwayat stok sebuah barang.
class StockMovement {
  const StockMovement({
    required this.type,
    required this.isReversal,
    required this.at,
    required this.change,
    required this.balance,
    required this.by,
  });

  factory StockMovement.fromJson(Json json) => StockMovement(
    type: json['type'] as String,
    isReversal: json['isReversal'] as bool,
    at: DateTime.parse(json['occurredAt'] as String).toLocal(),
    change: Decimal.parse(json['qtyChange'] as String),
    balance: Decimal.parse(json['balanceAfter'] as String),
    by: json['createdByName'] as String,
  );

  final String type;
  final bool isReversal;
  final DateTime at;
  final Decimal change;
  final Decimal balance;
  final String by;
}
