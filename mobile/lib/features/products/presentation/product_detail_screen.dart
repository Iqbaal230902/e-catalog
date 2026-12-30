import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../../waste/presentation/waste_screen.dart';
import '../data/products_provider.dart';
import '../data/products_repository.dart';
import '../domain/product.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({required this.id, super.key});

  final String id;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  bool _isBusy = false;

  String get id => widget.id;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _isBusy = true);
    try {
      await action();
      if (mounted) showMessage(context, success);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _archive(Product product) async {
    final sure = await confirm(
      context,
      title: '${S.archive} ${product.name}?',
      message: S.archiveConfirm,
      action: S.archive,
    );
    if (!sure) return;
    await _run(
      () => ref.read(productsRepositoryProvider).archive(id),
      S.archived,
    );
  }

  Future<void> _restore() =>
      _run(() => ref.read(productsRepositoryProvider).restore(id), S.saved);

  @override
  Widget build(BuildContext context) {
    final product = ref.watch(productProvider(id));
    if (product == null) {
      return const AppPage(title: '', children: [EmptyState(S.noProductFound)]);
    }
    final isOwner = ref.watch(isOwnerProvider);
    final cost = product.costRupiah;
    final expiry = product.nearestExpiry;
    final status = productStatus(product);
    return AppPage(
      title: product.name,
      actions: [
        if (isOwner)
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => context.push(Routes.editProduct(id)),
                child: const Text(S.edit),
              ),
              PopupMenuItem(
                enabled: !_isBusy,
                onTap: () =>
                    product.isArchived ? _restore() : _archive(product),
                child: Text(product.isArchived ? S.restore : S.archive),
              ),
            ],
          ),
      ],
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: ProductAvatar(product, size: 160)),
              const SizedBox(height: AppSpace.lg),
              Muted(S.currentStock),
              Text(stockText(product), style: context.text.displaySmall),
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (product.isArchived)
                    const StatusLabel(
                      icon: Icons.inventory_2_outlined,
                      text: S.archived,
                      tone: Tone.warning,
                    ),
                  ?status,
                  if (expiry != null && product.stock > Decimal.zero)
                    Muted(S.expiresOn(formatDate(expiry))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.sm,
            children: [
              const Expanded(
                child: _QuickAction(
                  Icons.point_of_sale,
                  S.recordSell,
                  Routes.sell,
                ),
              ),
              if (ref.watch(accountProvider)?.canPurchase ?? false)
                Expanded(
                  child: _QuickAction(
                    Icons.move_to_inbox,
                    S.recordPurchase,
                    Routes.purchase,
                    extra: PurchaseArgs(items: {id: null}),
                  ),
                ),
              Expanded(
                child: _QuickAction(
                  Icons.delete_outline,
                  S.damaged,
                  Routes.waste,
                  extra: WasteArgs(productId: id),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(S.unitsAndPrices),
        AppCard.rows(
          rows: [
            for (final unit in product.activeUnits)
              _UnitRow(
                unit: unit,
                base: product.base,
                cost: product.unitCost(unit),
              ),
          ],
        ),
        if (cost != null) ...[
          const SizedBox(height: AppSpace.md),
          AppCard(
            child: ValueRow(
              label: S.averageCost,
              value: '${formatRupiah(cost)}/${product.base.name}',
            ),
          ),
        ],
        if (isOwner) ...[
          const SectionTitle(S.stockHistory),
          _Movements(product),
        ],
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(this.icon, this.label, this.route, {this.extra});

  final IconData icon;
  final String label;
  final String route;

  /// Barang ini langsung terisi di formulirnya.
  final Object? extra;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      vertical: AppSpace.md,
      horizontal: AppSpace.xs,
    ),
    onTap: () => context.push(route, extra: extra),
    child: Column(
      children: [
        Icon(icon, color: context.colors.primary),
        const SizedBox(height: AppSpace.xs),
        Text(label, textAlign: TextAlign.center, style: context.text.bodySmall),
      ],
    ),
  );
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({required this.unit, required this.base, required this.cost});

  final ProductUnit unit;
  final ProductUnit base;
  final int? cost;

  @override
  Widget build(BuildContext context) {
    final unitCost = cost;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(unit.name, style: context.text.titleMedium),
                if (unit != base)
                  Muted(
                    S.unitEquals(unit.name, formatQty(unit.factor), base.name),
                  ),
                if (unitCost != null)
                  Muted(S.profitAbout(formatRupiah(unit.price - unitCost))),
              ],
            ),
          ),
          Text(formatRupiah(unit.price), style: context.text.titleMedium),
        ],
      ),
    );
  }
}

/// Riwayat stok hanya ada di server, jadi butuh sinyal.
class _Movements extends ConsumerWidget {
  const _Movements(this.product);

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = movementsProvider(product.id);
    return switch (ref.watch(provider)) {
      AsyncData(value: final rows) when rows.isEmpty => const Muted(
        S.noMovements,
      ),
      AsyncData(value: final rows) => AppCard.rows(
        rows: [for (final row in rows) _MovementRow(row, product.base.name)],
      ),
      AsyncError(:final error) => ErrorState(
        error: error is ApiException
            ? error
            : const ApiException('INTERNAL_ERROR'),
        onRetry: () => ref.invalidate(provider),
      ),
      _ => const LinearProgressIndicator(),
    };
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow(this.movement, this.unit);

  final StockMovement movement;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final isIn = movement.change > Decimal.zero;
    final label = S.movementType(movement.type);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueRow(
            label: movement.isReversal ? S.reversalOf(label) : label,
            value: '${isIn ? '+' : ''}${formatQty(movement.change)} $unit',
            isStrong: true,
            color: isIn ? context.colors.primary : null,
          ),
          Muted(
            '${formatWhen(movement.at)} · ${movement.by} · '
            '${S.balanceIs(formatQty(movement.balance))}',
          ),
        ],
      ),
    );
  }
}
