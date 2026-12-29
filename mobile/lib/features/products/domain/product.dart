import 'package:decimal/decimal.dart';

enum StockStatus { out, low, ok }

class ProductUnit {
  const ProductUnit({
    required this.name,
    required this.factor,
    required this.price,
    this.barcode,
  });

  final String name;
  final Decimal factor;
  final int price;
  final String? barcode;

  bool get isBase => factor == Decimal.one;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.isFresh,
    required this.category,
    required this.units,
    required this.stock,
    required this.minStock,
    required this.dailySales,
    required this.receivedDaysAgo,
    this.avgCost,
    this.freshDays,
    this.expiresInDays,
  });

  final String id;
  final String name;
  final bool isFresh;
  final String category;

  /// Satuan dasar selalu pertama.
  final List<ProductUnit> units;
  final Decimal stock;
  final Decimal minStock;
  final Decimal dailySales;
  final int receivedDaysAgo;

  /// Modal per satuan dasar. `null` untuk penjaga.
  final int? avgCost;
  final int? freshDays;

  /// Negatif berarti sudah lewat tanggal.
  final int? expiresInDays;

  ProductUnit get base => units.first;

  /// Barang timbang memakai lembar jumlah, bukan +1 per ketukan.
  bool get isWeighed => base.name == 'kg';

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
    category: category,
    units: units,
    stock: stock,
    minStock: minStock,
    dailySales: dailySales,
    receivedDaysAgo: receivedDaysAgo,
    freshDays: freshDays,
    expiresInDays: expiresInDays,
  );
}
