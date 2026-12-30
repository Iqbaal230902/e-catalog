import '../../../core/network/api_client.dart';
import '../../../shared/ui.dart';
import '../../products/data/products_provider.dart';
import '../../products/domain/product.dart';

/// Barang yang langsung ditampilkan, dengan nama saringannya.
class PricesArgs {
  const PricesArgs({required this.label, required this.productIds});

  final String label;
  final Set<String> productIds;
}

class PricesScreen extends ConsumerStatefulWidget {
  const PricesScreen({this.args, super.key});

  final PricesArgs? args;

  @override
  ConsumerState<PricesScreen> createState() => _PricesScreenState();
}

class _PricesScreenState extends ConsumerState<PricesScreen> {
  late String _filter = widget.args?.label ?? S.kindFresh;

  /// Harga baru per id satuan.
  final Map<String, int> _changes = {};
  bool _isBusy = false;

  int _step(int price) => price < 10000 ? 500 : 1000;

  void _change(ProductUnit unit, int price) {
    if (price < 0) return;
    setState(() {
      if (price == unit.price) {
        _changes.remove(unit.id);
      } else {
        _changes[unit.id] = price;
      }
    });
  }

  int _priceOf(ProductUnit unit) => _changes[unit.id] ?? unit.price;

  Future<void> _type(ProductUnit unit) async {
    final price = await showFormSheet<int>(
      context,
      title: S.pricePer(unit.name),
      child: PriceForm(initial: _priceOf(unit)),
    );
    if (price != null) _change(unit, price);
  }

  Future<void> _save() async {
    setState(() => _isBusy = true);
    try {
      await ref.read(apiClientProvider).patch('/prices', {
        'items': [
          for (final MapEntry(key: id, value: price) in _changes.entries)
            {'productUnitId': id, 'sellPrice': price},
        ],
      });
      // Harga baru harus sudah ada di HP sebelum tanda perubahannya hilang.
      await ref.read(syncProvider.notifier).run();
      if (!mounted) return;
      setState(_changes.clear);
      showMessage(context, S.saved);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _leave() async {
    final sure = await confirm(
      context,
      title: S.discardTitle,
      message: S.discardMessage,
      action: S.discard,
    );
    if (sure && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(productsProvider);
    final sync = ref.watch(syncProvider);
    final products = [
      for (final product in all)
        if (switch (_filter) {
          S.kindFresh => product.isFresh,
          S.all => true,
          _ => widget.args?.productIds.contains(product.id) ?? true,
        })
          product,
    ];
    return PopScope(
      canPop: _changes.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: AppPage(
        title: S.pricesTitle,
        isRefreshing: sync.isRunning && !_isBusy,
        bottom: PrimaryButton(
          label: S.saveChanges(_changes.length),
          isBusy: _isBusy,
          onPressed: _changes.isEmpty ? null : _save,
        ),
        children: [
          ChoiceChips(
            options: [
              S.kindFresh,
              S.all,
              if (widget.args case final args?) args.label,
            ],
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: AppSpace.sm),
          if (products.isEmpty)
            all.isEmpty && !sync.hasData
                ? const ListSkeleton()
                : const EmptyState(S.noProducts),
          for (final product in products) ...[
            AppCard(child: _content(product)),
            const SizedBox(height: AppSpace.md),
          ],
        ],
      ),
    );
  }

  Widget _content(Product product) {
    final cost = product.costRupiah ?? 0;
    final base = _priceOf(product.base);
    final isChanged = _changes.containsKey(product.base.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(product.name, style: context.text.titleMedium),
        Muted(S.costIs(formatNumber(cost))),
        for (final unit in product.activeUnits)
          Row(
            children: [
              Expanded(child: Text(unit.name)),
              QtyStepper(
                value: formatNumber(_priceOf(unit)),
                onTapValue: () => _type(unit),
                onMinus: () =>
                    _change(unit, _priceOf(unit) - _step(_priceOf(unit))),
                onPlus: () =>
                    _change(unit, _priceOf(unit) + _step(_priceOf(unit))),
              ),
            ],
          ),
        if (isChanged)
          for (final unit in product.otherUnits)
            if (_suggested(product, unit, base) case final price?
                when price != _priceOf(unit))
              ActionChip(
                label: Text(S.suggestPrice(unit.name, formatNumber(price))),
                onPressed: () => _change(unit, price),
              ),
        const SizedBox(height: AppSpace.xs),
        if (base < cost)
          const StatusLabel(
            icon: Icons.trending_down,
            text: S.isBelowCost,
            tone: Tone.danger,
          )
        else
          Muted(S.profitPer(formatNumber(base - cost), product.base.name)),
        if (isChanged) Muted(S.previously(formatNumber(product.base.price))),
      ],
    );
  }

  /// Naik turunnya mengikuti satuan dasar, dibulatkan ke 500 terdekat.
  int? _suggested(Product product, ProductUnit unit, int base) {
    if (product.base.price == 0) return null;
    return (unit.price * base / product.base.price / 500).round() * 500;
  }
}
