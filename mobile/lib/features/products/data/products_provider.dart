import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/data/session.dart';
import '../domain/product.dart';
import 'products_repository.dart';

/// Semua barang di HP, termasuk yang diarsipkan. Dibuat ulang saat berganti akun.
final allProductsProvider = StreamProvider<List<Product>>((ref) {
  ref.watch(accountProvider.select((account) => account?.userId));
  return ref.watch(productsRepositoryProvider).watchProducts();
});

final productsProvider = Provider<List<Product>>(
  (ref) => [
    for (final product in ref.watch(allProductsProvider).value ?? const [])
      if (!product.isArchived) product,
  ],
);

final productProvider = Provider.family<Product?, String>(
  (ref, id) => ref
      .watch(allProductsProvider)
      .value
      ?.where((p) => p.id == id)
      .firstOrNull,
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

class SyncState {
  const SyncState({this.isRunning = false, this.hasData = false, this.error});

  final bool isRunning;

  /// Sinkronisasi pernah selesai, jadi daftar kosong berarti memang kosong.
  final bool hasData;
  final ApiException? error;
}

class SyncNotifier extends Notifier<SyncState> {
  Future<void>? _running;

  @override
  SyncState build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    _running = null;
    return const SyncState();
  }

  Future<void> run() => _running ??= _run().whenComplete(() => _running = null);

  Future<void> _run() async {
    final account = ref.read(accountProvider);
    if (account == null || account.mustChangePin) return;
    final repository = ref.read(productsRepositoryProvider);
    final hadData = await repository.hasSynced;
    if (!_isStill(account)) return;
    state = SyncState(isRunning: true, hasData: hadData);
    try {
      await repository.sync();
      if (_isStill(account)) state = const SyncState(hasData: true);
    } on ApiException catch (error) {
      if (_isStill(account)) state = SyncState(hasData: hadData, error: error);
    }
  }

  bool _isStill(Account account) =>
      ref.mounted && ref.read(accountProvider)?.userId == account.userId;
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(
  SyncNotifier.new,
);
