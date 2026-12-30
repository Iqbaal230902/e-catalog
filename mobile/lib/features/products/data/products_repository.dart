import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sync/entity_store.dart';
import '../../../core/sync/outbox_repository.dart';
import '../domain/product.dart';

/// Satuan yang sedang diisi di Form Barang.
class UnitDraft {
  const UnitDraft({
    required this.name,
    required this.factor,
    required this.price,
    this.barcode,
  });

  final String name;
  final Decimal factor;
  final int price;
  final String? barcode;

  Json toJson() => {
    'name': name,
    'factor': factor.toString(),
    'sellPrice': price,
    'barcode': barcode,
  };
}

class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.isFresh,
    required this.freshDays,
    required this.categoryId,
    required this.minStock,
    required this.unitName,
    required this.price,
    required this.barcode,
    this.units = const [],
    this.openingQty,
    this.openingCost,
  });

  final String name;
  final bool isFresh;
  final int? freshDays;
  final String? categoryId;
  final Decimal minStock;
  final String unitName;
  final int price;
  final String? barcode;
  final List<UnitDraft> units;
  final Decimal? openingQty;
  final int? openingCost;
}

/// Barang dan kategori. Layar membaca dari salinan lokal, perubahan lewat server.
class ProductsRepository {
  ProductsRepository(this._db, this._api, this._store);

  final AppDatabase _db;
  final ApiClient _api;
  final EntityStore _store;

  /// Angka server terakhir, belum termasuk antrean.
  Stream<List<Product>> watchProducts() => _store.watch().map((items) {
    final products = items.map(Product.fromJson).toList();
    final keys = {for (final p in products) p.id: p.name.toLowerCase()};
    return products..sort((a, b) => keys[a.id]!.compareTo(keys[b.id]!));
  });

  Stream<List<Category>> watchCategories() =>
      (_db.select(_db.categoryRows)..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.name),
          ]))
          .watch()
          .map(
            (rows) => [
              for (final row in rows) Category(id: row.id, name: row.name),
            ],
          );

  Future<bool> get hasSynced => _store.hasSynced;

  Future<void> sync() async {
    await _syncCategories();
    await _store.pull();
  }

  Future<void> _syncCategories() async {
    final userId = _api.userId;
    final response = await _api.get('/categories');
    final rows = [
      for (final item in (response['data'] as List).cast<Json>())
        CategoryRow(
          id: item['id'] as String,
          name: item['name'] as String,
          sortOrder: item['sortOrder'] as int,
        ),
    ];
    await _store.write(userId, () async {
      await _db.delete(_db.categoryRows).go();
      await _db.batch((batch) => batch.insertAll(_db.categoryRows, rows));
    });
  }

  Future<Product> create(ProductDraft draft) async {
    final qty = draft.openingQty;
    return _saved(
      await _api.post('/products', {
        'name': draft.name,
        'kind': draft.isFresh ? 'FRESH' : 'PACKAGED',
        'categoryId': draft.categoryId,
        'freshDays': draft.freshDays,
        'minStock': draft.minStock.toString(),
        'baseUnit': {
          'name': draft.unitName,
          'sellPrice': draft.price,
          'barcode': draft.barcode,
        },
        'units': [for (final unit in draft.units) unit.toJson()],
        'opening': qty == null || qty == Decimal.zero
            ? null
            : {'qty': qty.toString(), 'totalCost': draft.openingCost},
      }),
    );
  }

  /// Hanya mengirim yang berubah. Kalau langkah kedua gagal, menyimpan lagi
  /// melanjutkan dari yang sudah tersimpan.
  Future<Product> update(Product product, ProductDraft draft) async {
    var current = product;
    final changes = {
      if (draft.name != product.name) 'name': draft.name,
      if (draft.categoryId != product.categoryId)
        'categoryId': draft.categoryId,
      if (draft.freshDays != product.freshDays) 'freshDays': draft.freshDays,
      if (draft.minStock != product.minStock)
        'minStock': draft.minStock.toString(),
    };
    if (changes.isNotEmpty) {
      current = await _saved(
        await _api.patch('/products/${product.id}', changes),
      );
    }
    final unitChanges = {
      if (draft.price != product.base.price) 'sellPrice': draft.price,
      if (draft.barcode != product.base.barcode) 'barcode': draft.barcode,
    };
    if (unitChanges.isNotEmpty) {
      current = await _patchUnit(product.id, product.base.id, unitChanges);
    }
    return current;
  }

  Future<Product> addUnit(String productId, UnitDraft unit) async =>
      _saved(await _api.post('/products/$productId/units', unit.toJson()));

  Future<Product> updateUnit(
    String productId,
    ProductUnit unit,
    UnitDraft draft,
  ) => _patchUnit(productId, unit.id, {
    if (draft.name != unit.name) 'name': draft.name,
    if (draft.factor != unit.factor) 'factor': draft.factor.toString(),
    if (draft.price != unit.price) 'sellPrice': draft.price,
    if (draft.barcode != unit.barcode) 'barcode': draft.barcode,
  });

  Future<Product> archiveUnit(String productId, String unitId) =>
      _patchUnit(productId, unitId, {'archived': true});

  Future<Product> _patchUnit(
    String productId,
    String unitId,
    Json changes,
  ) async =>
      _saved(await _api.patch('/products/$productId/units/$unitId', changes));

  Future<Product> archive(String id) async =>
      _saved(await _api.post('/products/$id/archive'));

  Future<Product> restore(String id) async =>
      _saved(await _api.post('/products/$id/restore'));

  Future<Product> uploadImage(String id, String filePath) async =>
      _saved(await _api.uploadFile('/products/$id/image', filePath));

  Future<Product> removeImage(String id) async =>
      _saved(await _api.delete('/products/$id/image'));

  Future<List<StockMovement>> movements(String id) async {
    final response = await _api.get('/products/$id/movements');
    return [
      for (final item in (response['data'] as List).cast<Json>())
        StockMovement.fromJson(item),
    ];
  }

  Future<void> createCategory(String name, int sortOrder) async {
    await _api.post('/categories', {'name': name, 'sortOrder': sortOrder});
    await _syncCategories();
  }

  Future<void> renameCategory(String id, String name) async {
    await _api.patch('/categories/$id', {'name': name});
    await _syncCategories();
  }

  /// Barang di dalamnya ikut berubah, jadi disinkronkan juga.
  Future<void> deleteCategory(String id) async {
    await _api.delete('/categories/$id');
    await sync();
  }

  Future<Product> _saved(Json response) async {
    final json = response['data'] as Json;
    await _store.save(json);
    return Product.fromJson(json);
  }
}

final productsRepositoryProvider = Provider<ProductsRepository>(
  (ref) => ProductsRepository(
    ref.watch(databaseProvider),
    ref.watch(apiClientProvider),
    ref.watch(productStoreProvider),
  ),
);
