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
          builder: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SalesCard(home: summary, isOwner: isOwner),
              const SectionTitle(S.needsAttention),
              if (summary.isCalm)
                const Muted(S.allSafe)
              else
                _Attention(summary),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOwner) ...[
                const Expanded(
                  child: _Shortcut(
                    icon: Icons.sell_outlined,
                    label: S.pricesTitle,
                    route: Routes.prices,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
              ],
              const Expanded(
                child: _Shortcut(
                  icon: Icons.checklist,
                  label: S.restockTitle,
                  route: Routes.restock,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isOwner ? S.salesToday : S.mySalesToday,
                  style: context.text.titleMedium,
                ),
              ),
              const MoneyEye(),
            ],
          ),
          PrivateMoney(home.sales, style: context.text.displaySmall),
          const SizedBox(height: AppSpace.xs),
          _MoneyLine(S.salesVsYesterday(home.salesCount), home.yesterday),
          if (home.newDebt > 0) ...[
            _MoneyLine(S.cashIn, home.cashIn),
            _MoneyLine(S.newDebt, home.newDebt),
          ],
          if (profit != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Divider(),
            ),
            _MoneyLine(S.grossProfit, profit, isStrong: true),
          ],
        ],
      ),
    );
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine(this.label, this.value, {this.isStrong = false});

  final String label;
  final int value;
  final bool isStrong;

  @override
  Widget build(BuildContext context) {
    final style = isStrong
        ? context.text.titleMedium
        : context.text.bodySmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          );
    return Wrap(
      spacing: AppSpace.xs,
      children: [
        Text(label, style: style),
        PrivateMoney(value, style: style),
      ],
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
      minTileHeight: AppSize.primaryButton,
      leading: Icon(icon, color: tone.foreground(context)),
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
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => context.push(route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.colors.primary),
          const SizedBox(height: AppSpace.sm),
          Text(label, style: context.text.titleMedium),
        ],
      ),
    );
  }
}
