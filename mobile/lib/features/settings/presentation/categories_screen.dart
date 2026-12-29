import '../../../shared/ui.dart';
import '../../products/data/products_provider.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    return AppPage(
      title: S.categoriesTitle,
      fab: FloatingActionButton.extended(
        onPressed: () => showSaved(context, S.category),
        icon: const Icon(Icons.add),
        label: const Text(S.category),
      ),
      children: [
        AppCard.rows(
          rows: [
            for (final category in ref.watch(categoriesProvider))
              ListTile(
                title: Text(category),
                subtitle: Muted(
                  S.productCount(
                    products.where((p) => p.category == category).length,
                  ),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => showSaved(context, S.edit),
              ),
          ],
        ),
      ],
    );
  }
}
