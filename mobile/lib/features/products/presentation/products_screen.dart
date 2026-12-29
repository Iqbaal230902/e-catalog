import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../data/products_provider.dart';
import '../domain/product.dart';

/// Barang yang sedang disaring: semua, menipis, atau satu kategori.
typedef _Filter = ({bool isLow, String? categoryId});

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  static const _Filter _everything = (isLow: false, categoryId: null);

  String _query = '';
  _Filter _filter = _everything;

  bool _matches(Product product) =>
      product.name.toLowerCase().contains(_query) &&
      (!_filter.isLow || product.status != StockStatus.ok) &&
      (_filter.categoryId == null || product.categoryId == _filter.categoryId);

  Future<void> _scan() async {
    final code = await context.push<String>(Routes.scan);
    if (code == null || !mounted) return;
    final product = ref
        .read(productsProvider)
        .where((p) => p.hasBarcode(code))
        .firstOrNull;
    if (product != null) {
      context.push(Routes.product(product.id));
      return;
    }
    if (!ref.read(isOwnerProvider)) {
      showMessage(context, S.unknownBarcode);
      return;
    }
    final shouldAdd = await confirm(
      context,
      title: S.unknownBarcode,
      message: code,
      action: S.addFirstProduct,
    );
    if (shouldAdd && mounted) context.push(Routes.newProductWith(code));
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(productsProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final sync = ref.watch(syncProvider);
    final isOwner = ref.watch(isOwnerProvider);
    final products = all.where(_matches).toList();
    void refresh() => ref.read(syncProvider.notifier).run();

    // Kategori yang sedang dipilih bisa dihapus dari HP lain.
    final chips = <String, _Filter>{
      S.all: _everything,
      S.stockLow: (isLow: true, categoryId: null),
      for (final category in categories)
        category.name: (isLow: false, categoryId: category.id),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.navProducts),
        bottom: sync.isRunning && all.isNotEmpty
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.newProduct),
              icon: const Icon(Icons.add),
              label: const Text(S.navProducts),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: ref.read(syncProvider.notifier).run,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.sm,
                AppSpace.screen,
                AppSpace.sm,
              ),
              // Satu Column, supaya bilah yang muncul tidak mengosongkan pencarian.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (sync.error != null && all.isNotEmpty)
                      StaleNotice(error: sync.error!, onRetry: refresh),
                    SearchField(
                      hint: S.searchProduct,
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      onScan: _scan,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    ChoiceChips(
                      options: chips.keys.toList(),
                      selected: chips.entries
                          .where((chip) => chip.value == _filter)
                          .firstOrNull
                          ?.key,
                      onSelected: (label) =>
                          setState(() => _filter = chips[label]!),
                    ),
                  ],
                ),
              ),
            ),
            if (products.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  0,
                  AppSpace.screen,
                  96,
                ),
                sliver: _ProductList(products),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.screen,
                ),
                sliver: SliverToBoxAdapter(
                  child: switch (sync) {
                    _ when all.isNotEmpty => const EmptyState(S.noProductFound),
                    SyncState(hasData: true) => EmptyState(
                      S.noProducts,
                      action: isOwner ? S.addFirstProduct : null,
                      onAction: () => context.push(Routes.newProduct),
                    ),
                    SyncState(:final error?) => ErrorState(
                      error: error,
                      onRetry: refresh,
                    ),
                    _ => const _ProductSkeleton(),
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dibuat saat digulir, supaya ribuan barang tetap lancar.
class _ProductList extends StatelessWidget {
  const _ProductList(this.products);

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: radius,
        border: Border.all(color: context.colors.outline),
      ),
      sliver: SliverList.separated(
        itemCount: products.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) => Material(
          type: MaterialType.transparency,
          child: ProductTile(
            product: products[i],
            onTap: () => context.push(Routes.product(products[i].id)),
          ),
        ),
      ),
    );
  }
}

class _ProductSkeleton extends StatelessWidget {
  const _ProductSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => Container(
      width: width,
      height: AppSpace.lg,
      margin: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: context.colors.outline,
        borderRadius: BorderRadius.circular(AppSpace.xs),
      ),
    );
    return Semantics(
      label: S.loading,
      child: AppCard.rows(
        rows: [
          for (var i = 0; i < 6; i++)
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(
                children: [
                  Container(
                    width: AppSize.minTouch,
                    height: AppSize.minTouch,
                    decoration: BoxDecoration(
                      color: context.colors.outline,
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [bar(140), bar(90)],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
