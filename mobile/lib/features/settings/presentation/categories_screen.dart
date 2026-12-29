import '../../../shared/ui.dart';
import '../../products/data/products_provider.dart';
import '../../products/data/products_repository.dart';
import '../../products/domain/product.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    return AppPage(
      title: S.categoriesTitle,
      fab: FloatingActionButton.extended(
        onPressed: () => _openSheet(context, sortOrder: categories.length),
        icon: const Icon(Icons.add),
        label: const Text(S.category),
      ),
      children: [
        if (categories.isEmpty)
          const EmptyState(S.noCategories)
        else
          AppCard.rows(
            rows: [
              for (final category in categories)
                _row(
                  context,
                  category,
                  products.where((p) => p.categoryId == category.id).length,
                ),
            ],
          ),
      ],
    );
  }

  Widget _row(BuildContext context, Category category, int count) => ListTile(
    title: Text(category.name),
    subtitle: Muted(S.productCount(count)),
    trailing: const Icon(Icons.edit_outlined),
    onTap: () => _openSheet(context, category: category, productCount: count),
  );

  void _openSheet(
    BuildContext context, {
    Category? category,
    int productCount = 0,
    int sortOrder = 0,
  }) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CategorySheet(
      category: category,
      productCount: productCount,
      sortOrder: sortOrder,
    ),
  );
}

class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({
    required this.category,
    required this.productCount,
    required this.sortOrder,
  });

  final Category? category;
  final int productCount;
  final int sortOrder;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  late String _name = widget.category?.name ?? '';
  bool _isBusy = false;
  String? _error;

  Future<void> _run(Future<void> Function(ProductsRepository) action) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await action(ref.read(productsRepositoryProvider));
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.fields['name'] ?? errorText(error));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _save() async {
    final name = _name.trim();
    if (name.isEmpty) {
      setState(() => _error = S.errCategoryName);
      return;
    }
    final category = widget.category;
    await _run(
      (repository) => category == null
          ? repository.createCategory(name, widget.sortOrder)
          : repository.renameCategory(category.id, name),
    );
  }

  Future<void> _delete(Category category) async {
    final sure = await confirm(
      context,
      title: S.deleteCategoryTitle,
      message: S.deleteCategoryMessage(widget.productCount),
      action: S.delete,
    );
    if (!sure) return;
    await _run((repository) => repository.deleteCategory(category.id));
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            category == null ? S.newCategory : S.editCategory,
            style: context.text.titleLarge,
          ),
          const SizedBox(height: AppSpace.lg),
          LabeledField(
            label: S.categoryName,
            maxLength: 50,
            initialValue: _name,
            errorText: _error,
            onChanged: (value) => _name = value,
          ),
          PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
          if (category != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: _isBusy ? null : () => _delete(category),
              child: const Text(S.delete),
            ),
        ],
      ),
    );
  }
}
