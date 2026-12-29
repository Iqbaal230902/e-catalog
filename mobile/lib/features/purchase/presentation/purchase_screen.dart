import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class PurchaseScreen extends ConsumerStatefulWidget {
  const PurchaseScreen({super.key});

  @override
  ConsumerState<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseLine {
  _PurchaseLine(this.product, this.qty, this.total);

  final Product product;
  String qty;
  int? total;

  int? get costPerUnit {
    final amount = parseQty(qty);
    if (amount == null || amount <= Decimal.zero || total == null) return null;
    return (total! / amount.toDouble()).round();
  }
}

class _PurchaseScreenState extends ConsumerState<PurchaseScreen> {
  late final List<_PurchaseLine> _lines = [
    for (final (id, qty, total) in [
      ('cabai', '5', 240000),
      ('susu', '12', 68400),
    ])
      if (ref.read(sampleProductProvider(id)) case final product?)
        _PurchaseLine(product, qty, total),
  ];

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold(0, (sum, line) => sum + (line.total ?? 0));
    return AppPage(
      isSample: true,
      title: S.recordPurchase,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueRow(
            label: S.totalPurchase,
            value: formatRupiah(total),
            isStrong: true,
          ),
          const SizedBox(height: AppSpace.sm),
          PrimaryButton(
            label: S.save,
            onPressed: _lines.isEmpty
                ? null
                : () => showSaved(context, S.savedAmount(formatRupiah(total))),
          ),
        ],
      ),
      children: [
        for (final line in _lines) ...[
          _PurchaseCard(
            key: ObjectKey(line),
            line: line,
            onChanged: () => setState(() {}),
            onRemove: () => setState(() => _lines.remove(line)),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        OutlinedButton.icon(
          onPressed: () async {
            final product = await pickProduct(
              context,
              ref.read(sampleProductsProvider),
            );
            if (product != null) {
              setState(() => _lines.add(_PurchaseLine(product, '', null)));
            }
          },
          icon: const Icon(Icons.add),
          label: const Text(S.addItem),
        ),
        const SizedBox(height: AppSpace.xl),
        const LabeledField(label: S.supplierOptional, hint: S.supplierHint),
        const LabeledField(label: S.noteOptional),
      ],
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({
    required this.line,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final _PurchaseLine line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final product = line.product;
    final unit = product.base.name;
    final cost = line.costPerUnit;
    final previous = product.costRupiah;
    final until = DateTime.now().add(Duration(days: product.freshDays ?? 180));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(product.name, style: context.text.titleMedium),
              ),
              IconButton(
                tooltip: S.removeItem(product.name),
                onPressed: onRemove,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpace.md,
            children: [
              Expanded(
                flex: 2,
                child: LabeledField(
                  label: S.quantity,
                  isQty: true,
                  suffix: unit,
                  initialValue: line.qty,
                  onChanged: (value) {
                    line.qty = value;
                    onChanged();
                  },
                ),
              ),
              Expanded(
                flex: 3,
                child: LabeledField(
                  label: S.totalBuyPrice,
                  isMoney: true,
                  initialValue: line.total == null
                      ? null
                      : formatNumber(line.total!),
                  onChanged: (value) {
                    line.total = parseRupiah(value);
                    onChanged();
                  },
                ),
              ),
            ],
          ),
          if (cost != null)
            Muted(
              previous == null
                  ? S.costPer(formatRupiah(cost), unit)
                  : S.costPerWithPrevious(
                      formatRupiah(cost),
                      unit,
                      formatRupiah(previous),
                    ),
            ),
          const SizedBox(height: AppSpace.sm),
          ActionChip(
            avatar: const Icon(Icons.event_outlined),
            label: Text(
              product.isFresh
                  ? S.sellBefore(formatDay(until))
                  : S.expiryOptional,
            ),
            onPressed: () => showDatePicker(
              context: context,
              initialDate: until,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 3650)),
            ),
          ),
        ],
      ),
    );
  }
}
