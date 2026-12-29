import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dummy/dummy_data.dart';
import '../../auth/data/session.dart';
import '../domain/product.dart';

/// Seperti backend: modal tidak pernah sampai ke penjaga.
final productsProvider = Provider<List<Product>>(
  (ref) => ref.watch(isOwnerProvider)
      ? dummyProducts
      : [for (final product in dummyProducts) product.withoutCost()],
);

final productProvider = Provider.family<Product?, String>(
  (ref, id) => ref.watch(productsProvider).where((p) => p.id == id).firstOrNull,
);

final categoriesProvider = Provider<List<String>>((ref) => dummyCategories);
