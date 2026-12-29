import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class ExpiringScreen extends ConsumerWidget {
  const ExpiringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(isOwnerProvider);
    final groups = <String, List<Product>>{
      S.groupExpired: [],
      S.groupToday: [],
      S.groupTomorrow: [],
      S.groupSoon: [],
    };
    for (final product in ref.watch(sampleProductsProvider)) {
      if (!product.needsSelling) continue;
      final group = switch (product.expiresInDays!) {
        < 0 => S.groupExpired,
        0 => S.groupToday,
        1 => S.groupTomorrow,
        _ => S.groupSoon,
      };
      groups[group]!.add(product);
    }
    return AppPage(
      isSample: true,
      title: S.expiringTitle,
      children: [
        for (final MapEntry(key: title, value: products) in groups.entries)
          if (products.isNotEmpty) ...[
            SectionTitle(title),
            for (final product in products) ...[
              _ExpiringCard(product: product, isOwner: isOwner),
              const SizedBox(height: AppSpace.sm),
            ],
          ],
      ],
    );
  }
}

class _ExpiringCard extends StatelessWidget {
  const _ExpiringCard({required this.product, required this.isOwner});

  final Product product;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueRow(
            label: product.name,
            value: S.remaining(stockText(product)),
            isStrong: true,
          ),
          Muted(S.receivedAgo(product.receivedDaysAgo!)),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              if (isOwner)
                OutlinedButton(
                  style: _compact,
                  onPressed: () => context.push(Routes.prices),
                  child: const Text(S.lowerPrice),
                ),
              OutlinedButton(
                style: _compact,
                onPressed: () => context.push(Routes.wasteFor(product.id)),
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
