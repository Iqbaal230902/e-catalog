import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../history/data/records_provider.dart';
import '../../history/presentation/record_widgets.dart';
import '../data/products_provider.dart';
import '../domain/product.dart';

class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productProvider(id));
    if (product == null) {
      return const AppPage(title: '', children: [EmptyState(S.noProductFound)]);
    }
    final isOwner = ref.watch(isOwnerProvider);
    final cost = product.avgCost;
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
                onTap: () => showSaved(context, S.archiveBlocked),
                child: const Text(S.archive),
              ),
            ],
          ),
      ],
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Muted(S.currentStock),
              Text(stockText(product), style: context.text.displaySmall),
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ?status,
                  Muted(S.receivedAgo(product.receivedDaysAgo)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        const IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.sm,
            children: [
              Expanded(
                child: _QuickAction(
                  Icons.point_of_sale,
                  S.recordSell,
                  Routes.sell,
                ),
              ),
              Expanded(
                child: _QuickAction(
                  Icons.move_to_inbox,
                  S.recordPurchase,
                  Routes.purchase,
                ),
              ),
              Expanded(
                child: _QuickAction(
                  Icons.delete_outline,
                  S.damaged,
                  Routes.waste,
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(S.unitsAndPrices),
        AppCard.rows(
          rows: [
            for (final unit in product.units)
              _UnitRow(unit: unit, base: product.base, cost: cost),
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
          AppCard.rows(
            rows: [
              for (final record in ref.watch(recordsProvider))
                for (final item in record.items)
                  if (item.name == product.name)
                    RecordItemRow(record: record, item: item),
            ],
          ),
        ],
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(this.icon, this.label, this.route);

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      vertical: AppSpace.md,
      horizontal: AppSpace.xs,
    ),
    onTap: () => context.push(route),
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
    final unitCost = cost == null
        ? null
        : (unit.factor.toDouble() * cost!).round();
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(unit.name, style: context.text.titleMedium),
                if (!unit.isBase)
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
