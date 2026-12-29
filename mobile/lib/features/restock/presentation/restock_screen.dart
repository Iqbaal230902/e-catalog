import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class RestockScreen extends ConsumerStatefulWidget {
  const RestockScreen({super.key});

  @override
  ConsumerState<RestockScreen> createState() => _RestockScreenState();
}

class _RestockScreenState extends ConsumerState<RestockScreen> {
  final Map<String, Decimal> _qty = {};
  final Set<String> _unchecked = {};

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(sampleProductsProvider);
    final groups = {
      S.stockOut: products.where((p) => p.status == StockStatus.out),
      S.stockLow: products.where((p) => p.status == StockStatus.low),
      S.groupRunsOut: products.where((p) => p.runsOutSoon),
    };
    return AppPage(
      isSample: true,
      title: S.restockTitle,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrimaryButton(
            label: S.shoppingDone,
            onPressed: () => context.push(Routes.purchase),
          ),
          const SizedBox(height: AppSpace.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showSaved(context, S.shareOpens),
              icon: const Icon(Icons.share_outlined),
              label: const Text(S.sendWhatsapp),
            ),
          ),
        ],
      ),
      children: [
        for (final MapEntry(key: title, value: items) in groups.entries)
          if (items.isNotEmpty) ...[
            SectionTitle(title),
            AppCard.rows(rows: [for (final product in items) _row(product)]),
          ],
        const SizedBox(height: AppSpace.md),
        TextButton.icon(
          onPressed: () => pickProduct(context, products),
          icon: const Icon(Icons.add),
          label: const Text(S.addOtherItem),
        ),
      ],
    );
  }

  Widget _row(Product product) {
    final qty = _qty[product.id] ?? product.suggestedQty;
    void change(int by) =>
        setState(() => _qty[product.id] = qty + Decimal.fromInt(by));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xs,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            semanticLabel: product.name,
            value: !_unchecked.contains(product.id),
            onChanged: (checked) => setState(
              () => checked!
                  ? _unchecked.remove(product.id)
                  : _unchecked.add(product.id),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpace.md),
                Text(product.name, style: context.text.titleMedium),
                Muted(
                  S.restockInfo(
                    stockText(product),
                    formatQty(product.dailySales),
                  ),
                ),
                QtyStepper(
                  value: '${formatQty(qty)} ${product.base.name}',
                  onMinus: qty > Decimal.one ? () => change(-1) : null,
                  onPlus: () => change(1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
