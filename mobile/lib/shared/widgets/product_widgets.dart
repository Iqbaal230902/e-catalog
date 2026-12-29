import 'package:material_ui/material_ui.dart';

import '../../core/format/format.dart';
import '../../core/strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/theme_context.dart';
import '../../features/products/domain/product.dart';
import 'basics.dart';

/// Tanpa foto: huruf pertama nama di atas warna.
class ProductAvatar extends StatelessWidget {
  const ProductAvatar(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final url = product.imageUrl;
    final letter = _letter(context);
    if (url == null) return ExcludeSemantics(child: letter);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: Image.network(
          url,
          width: AppSize.minTouch,
          height: AppSize.minTouch,
          cacheWidth: 144,
          fit: BoxFit.cover,
          frameBuilder: (_, child, frame, _) => frame == null ? letter : child,
          errorBuilder: (_, _, _) => letter,
        ),
      ),
    );
  }

  Widget _letter(BuildContext context) {
    final tone = product.isFresh ? Tone.good : Tone.warning;
    return SizedBox.square(
      dimension: AppSize.minTouch,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.background(context),
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Center(
          child: Text(
            product.name.characters.first.toUpperCase(),
            textScaler: TextScaler.noScaling,
            style: context.text.titleLarge?.copyWith(
              color: tone.foreground(context),
            ),
          ),
        ),
      ),
    );
  }
}

String stockText(Product product) =>
    '${formatQty(product.stock)} ${product.base.name}';

String priceText(ProductUnit unit) =>
    '${formatRupiah(unit.price)}/${unit.name}';

/// Status terpenting sebuah barang, atau `null` jika aman.
StatusLabel? productStatus(Product product) {
  final days = product.expiresInDays;
  if (product.status == StockStatus.out) {
    return const StatusLabel(
      icon: Icons.close,
      text: S.stockOut,
      tone: Tone.danger,
    );
  }
  if (product.needsSelling) {
    return StatusLabel(
      icon: Icons.schedule,
      text: S.daysLeft(days!),
      tone: days < 0 ? Tone.danger : Tone.warning,
    );
  }
  if (product.status == StockStatus.low) {
    return const StatusLabel(
      icon: Icons.arrow_downward,
      text: S.stockLow,
      tone: Tone.warning,
    );
  }
  return null;
}

class ProductTile extends StatelessWidget {
  const ProductTile({required this.product, required this.onTap, super.key});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = productStatus(product);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          children: [
            ProductAvatar(product),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.xs / 2,
                children: [
                  Text(product.name, style: context.text.titleMedium),
                  Muted(priceText(product.base)),
                  ?status,
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(stockText(product), style: context.text.titleMedium),
          ],
        ),
      ),
    );
  }
}

/// Lembar pilih barang, dipakai Barang Masuk dan Rusak/Susut.
Future<Product?> pickProduct(BuildContext context, List<Product> products) =>
    showModalBottomSheet<Product>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, controller) => ListView.separated(
          controller: controller,
          itemCount: products.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (context, i) => ProductTile(
            product: products[i],
            onTap: () => Navigator.pop(context, products[i]),
          ),
        ),
      ),
    );
