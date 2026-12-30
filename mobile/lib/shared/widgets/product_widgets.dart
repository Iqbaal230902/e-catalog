import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/format.dart';
import '../../core/router/routes.dart';
import '../../core/strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/theme_context.dart';
import '../../features/products/domain/common_photos.dart';
import '../../features/products/domain/product.dart';
import 'basics.dart';
import 'inputs.dart';

/// Foto dari pemilik; kalau tidak ada, foto bawaan sesuai nama barang;
/// kalau tidak dikenal, huruf pertama nama di atas warna.
class ProductAvatar extends StatelessWidget {
  const ProductAvatar(this.product, {this.size = 64, super.key});

  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = _fallback(context);
    final url = product.imageUrl;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: url == null
              ? fallback
              : Image.network(
                  url,
                  cacheWidth: _pixels(context),
                  fit: BoxFit.cover,
                  frameBuilder: (_, child, frame, _) =>
                      frame == null ? fallback : child,
                  errorBuilder: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }

  /// Foto dibuka seukuran tampilannya, supaya hemat memori di HP murah.
  int _pixels(BuildContext context) =>
      (size * MediaQuery.devicePixelRatioOf(context)).round();

  Widget _fallback(BuildContext context) {
    final photo = commonPhoto(product.name);
    if (photo != null) {
      return ColoredBox(
        color: context.colors.surfaceContainerHighest,
        child: Padding(
          padding: EdgeInsets.all(size / 16),
          child: Image.asset(photo, cacheWidth: _pixels(context)),
        ),
      );
    }
    final tone = product.isFresh ? Tone.good : Tone.warning;
    return ColoredBox(
      color: tone.background(context),
      child: Center(
        child: Text(
          product.name.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: context.text.titleLarge?.copyWith(
            color: tone.foreground(context),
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
                  Text(
                    priceText(product.base),
                    style: context.text.titleMedium?.copyWith(
                      color: context.colors.primary,
                    ),
                  ),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (product.status != StockStatus.out)
                        Muted(S.stockOf(stockText(product))),
                      ?status,
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lembar pilih barang, dipakai Barang Masuk, Rusak/Susut, dan Daftar Belanja.
Future<Product?> pickProduct(BuildContext context, List<Product> products) =>
    showModalBottomSheet<Product>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ProductPicker(products),
    );

class _ProductPicker extends StatefulWidget {
  const _ProductPicker(this.products);

  final List<Product> products;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _query = '';

  Future<void> _scan() async {
    final code = await context.push<String>(Routes.scan);
    if (code == null || !mounted) return;
    final found = widget.products.where((p) => p.hasBarcode(code)).firstOrNull;
    if (found != null) {
      Navigator.pop(context, found);
    } else {
      showMessage(context, S.unknownBarcode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final product in widget.products)
        if (product.name.toLowerCase().contains(_query)) product,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: SearchField(
                hint: S.searchProduct,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                onScan: _scan,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Expanded(
              child: found.isEmpty
                  ? ListView(
                      controller: controller,
                      children: [
                        EmptyState(
                          widget.products.isEmpty
                              ? S.noProducts
                              : S.noProductFound,
                        ),
                      ],
                    )
                  : ListView.separated(
                      controller: controller,
                      itemCount: found.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, i) => ProductTile(
                        product: found[i],
                        onTap: () => Navigator.pop(context, found[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
