import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class WasteScreen extends ConsumerStatefulWidget {
  const WasteScreen({this.productId, super.key});

  /// Terisi jika dibuka dari tombol "Buang" di Segera Jual.
  final String? productId;

  @override
  ConsumerState<WasteScreen> createState() => _WasteScreenState();
}

class _WasteScreenState extends ConsumerState<WasteScreen> {
  static const _reasons = [
    (Icons.compost, S.reasonRotten),
    (Icons.broken_image_outlined, S.reasonDamaged),
    (Icons.event_busy_outlined, S.reasonExpired),
    (Icons.scale_outlined, S.reasonShrinkage),
    (Icons.home_outlined, S.reasonOwnUse),
    (Icons.more_horiz, S.reasonOther),
  ];

  late Product? _product = widget.productId == null
      ? null
      : ref.read(sampleProductProvider(widget.productId!));
  late String? _reason = _product == null ? null : S.reasonRotten;

  Future<void> _pick() async {
    final product = await pickProduct(
      context,
      ref.read(sampleProductsProvider),
    );
    if (product != null) setState(() => _product = product);
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    return AppPage(
      isSample: true,
      title: S.recordWaste,
      bottom: PrimaryButton(
        label: S.save,
        onPressed: product == null || _reason == null
            ? null
            : () => showSaved(context, S.saved),
      ),
      children: [
        if (product == null)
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
          LabeledField(
            key: ValueKey(product.id),
            label: S.quantity,
            isQty: true,
            suffix: product.base.name,
            initialValue: widget.productId == null
                ? null
                : editableQty(product.stock),
          ),
        ],
        const SectionTitle(S.reason),
        for (final (icon, label) in _reasons) ...[
          _ReasonCard(
            icon: icon,
            label: label,
            isSelected: _reason == label,
            onTap: () => setState(() => _reason = label),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        const SizedBox(height: AppSpace.sm),
        LabeledField(
          label: _reason == S.reasonOther ? S.noteRequired : S.noteOptional,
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
