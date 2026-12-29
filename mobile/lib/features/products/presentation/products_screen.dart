import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../data/products_provider.dart';
import '../domain/product.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _query = '';
  String _filter = S.all;

  bool _matches(Product product) =>
      product.name.toLowerCase().contains(_query.toLowerCase().trim()) &&
      switch (_filter) {
        S.all => true,
        S.stockLow => product.status != StockStatus.ok,
        _ => product.category == _filter,
      };

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).where(_matches).toList();
    return AppPage(
      title: S.navProducts,
      fab: ref.watch(isOwnerProvider)
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.newProduct),
              icon: const Icon(Icons.add),
              label: const Text(S.navProducts),
            )
          : null,
      children: [
        SearchField(
          hint: S.searchProduct,
          onChanged: (value) => setState(() => _query = value),
          onScan: () => context.push(Routes.scan),
        ),
        const SizedBox(height: AppSpace.sm),
        ChoiceChips(
          options: [S.all, S.stockLow, ...ref.watch(categoriesProvider)],
          selected: _filter,
          onSelected: (value) => setState(() => _filter = value),
        ),
        const SizedBox(height: AppSpace.sm),
        if (products.isEmpty)
          const EmptyState(S.noProductFound)
        else
          AppCard.rows(
            rows: [
              for (final product in products)
                ProductTile(
                  product: product,
                  onTap: () => context.push(Routes.product(product.id)),
                ),
            ],
          ),
      ],
    );
  }
}
