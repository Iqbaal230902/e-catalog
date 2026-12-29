import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  String _sort = S.sortOldest;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(customersProvider);
    final owing = all.where((c) => c.balance > 0);
    final shown =
        (_sort == S.all ? all : owing)
            .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
            .toList()
          ..sort(
            (a, b) => _sort == S.sortOldest
                ? a.debtSince!.compareTo(b.debtSince!)
                : b.balance.compareTo(a.balance),
          );
    return AppPage(
      isSample: true,
      title: S.debtsTitle,
      fab: FloatingActionButton.extended(
        onPressed: () => _addCustomer(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text(S.customer),
      ),
      children: [
        if (ref.watch(isOwnerProvider)) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(child: Text(S.totalUnpaid)),
                    MoneyEye(),
                  ],
                ),
                PrivateMoney(
                  owing.fold(0, (sum, c) => sum + c.balance),
                  style: context.text.displaySmall,
                ),
                Muted(S.peopleCount(owing.length)),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        SearchField(
          hint: S.searchCustomer,
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: AppSpace.sm),
        ChoiceChips(
          options: const [S.sortOldest, S.sortLargest, S.all],
          selected: _sort,
          onSelected: (value) => setState(() => _sort = value),
        ),
        const SizedBox(height: AppSpace.sm),
        if (shown.isEmpty)
          const EmptyState(S.noCustomerFound)
        else
          AppCard.rows(
            rows: [for (final customer in shown) _CustomerRow(customer)],
          ),
      ],
    );
  }

  void _addCustomer(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.xl + MediaQuery.viewInsetsOf(sheet).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(S.newCustomer, style: context.text.titleLarge),
            const SizedBox(height: AppSpace.lg),
            const LabeledField(label: S.customerName),
            const LabeledField(
              label: S.phoneOptional,
              keyboardType: TextInputType.phone,
            ),
            const LabeledField(label: S.customerNote, hint: S.customerNoteHint),
            const LabeledField(
              label: S.debtLimit,
              isMoney: true,
              hint: S.debtLimitHint,
            ),
            PrimaryButton(
              label: S.save,
              onPressed: () {
                Navigator.pop(sheet);
                showSaved(context, S.saved);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow(this.customer);

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final since = customer.debtSince;
    final paid = customer.lastPaymentAt;
    final isDeposit = customer.balance < 0;
    return InkWell(
      onTap: () => context.push(Routes.customer(customer.id)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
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
              color: customer.balance <= 0 ? context.colors.primary : null,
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
    );
  }
}
