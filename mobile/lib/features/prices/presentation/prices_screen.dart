import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class PricesScreen extends ConsumerStatefulWidget {
  const PricesScreen({super.key});

  @override
  ConsumerState<PricesScreen> createState() => _PricesScreenState();
}

class _PricesScreenState extends ConsumerState<PricesScreen> {
  String _filter = S.kindFresh;

  /// Harga baru per barang dan satuan.
  final Map<(String, String), int> _changes = {};

  void _change(Product product, ProductUnit unit, int direction) {
    final key = (product.id, unit.name);
    final current = _changes[key] ?? unit.price;
    final next = current + direction * (current < 10000 ? 500 : 1000);
    if (next < 0) return;
    setState(() {
      if (next == unit.price) {
        _changes.remove(key);
      } else {
        _changes[key] = next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref
        .watch(sampleProductsProvider)
        .where((p) => _filter == S.all || p.isFresh)
        .toList();
    return AppPage(
      isSample: true,
      title: S.pricesTitle,
      bottom: PrimaryButton(
        label: S.saveChanges(_changes.length),
        onPressed: _changes.isEmpty
            ? null
            : () {
                setState(_changes.clear);
                showSaved(context, S.saved);
              },
      ),
      children: [
        ChoiceChips(
          options: const [S.kindFresh, S.all],
          selected: _filter,
          onSelected: (value) => setState(() => _filter = value),
        ),
        const SizedBox(height: AppSpace.sm),
        for (final product in products) ...[
          AppCard(child: _content(product)),
          const SizedBox(height: AppSpace.md),
        ],
      ],
    );
  }

  Widget _content(Product product) {
    final cost = product.costRupiah ?? 0;
    final base =
        _changes[(product.id, product.base.name)] ?? product.base.price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(product.name, style: context.text.titleMedium),
        Muted(S.costIs(formatNumber(cost))),
        for (final unit in product.units)
          Row(
            children: [
              Expanded(child: Text(unit.name)),
              QtyStepper(
                value: formatNumber(
                  _changes[(product.id, unit.name)] ?? unit.price,
                ),
                onMinus: () => _change(product, unit, -1),
                onPlus: () => _change(product, unit, 1),
              ),
            ],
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
        if (base != product.base.price)
          Muted(S.previously(formatNumber(product.base.price))),
      ],
    );
  }
}
