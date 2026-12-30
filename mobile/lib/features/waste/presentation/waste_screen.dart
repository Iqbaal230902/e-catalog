import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../products/data/products_provider.dart';
import '../../products/domain/product.dart';
import '../data/waste_entry.dart';

/// Isi awal: dari tombol "Buang", halaman barang, atau catatan yang ditolak.
class WasteArgs {
  const WasteArgs({
    this.productId,
    this.qty,
    this.isExpired = false,
    this.fixing,
  });

  final String? productId;
  final Decimal? qty;
  final bool isExpired;
  final OutboxEntry? fixing;
}

class WasteScreen extends ConsumerStatefulWidget {
  const WasteScreen({this.args = const WasteArgs(), super.key});

  final WasteArgs args;

  @override
  ConsumerState<WasteScreen> createState() => _WasteScreenState();
}

class _WasteScreenState extends ConsumerState<WasteScreen> {
  static const _reasons = [
    (Icons.compost, 'ROTTEN'),
    (Icons.broken_image_outlined, 'DAMAGED'),
    (Icons.event_busy_outlined, 'EXPIRED'),
    (Icons.scale_outlined, 'SHRINKAGE'),
    (Icons.home_outlined, 'OWN_USE'),
    (Icons.more_horiz, 'OTHER'),
  ];

  late final Map<String, dynamic>? _fixed =
      (widget.args.fixing?.body['items'] as List?)?.first
          as Map<String, dynamic>?;
  late Product? _product = _find(
    widget.args.productId ?? _fixed?['productId'] as String?,
  );
  late ProductUnit? _unit =
      _product?.unitById('${_fixed?['productUnitId']}') ?? _product?.base;
  late String _qtyText = switch (widget.args.qty ??
      Decimal.tryParse('${_fixed?['qty']}')) {
    final qty? => editableQty(qty),
    null => '',
  };
  late String? _reason =
      _fixed?['reason'] as String? ??
      (widget.args.qty == null
          ? null
          : widget.args.isExpired && !(_product?.isFresh ?? true)
          ? 'EXPIRED'
          : 'ROTTEN');
  late String _note = widget.args.fixing?.body['note'] as String? ?? '';
  bool _isBusy = false;
  bool _showErrors = false;

  Product? _find(String? id) =>
      ref.read(productsProvider).where((p) => p.id == id).firstOrNull;

  Decimal? get _qty {
    final value = parseQty(_qtyText);
    return value != null && value > Decimal.zero ? value : null;
  }

  bool get _isNoteMissing => _reason == 'OTHER' && _note.trim().isEmpty;

  Future<void> _pick() async {
    final product = await pickProduct(context, ref.read(productsProvider));
    if (product == null) return;
    setState(() {
      _product = product;
      _unit = product.base;
      _qtyText = '';
    });
  }

  Future<void> _save() async {
    setState(() => _showErrors = true);
    final (product, unit, qty, reason) = (_product, _unit, _qty, _reason);
    if (qty == null || _isNoteMissing) {
      showMessage(context, S.checkInput);
      return;
    }
    final fixing = widget.args.fixing;
    setState(() => _isBusy = true);
    final saved = await saveRecord(
      context,
      ref,
      wasteEntry(
        product: product!,
        unit: unit!,
        qty: qty,
        reason: reason!,
        note: _note.trim().isEmpty ? null : _note.trim(),
        at: fixing == null || fixing.errorCode == 'OCCURRED_AT_TOO_OLD'
            ? null
            : fixing.at,
      ),
      message: S.savedWaste('${formatQty(qty)} ${unit.name} ${product.name}'),
    );
    if (saved != null && fixing != null) {
      await ref.read(recordServiceProvider).discard(fixing.id);
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved != null) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    final unit = _unit;
    return AppPage(
      title: S.recordWaste,
      bottom: PrimaryButton(
        label: S.save,
        isBusy: _isBusy,
        onPressed: product == null || _reason == null ? null : _save,
      ),
      children: [
        if (product == null || unit == null)
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.search),
            label: const Text(S.chooseProduct),
          )
        else ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: ProductTile(product: product, onTap: _pick),
          ),
          const SizedBox(height: AppSpace.lg),
          if (product.activeUnits.length > 1) ...[
            ChoiceChips(
              options: [for (final u in product.activeUnits) u.name],
              selected: unit.name,
              onSelected: (name) => setState(
                () => _unit = product.activeUnits.firstWhere(
                  (u) => u.name == name,
                ),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          LabeledField(
            key: ValueKey(product.id),
            label: S.quantity,
            isQty: true,
            suffix: unit.name,
            initialValue: _qtyText,
            errorText: _showErrors && _qty == null ? S.errQty : null,
            onChanged: (value) => setState(() => _qtyText = value),
          ),
        ],
        const SectionTitle(S.reason),
        for (final (icon, reason) in _reasons) ...[
          _ReasonCard(
            icon: icon,
            label: S.wasteReason(reason),
            isSelected: _reason == reason,
            onTap: () => setState(() => _reason = reason),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        const SizedBox(height: AppSpace.sm),
        LabeledField(
          label: _reason == 'OTHER' ? S.noteRequired : S.noteOptional,
          maxLength: 255,
          initialValue: _note,
          errorText: _showErrors && _isNoteMissing ? S.errNote : null,
          onChanged: (value) => setState(() => _note = value),
        ),
      ],
    );
  }
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: isSelected ? context.colors.primaryContainer : null,
        child: ListTile(
          minTileHeight: AppSize.primaryButton,
          leading: Icon(icon, color: context.colors.primary),
          title: Text(label),
          trailing: isSelected
              ? Icon(Icons.check, color: context.colors.primary)
              : null,
          onTap: onTap,
        ),
      ),
    );
  }
}
