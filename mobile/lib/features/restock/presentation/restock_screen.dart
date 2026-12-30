import 'package:decimal/decimal.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/sync/reminders.dart';
import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../products/data/products_provider.dart';
import '../../products/domain/product.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../data/restock_provider.dart';

/// Satu baris belanja, dari saran server atau ditambahkan sendiri.
typedef _Row = ({
  String id,
  String name,
  String unit,
  Decimal qty,
  String? info,
});

class RestockScreen extends ConsumerStatefulWidget {
  const RestockScreen({super.key});

  @override
  ConsumerState<RestockScreen> createState() => _RestockScreenState();
}

class _RestockScreenState extends ConsumerState<RestockScreen> {
  @override
  void initState() {
    super.initState();
    // Izin diminta di sini, saat gunanya jelas, bukan saat aplikasi dibuka.
    ref.read(remindersProvider).askPermission().ignore();
  }

  ShoppingDraftNotifier get _draft => ref.read(shoppingDraftProvider.notifier);

  Map<String, List<_Row>> _groups(
    List<RestockItem> items,
    ShoppingDraft draft,
    List<Product> products,
  ) {
    _Row row(RestockItem item) => (
      id: item.productId,
      name: item.name,
      unit: item.unit,
      qty: draft.qty[item.productId] ?? item.suggested,
      info: S.restockInfo(
        '${formatQty(item.stock)} ${item.unit}',
        formatQty(item.daily),
      ),
    );
    final suggested = {for (final item in items) item.productId};
    return {
      S.stockOut: [
        for (final item in items)
          if (item.reason == RestockReason.out) row(item),
      ],
      S.stockLow: [
        for (final item in items)
          if (item.reason == RestockReason.low) row(item),
      ],
      S.groupRunsOut: [
        for (final item in items)
          if (item.reason == RestockReason.soon) row(item),
      ],
      S.groupExtra: [
        for (final product in products)
          if (draft.extra.contains(product.id) &&
              !suggested.contains(product.id))
            (
              id: product.id,
              name: product.name,
              unit: product.base.name,
              qty: draft.qty[product.id] ?? Decimal.one,
              info: null,
            ),
      ],
    };
  }

  Future<void> _share(List<_Row> rows) => SharePlus.instance.share(
    ShareParams(
      text: [
        S.restockTitle,
        for (final row in rows)
          '- ${row.name}: ${formatQty(row.qty)} ${row.unit}',
      ].join('\n'),
    ),
  );

  Future<void> _finish(List<_Row> rows) async {
    final before = ref.read(serverVersionProvider);
    final pending = ref.read(pendingProvider).length;
    await context.push(
      Routes.purchase,
      extra: PurchaseArgs(items: {for (final row in rows) row.id: row.qty}),
    );
    // Daftar dikosongkan hanya kalau belanjanya benar-benar disimpan.
    if (!mounted) return;
    if (ref.read(serverVersionProvider) != before ||
        ref.read(pendingProvider).length != pending) {
      await _draft.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final restock = ref.watch(restockProvider);
    final draft =
        ref.watch(shoppingDraftProvider).value ?? const ShoppingDraft();
    final products = ref.watch(productsProvider);
    final groups = _groups(restock.value?.data ?? const [], draft, products);
    final checked = [
      for (final rows in groups.values)
        for (final row in rows)
          if (!draft.unchecked.contains(row.id)) row,
    ];
    return AppPage(
      title: S.restockTitle,
      isRefreshing: restock.value?.isRefreshing ?? false,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ref.watch(accountProvider)?.canPurchase ?? false) ...[
            PrimaryButton(
              label: S.shoppingDone,
              onPressed: checked.isEmpty ? null : () => _finish(checked),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: checked.isEmpty ? null : () => _share(checked),
              icon: const Icon(Icons.share_outlined),
              label: const Text(S.sendWhatsapp),
            ),
          ),
        ],
      ),
      children: [
        LoadedView(
          value: restock,
          onRetry: () => ref.invalidate(restockProvider),
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (groups.values.every((rows) => rows.isEmpty))
                const EmptyState(S.nothingToBuy),
              for (final MapEntry(key: title, value: rows) in groups.entries)
                if (rows.isNotEmpty) ...[
                  SectionTitle(title),
                  AppCard.rows(
                    rows: [
                      for (final row in rows)
                        _ShoppingRow(
                          row: row,
                          isChecked: !draft.unchecked.contains(row.id),
                          onChecked: (on) => _draft.check(row.id, isOn: on),
                          onQty: (qty) => _draft.setQty(row.id, qty),
                        ),
                    ],
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        TextButton.icon(
          onPressed: () async {
            final product = await pickProduct(context, products);
            if (product != null) await _draft.add(product.id);
          },
          icon: const Icon(Icons.add),
          label: const Text(S.addOtherItem),
        ),
      ],
    );
  }
}

class _ShoppingRow extends StatelessWidget {
  const _ShoppingRow({
    required this.row,
    required this.isChecked,
    required this.onChecked,
    required this.onQty,
  });

  final _Row row;
  final bool isChecked;
  final ValueChanged<bool> onChecked;
  final ValueChanged<Decimal> onQty;

  @override
  Widget build(BuildContext context) {
    final qty = row.qty;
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
            semanticLabel: row.name,
            value: isChecked,
            onChanged: (value) => onChecked(value!),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpace.md),
                Text(row.name, style: context.text.titleMedium),
                if (row.info case final info?) Muted(info),
                QtyStepper(
                  value: '${formatQty(qty)} ${row.unit}',
                  onMinus: qty > Decimal.one
                      ? () => onQty(qty - Decimal.one)
                      : null,
                  onPlus: () => onQty(qty + Decimal.one),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
