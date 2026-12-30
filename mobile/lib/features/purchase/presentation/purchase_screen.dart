import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../prices/presentation/prices_screen.dart';
import '../../products/data/products_provider.dart';
import '../../settings/data/suppliers_provider.dart';
import '../data/purchase_draft.dart';

/// Isi awal: dari Daftar Belanja, dari halaman barang, atau dari catatan yang ditolak.
class PurchaseArgs {
  const PurchaseArgs({this.items = const {}, this.fixing});

  final Map<String, Decimal?> items;
  final OutboxEntry? fixing;
}

class PurchaseScreen extends ConsumerStatefulWidget {
  const PurchaseScreen({this.args = const PurchaseArgs(), super.key});

  final PurchaseArgs args;

  @override
  ConsumerState<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends ConsumerState<PurchaseScreen> {
  late final List<PurchaseLine> _lines = _initialLines();
  late String? _supplierId = widget.args.fixing?.body['supplierId'] as String?;
  late String _note = widget.args.fixing?.body['note'] as String? ?? '';
  bool _isBusy = false;
  bool _showErrors = false;

  List<PurchaseLine> _initialLines() {
    final products = ref.read(productsProvider);
    if (widget.args.fixing case final entry?) {
      return purchaseLinesOf(entry, products);
    }
    return [
      for (final MapEntry(key: id, value: qty) in widget.args.items.entries)
        for (final product in products)
          if (product.id == id)
            PurchaseLine(product, qtyText: qty == null ? '' : editableQty(qty)),
    ];
  }

  Future<void> _add() async {
    final product = await pickProduct(context, ref.read(productsProvider));
    if (product != null) setState(() => _lines.add(PurchaseLine(product)));
  }

  Future<void> _save() async {
    setState(() => _showErrors = true);
    if (_lines.any((line) => line.qty == null || line.total == null)) {
      showMessage(context, S.checkInput);
      return;
    }
    final fixing = widget.args.fixing;
    final entry = purchaseEntry(
      _lines,
      supplierId: _supplierId,
      note: _note.trim().isEmpty ? null : _note.trim(),
      at: fixing == null || fixing.errorCode == 'OCCURRED_AT_TOO_OLD'
          ? null
          : fixing.at,
    );
    final costlier = {
      for (final line in _lines)
        if (line.isCostlier) line.product.id,
    };
    setState(() => _isBusy = true);
    final saved = await saveRecord(
      context,
      ref,
      entry,
      message: S.savedAmount(formatRupiah(entry.amount)),
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved == null) return;
    if (fixing != null) {
      await ref.read(recordServiceProvider).discard(fixing.id);
    }
    if (!mounted) return;
    // Mengubah harga memerlukan sinyal dan hanya untuk pemilik.
    final shouldReprice =
        costlier.isNotEmpty &&
        saved.serverId != null &&
        ref.read(isOwnerProvider) &&
        await askChoice(
          context,
          title: S.costRose,
          message: S.costRoseMessage(costlier.length),
          primary: S.updatePrices,
          secondary: S.later,
        );
    if (!mounted) return;
    if (shouldReprice) {
      context.pushReplacement(
        Routes.prices,
        extra: PricesArgs(label: S.costRose, productIds: costlier),
      );
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold(0, (sum, line) => sum + (line.total ?? 0));
    return AppPage(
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
            isBusy: _isBusy,
            onPressed: _lines.isEmpty ? null : _save,
          ),
        ],
      ),
      children: [
        if (_lines.isEmpty) const Muted(S.purchaseHint),
        for (final line in _lines)
          Padding(
            key: ObjectKey(line),
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: _PurchaseCard(
              line: line,
              showErrors: _showErrors,
              onChanged: () => setState(() {}),
              onRemove: () => setState(() => _lines.remove(line)),
            ),
          ),
        const SizedBox(height: AppSpace.sm),
        OutlinedButton.icon(
          onPressed: _lines.length >= 100 ? null : _add,
          icon: const Icon(Icons.add),
          label: const Text(S.addItem),
        ),
        const SizedBox(height: AppSpace.xl),
        _SupplierChips(
          selected: _supplierId,
          onSelected: (id) => setState(() => _supplierId = id),
        ),
        LabeledField(
          label: S.noteOptional,
          maxLength: 255,
          initialValue: _note,
          onChanged: (value) => _note = value,
        ),
      ],
    );
  }
}

class _SupplierChips extends ConsumerWidget {
  const _SupplierChips({required this.selected, required this.onSelected});

  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppliers = [
      for (final s
          in ref.watch(suppliersProvider).value?.data ?? const <Supplier>[])
        if (!s.isArchived) s,
    ];
    if (suppliers.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(S.supplierOptional, style: context.text.bodySmall),
        Wrap(
          spacing: AppSpace.sm,
          children: [
            for (final supplier in suppliers)
              ChoiceChip(
                label: Text(supplier.name),
                selected: supplier.id == selected,
                onSelected: (on) => onSelected(on ? supplier.id : null),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
      ],
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({
    required this.line,
    required this.showErrors,
    required this.onChanged,
    required this.onRemove,
  });

  final PurchaseLine line;
  final bool showErrors;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  Future<void> _pickDate(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: line.sellBefore ?? today.add(const Duration(days: 180)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 3650)),
    );
    if (date == null) return;
    line.expiresOn = date;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final product = line.product;
    final units = product.activeUnits;
    final cost = line.costPerUnit;
    final previous = product.unitCost(line.unit);
    final until = line.sellBefore;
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
          if (units.length > 1) ...[
            ChoiceChips(
              options: [for (final unit in units) unit.name],
              selected: line.unit.name,
              onSelected: (name) {
                line.unit = units.firstWhere((unit) => unit.name == name);
                onChanged();
              },
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpace.md,
            children: [
              Expanded(
                flex: 2,
                child: LabeledField(
                  label: S.quantity,
                  isQty: true,
                  suffix: line.unit.name,
                  initialValue: line.qtyText,
                  errorText: showErrors && line.qty == null ? S.errQty : null,
                  onChanged: (value) {
                    line.qtyText = value;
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
                  errorText: showErrors && line.total == null
                      ? S.errBuyPrice
                      : null,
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
              previous == null || previous == 0
                  ? S.costPer(formatRupiah(cost), line.unit.name)
                  : S.costPerWithPrevious(
                      formatRupiah(cost),
                      line.unit.name,
                      formatRupiah(previous),
                    ),
            ),
          const SizedBox(height: AppSpace.sm),
          ActionChip(
            avatar: const Icon(Icons.event_outlined),
            label: Text(
              until == null ? S.expiryOptional : S.sellBefore(formatDay(until)),
            ),
            onPressed: () => _pickDate(context),
          ),
        ],
      ),
    );
  }
}
