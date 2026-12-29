import '../../../shared/ui.dart';
import '../data/products_provider.dart';
import '../domain/product.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({this.id, super.key});

  /// Kosong untuk barang baru.
  final String? id;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  late final _product = widget.id == null
      ? null
      : ref.read(productProvider(widget.id!));
  late bool _isFresh = _product?.isFresh ?? true;
  late String _unit = _product?.base.name ?? 'kg';
  late int _freshDays = _product?.freshDays ?? 3;
  late int? _price = _product?.base.price;
  late String? _category = _product?.category;

  bool get _isNew => _product == null;

  void _setKind(String kind) => setState(() {
    _isFresh = kind == S.kindFresh;
    if (_isNew) _unit = _isFresh ? 'kg' : 'pcs';
  });

  @override
  Widget build(BuildContext context) {
    final cost = _product?.avgCost;
    final price = _price;
    return AppPage(
      title: _isNew ? S.newProduct : S.editProduct,
      bottom: PrimaryButton(
        label: S.save,
        onPressed: () {
          showSaved(context, S.saved);
          context.pop();
        },
      ),
      children: [
        if (_isNew) ...[
          Text(S.kind, style: context.text.bodySmall),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: S.kindFresh,
                  icon: Icon(Icons.eco_outlined),
                  label: Text(S.kindFresh),
                ),
                ButtonSegment(
                  value: S.kindPackaged,
                  icon: Icon(Icons.inventory_2_outlined),
                  label: Text(S.kindPackaged),
                ),
              ],
              selected: {_isFresh ? S.kindFresh : S.kindPackaged},
              onSelectionChanged: (value) => _setKind(value.first),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
        ],
        LabeledField(
          label: S.productName,
          hint: S.productNameHint,
          initialValue: _product?.name,
        ),
        if (_isNew) ...[
          Text(S.countedIn, style: context.text.bodySmall),
          const SizedBox(height: AppSpace.xs),
          ChoiceChips(
            options: S.commonUnits,
            selected: _unit,
            wrap: true,
            onSelected: (value) => setState(() => _unit = value),
          ),
          const SizedBox(height: AppSpace.lg),
        ],
        LabeledField(
          label: S.pricePer(_unit),
          isMoney: true,
          initialValue: price == null ? null : formatNumber(price),
          onChanged: (value) => setState(() => _price = parseRupiah(value)),
        ),
        if (cost != null && price != null && price < cost) ...[
          Notice(text: S.belowCost(formatRupiah(cost))),
          const SizedBox(height: AppSpace.lg),
        ],
        if (_isNew)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpace.md,
            children: [
              Expanded(
                child: LabeledField(
                  label: S.stockNow,
                  isQty: true,
                  suffix: _unit,
                ),
              ),
              const Expanded(
                child: LabeledField(label: S.totalCost, isMoney: true),
              ),
            ],
          ),
        if (_isFresh) ...[
          Text(S.freshForDays, style: context.text.bodySmall),
          const SizedBox(height: AppSpace.xs),
          QtyStepper(
            value: S.days(_freshDays),
            onMinus: _freshDays > 1 ? () => setState(() => _freshDays--) : null,
            onPlus: _freshDays < 60 ? () => setState(() => _freshDays++) : null,
          ),
          const SizedBox(height: AppSpace.lg),
        ],
        ExpansionTile(
          title: const Text(S.moreSettings),
          subtitle: const Muted(S.moreSettingsHint),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: AppSpace.sm),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          shape: const Border(),
          children: [
            Text(S.category, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            ChoiceChips(
              options: ref.watch(categoriesProvider),
              selected: _category,
              wrap: true,
              onSelected: (value) => setState(() => _category = value),
            ),
            const SizedBox(height: AppSpace.lg),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text(S.addPhoto),
            ),
            const SizedBox(height: AppSpace.lg),
            LabeledField(
              label: S.barcode,
              initialValue: _product?.base.barcode,
            ),
            LabeledField(
              label: S.lowStockLimit,
              isQty: true,
              suffix: _unit,
              initialValue: _product == null
                  ? null
                  : formatQty(_product.minStock),
            ),
            Text(S.otherUnits, style: context.text.bodySmall),
            for (final unit in _product?.units.skip(1) ?? const <ProductUnit>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  S.unitSentence(
                    unit.name,
                    formatQty(unit.factor),
                    _unit,
                    formatRupiah(unit.price),
                  ),
                ),
                trailing: const Icon(Icons.edit_outlined),
              ),
            TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.add),
              label: const Text(S.addUnit),
            ),
          ],
        ),
      ],
    );
  }
}
