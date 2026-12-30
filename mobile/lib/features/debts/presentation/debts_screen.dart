import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';
import 'customer_forms.dart';

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({this.isPaying = false, super.key});

  /// Dibuka dari Catat → Bayar Kasbon: memilih pelanggan langsung ke jumlahnya.
  final bool isPaying;

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  String _sort = S.sortOldest;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(customersProvider);
    final isOwner = ref.watch(isOwnerProvider);
    final sync = ref.watch(syncProvider);
    final owing = all.where((c) => c.balance > 0);
    final shown = [
      for (final c in _sort == S.all ? all : owing)
        if (c.name.toLowerCase().contains(_query)) c,
    ];
    switch (_sort) {
      case S.sortOldest:
        shown.sort((a, b) => a.debtSince!.compareTo(b.debtSince!));
      case S.sortLargest:
        shown.sort((a, b) => b.balance.compareTo(a.balance));
    }
    void refresh() => ref.read(syncProvider.notifier).run();
    return AppPage(
      title: widget.isPaying ? S.recordDebtPayment : S.debtsTitle,
      isRefreshing: sync.isRunning && all.isNotEmpty,
      onRefresh: ref.read(syncProvider.notifier).run,
      actions: [
        if (isOwner)
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => context.push(Routes.importDebts),
                child: const Text(S.importBook),
              ),
            ],
          ),
      ],
      fab: ref.watch(accountProvider)?.canGiveCredit ?? false
          ? FloatingActionButton.extended(
              onPressed: () => showCustomerForm(context),
              icon: const Icon(Icons.person_add_alt),
              label: const Text(S.customer),
            )
          : null,
      children: [
        if (sync.error case final error? when all.isNotEmpty)
          StaleNotice(error: error, onRetry: refresh),
        if (isOwner) ...[
          HeroCard(
            title: S.totalUnpaid,
            amount: owing.fold(0, (sum, c) => sum + c.balance),
            isPrivate: true,
            caption: S.peopleCount(owing.length),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        SearchField(
          hint: S.searchCustomer,
          onChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
        const SizedBox(height: AppSpace.sm),
        ChoiceChips(
          options: const [S.sortOldest, S.sortLargest, S.all],
          selected: _sort,
          onSelected: (value) => setState(() => _sort = value),
        ),
        const SizedBox(height: AppSpace.sm),
        if (shown.isNotEmpty)
          AppCard.rows(
            rows: [
              for (final customer in shown)
                _CustomerRow(
                  customer,
                  route: widget.isPaying
                      ? Routes.payDebt(customer.id)
                      : Routes.customer(customer.id),
                ),
            ],
          )
        else
          switch (sync) {
            _ when _query.isNotEmpty => const EmptyState(S.noCustomerFound),
            _ when all.isNotEmpty || sync.hasData => EmptyState(
              S.noDebts,
              action: isOwner ? S.importBook : null,
              onAction: () => context.push(Routes.importDebts),
            ),
            SyncState(:final error?) => ErrorState(
              error: error,
              onRetry: refresh,
            ),
            _ => const ListSkeleton(),
          },
      ],
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow(this.customer, {required this.route});

  final Customer customer;
  final String route;

  @override
  Widget build(BuildContext context) {
    final since = customer.debtSince;
    final paid = customer.lastPaymentAt;
    final isDeposit = customer.balance < 0;
    return InkWell(
      onTap: () => context.push(route),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.md,
          children: [
            PersonAvatar(
              customer.name,
              tone: customer.overLimit ? Tone.danger : Tone.good,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueRow(
                    label: customer.name,
                    value: isDeposit
                        ? S.deposit(formatRupiah(-customer.balance))
                        : customer.balance == 0
                        ? S.settled
                        : formatRupiah(customer.balance),
                    isStrong: true,
                    color: customer.balance <= 0
                        ? context.colors.primary
                        : null,
                  ),
                  Muted(
                    [
                      if (since != null)
                        S.sinceDays(daysBetween(since, DateTime.now())),
                      if (paid != null) S.lastPaid(formatDay(paid)),
                    ].join(' · '),
                  ),
                  if (customer.overLimit) ...[
                    const SizedBox(height: AppSpace.xs),
                    StatusLabel(
                      icon: Icons.priority_high,
                      text: S.pastLimit(formatRupiah(customer.limit!)),
                      tone: Tone.danger,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
