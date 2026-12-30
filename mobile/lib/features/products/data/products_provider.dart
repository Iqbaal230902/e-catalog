import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_provider.dart';
import '../../auth/data/session.dart';
import '../domain/product.dart';
import 'products_repository.dart';

export '../../../core/sync/sync_provider.dart' show syncProvider, SyncState;

/// Barang menurut server. Dibuat ulang saat berganti akun.
final _serverProductsProvider = StreamProvider<List<Product>>((ref) {
  ref.watch(accountProvider.select((account) => account?.userId));
  return ref.watch(productsRepositoryProvider).watchProducts();
});

/// Semua barang di HP, termasuk yang diarsipkan. Stoknya sudah dikurangi atau
/// ditambah catatan yang belum terkirim.
final allProductsProvider = Provider<List<Product>>((ref) {
  final alertDays =
      ref.watch(accountProvider.select((a) => a?.expiryAlertDays)) ?? 7;
  final changes = <String, Decimal>{};
  for (final entry in ref.watch(pendingProvider)) {
    for (final MapEntry(:key, :value) in entry.stock.entries) {
      changes[key] = (changes[key] ?? Decimal.zero) + value;
    }
  }
  return [
    for (final product
        in ref.watch(_serverProductsProvider).value ?? const <Product>[])
      product.shown(
        change: changes[product.id] ?? Decimal.zero,
        expiryAlertDays: alertDays,
      ),
  ];
});

final productsProvider = Provider<List<Product>>(
  (ref) => [
    for (final product in ref.watch(allProductsProvider))
      if (!product.isArchived) product,
  ],
);

final productProvider = Provider.family<Product?, String>(
  (ref, id) =>
      ref.watch(allProductsProvider).where((p) => p.id == id).firstOrNull,
);

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  ref.watch(accountProvider.select((account) => account?.userId));
  return ref.watch(productsRepositoryProvider).watchCategories();
});

final movementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, String>((ref, id) {
      // Dimuat ulang setiap kali stok barang berubah.
      ref.watch(productProvider(id).select((product) => product?.stock));
      return ref.watch(productsRepositoryProvider).movements(id);
    });
