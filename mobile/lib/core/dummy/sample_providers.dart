import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/session.dart';
import '../../features/products/domain/product.dart';
import 'dummy_data.dart';

/// Barang contoh untuk layar yang belum tersambung ke server (Sprint 2–5).
/// Sengaja terpisah dari barang asli, supaya angkanya tidak tercampur.
final sampleProductsProvider = Provider<List<Product>>(
  (ref) => ref.watch(isOwnerProvider)
      ? dummyProducts
      : [for (final product in dummyProducts) product.withoutCost()],
);

final sampleProductProvider = Provider.family<Product?, String>(
  (ref, id) =>
      ref.watch(sampleProductsProvider).where((p) => p.id == id).firstOrNull,
);

final sampleCategoriesProvider = Provider<List<String>>(
  (ref) => dummyCategories,
);
