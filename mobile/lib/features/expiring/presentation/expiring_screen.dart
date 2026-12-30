import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../prices/presentation/prices_screen.dart';
import '../../waste/presentation/waste_screen.dart';
import '../data/expiring_provider.dart';

class ExpiringScreen extends ConsumerWidget {
  const ExpiringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batches = ref.watch(expiringProvider);
    return AppPage(
      title: S.expiringTitle,
      isRefreshing: batches.value?.isRefreshing ?? false,
      children: [
        LoadedView(
          value: batches,
          onRetry: () => ref.invalidate(expiringProvider),
          builder: (items) => items.isEmpty
              ? const EmptyState(S.nothingExpiring)
              : _Groups(items, isOwner: ref.watch(isOwnerProvider)),
        ),
      ],
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups(this.batches, {required this.isOwner});

  final List<ExpiringBatch> batches;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<ExpiringBatch>>{};
    for (final batch in batches) {
      final group = switch (batch.daysLeft) {
        < 0 => S.groupExpired,
        0 => S.groupToday,
        1 => S.groupTomorrow,
        _ => S.groupSoon,
      };
      groups.putIfAbsent(group, () => []).add(batch);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: title, value: items) in groups.entries) ...[
          SectionTitle(title),
          for (final batch in items) ...[
            _BatchCard(batch: batch, isOwner: isOwner),
            const SizedBox(height: AppSpace.sm),
          ],
        ],
      ],
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({required this.batch, required this.isOwner});

  final ExpiringBatch batch;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueRow(
            label: batch.name,
            value: S.remaining('${formatQty(batch.qty)} ${batch.unit}'),
            isStrong: true,
          ),
          Muted(S.receivedAgo(daysBetween(batch.receivedAt, DateTime.now()))),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              if (isOwner)
                OutlinedButton(
                  style: _compact,
                  onPressed: () => context.push(
                    Routes.prices,
                    extra: PricesArgs(
                      label: batch.name,
                      productIds: {batch.productId},
                    ),
                  ),
                  child: const Text(S.lowerPrice),
                ),
              OutlinedButton(
                style: _compact,
                onPressed: () => context.push(
                  Routes.waste,
                  extra: WasteArgs(
                    productId: batch.productId,
                    qty: batch.qty,
                    isExpired: batch.daysLeft < 0,
                  ),
                ),
                child: const Text(S.discard),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static final _compact = OutlinedButton.styleFrom(
    minimumSize: const Size(AppSize.minTouch, AppSize.minTouch),
  );
}
