import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../products/data/products_provider.dart';
import '../data/home_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeProvider);
    final isOwner = ref.watch(isOwnerProvider);
    final pending = ref
        .watch(pendingProvider)
        .where((entry) => entry.kind != OutboxKind.customer)
        .length;
    final failed = ref.watch(failedProvider).length;
    return AppPage(
      greeting: S.hello(ref.watch(accountProvider)?.name ?? ''),
      title: ref.watch(warungNameProvider),
      isRefreshing: home.value?.isRefreshing ?? false,
      onRefresh: () async {
        ref.invalidate(homeProvider);
        await ref.read(syncProvider.notifier).run();
      },
      children: [
        Muted(formatLongDate(DateTime.now())),
        const SizedBox(height: AppSpace.sm),
        if (isOwner &&
            ref.watch(syncProvider).hasData &&
            ref.watch(productsProvider).isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(S.firstProducts, style: context.text.titleMedium),
                  const SizedBox(height: AppSpace.md),
                  PrimaryButton(
                    label: S.addFirstProduct,
                    icon: Icons.add,
                    onPressed: () => context.push(Routes.newProduct),
                  ),
                ],
              ),
            ),
          ),
        if (pending + failed > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: Wrap(
              spacing: AppSpace.sm,
              children: [
                if (pending > 0)
                  ActionChip(
                    avatar: const Icon(Icons.schedule),
                    label: Text(S.pendingRecords(pending)),
                    onPressed: () => context.push(Routes.outbox),
                  ),
                if (failed > 0)
                  ActionChip(
                    avatar: Icon(
                      Icons.error_outline,
                      color: context.colors.error,
                    ),
                    backgroundColor: context.colors.errorContainer,
                    label: Text(S.failedRecords(failed)),
                    onPressed: () => context.push(Routes.outbox),
                  ),
              ],
            ),
          ),
        LoadedView(
          value: home,
          onRetry: () => ref.invalidate(homeProvider),
          builder: (summary) => _SalesCard(home: summary, isOwner: isOwner),
        ),
        const SizedBox(height: AppSpace.lg),
        _Menu([
          const (Icons.point_of_sale, Tone.good, S.recordSell, Routes.sell),
          if (ref.watch(accountProvider)?.canPurchase ?? false)
            const (
              Icons.move_to_inbox,
              Tone.info,
              S.recordPurchase,
              Routes.purchase,
            ),
          if (isOwner)
            const (
              Icons.sell_outlined,
              Tone.warning,
              S.pricesTitle,
              Routes.prices,
            ),
          const (Icons.checklist, Tone.accent, S.restockTitle, Routes.restock),
        ]),
        if (home.value?.data case final summary?) ...[
          const SectionTitle(S.needsAttention),
          if (summary.isCalm) const Muted(S.allSafe) else _Attention(summary),
        ],
      ],
    );
  }
}

typedef _MenuItem = (IconData, Tone, String, String);

/// Satu baris ikon, supaya terlihat tanpa menggulir.
class _Menu extends StatelessWidget {
  const _Menu(this.items);

  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpace.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final item in items) Expanded(child: _Shortcut(item))],
    ),
  );
}

class _Attention extends StatelessWidget {
  const _Attention(this.home);

  final HomeSummary home;

  @override
  Widget build(BuildContext context) => AppCard.rows(
    rows: [
      if (home.expired > 0)
        _AttentionRow(
          icon: Icons.close,
          tone: Tone.danger,
          text: S.expiredCount(home.expired),
          route: Routes.expiring,
        ),
      if (home.expiring > 0)
        _AttentionRow(
          icon: Icons.schedule,
          tone: Tone.warning,
          text: S.expiringCount(home.expiring),
          route: Routes.expiring,
        ),
      if (home.outOrLow > 0)
        _AttentionRow(
          icon: Icons.arrow_downward,
          tone: Tone.warning,
          text: S.outOrLowCount(home.outOrLow),
          route: Routes.restock,
        ),
      if (home.debtTotal case final total? when total > 0)
        _AttentionRow(
          icon: Icons.menu_book_outlined,
          tone: Tone.good,
          text: S.debtsTitle,
          money: total,
          detail: S.customerCount(home.debtors ?? 0),
          route: Routes.debts,
        ),
    ],
  );
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.home, required this.isOwner});

  final HomeSummary home;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final profit = home.grossProfit;
    final color = context.colors.onPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.status.hero,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isOwner ? S.salesToday : S.mySalesToday,
                    style: context.text.titleMedium?.copyWith(color: color),
                  ),
                ),
                MoneyEye(color: color),
              ],
            ),
            PrivateMoney(
              home.sales,
              style: context.text.displaySmall?.copyWith(color: color),
            ),
            const SizedBox(height: AppSpace.xs),
            Wrap(
              spacing: AppSpace.xs,
              children: [
                Text(
                  S.salesVsYesterday(home.salesCount),
                  style: context.text.bodySmall?.copyWith(color: color),
                ),
                PrivateMoney(
                  home.yesterday,
                  style: context.text.bodySmall?.copyWith(color: color),
                ),
              ],
            ),
            if (profit != null || home.newDebt > 0) ...[
              const SizedBox(height: AppSpace.md),
              _HeroPanel([
                if (profit != null) (S.grossProfit, profit),
                if (home.newDebt > 0) ...[
                  (S.cashIn, home.cashIn),
                  (S.newDebt, home.newDebt),
                ],
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rincian di bidang yang sedikit lebih gelap di dalam kartu penjualan.
class _HeroPanel extends StatelessWidget {
  const _HeroPanel(this.rows);

  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.shadow.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
        child: Column(
          spacing: AppSpace.xs,
          children: [
            for (final (label, value) in rows)
              Row(
                spacing: AppSpace.sm,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: context.text.bodySmall?.copyWith(color: color),
                    ),
                  ),
                  PrivateMoney(
                    value,
                    style: context.text.titleMedium?.copyWith(color: color),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.tone,
    required this.text,
    required this.route,
    this.money,
    this.detail,
  });

  final IconData icon;
  final Tone tone;
  final String text;
  final String route;
  final int? money;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 68,
      leading: ToneIcon(icon, tone),
      title: Wrap(
        spacing: AppSpace.sm,
        children: [
          Text(text),
          if (money != null)
            PrivateMoney(money!, style: context.text.titleMedium),
        ],
      ),
      subtitle: detail == null ? null : Muted(detail!),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.item);

  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    final (icon, tone, label, route) = item;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.button),
      onTap: () => context.push(route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Column(
          spacing: AppSpace.sm,
          children: [
            ToneIcon(icon, tone),
            Text(
              label,
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
