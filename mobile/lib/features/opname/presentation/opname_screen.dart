import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class OpnameScreen extends ConsumerStatefulWidget {
  const OpnameScreen({super.key});

  @override
  ConsumerState<OpnameScreen> createState() => _OpnameScreenState();
}

class _OpnameScreenState extends ConsumerState<OpnameScreen> {
  String? _category;

  /// Contoh: dua barang sudah dihitung.
  final Map<String, String> _counted = {'kangkung': '15', 'tomat': '3,6'};

  Decimal? _diff(Product product) {
    final counted = parseQty(_counted[product.id] ?? '');
    return counted == null ? null : counted - product.stock;
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(sampleCategoriesProvider);
    final category = _category ?? categories.first;
    final all = ref.watch(sampleProductsProvider);
    final changed = all
        .where((p) => (_diff(p) ?? Decimal.zero) != Decimal.zero)
        .toList();
    final value = changed.fold(
      0,
      (sum, p) =>
          sum +
          (_diff(p)! * (p.avgCost ?? Decimal.zero)).round().toBigInt().toInt(),
    );
    return AppPage(
      isSample: true,
      title: S.opnameTitle,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueRow(
            label: S.itemsDiffer(changed.length),
            value: formatRupiah(value),
            color: value < 0 ? context.colors.error : null,
          ),
          const SizedBox(height: AppSpace.sm),
          PrimaryButton(
            label: S.finish,
            onPressed: _counted.isEmpty
                ? null
                : () => _confirm(context, changed.length),
          ),
        ],
      ),
      children: [
        const Notice(text: S.opnameReminder),
        const SizedBox(height: AppSpace.md),
        ChoiceChips(
          options: categories,
          selected: category,
          onSelected: (value) => setState(() => _category = value),
        ),
        const SizedBox(height: AppSpace.md),
        for (final product in all.where((p) => p.categoryId == category)) ...[
          AppCard(child: _content(product)),
          const SizedBox(height: AppSpace.md),
        ],
      ],
    );
  }

  Widget _content(Product product) {
    final diff = _diff(product);
    final unit = product.base.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(product.name, style: context.text.titleMedium),
        const SizedBox(height: AppSpace.sm),
        LabeledField(
          key: ValueKey(product.id),
          label: S.countedQty,
          isQty: true,
          suffix: unit,
          initialValue: _counted[product.id],
          onChanged: (value) => setState(() => _counted[product.id] = value),
        ),
        // Stok tercatat disembunyikan sampai diisi, supaya hitungannya jujur.
        if (diff == null)
          const Muted(S.countFirst)
        else if (diff == Decimal.zero)
          StatusLabel(
            icon: Icons.check,
            text: S.countMatches(formatQty(product.stock)),
            tone: Tone.good,
          )
        else
          StatusLabel(
            icon: diff < Decimal.zero ? Icons.remove : Icons.add,
            text: S.countDiffers(
              formatQty(product.stock),
              diff < Decimal.zero,
              '${formatQty(diff.abs())} $unit',
            ),
            tone: Tone.warning,
          ),
      ],
    );
  }

  void _confirm(BuildContext context, int count) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text(S.finishOpname),
      content: Text(S.opnameConfirm(count)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text(S.cancel),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(dialog);
            showSaved(context, S.saved);
          },
          child: const Text(S.finish),
        ),
      ],
    ),
  );
}
