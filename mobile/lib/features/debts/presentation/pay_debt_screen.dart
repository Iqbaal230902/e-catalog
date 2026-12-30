import '../../../shared/ui.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';

class PayDebtArgs {
  const PayDebtArgs({this.fixing});

  /// Pembayaran yang ditolak server dan sedang diperbaiki.
  final OutboxEntry? fixing;
}

class PayDebtScreen extends ConsumerStatefulWidget {
  const PayDebtScreen({
    required this.id,
    this.args = const PayDebtArgs(),
    super.key,
  });

  final String id;
  final PayDebtArgs args;

  @override
  ConsumerState<PayDebtScreen> createState() => _PayDebtScreenState();
}

class _PayDebtScreenState extends ConsumerState<PayDebtScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.args.fixing?.amount) {
      final amount? => formatNumber(amount),
      null => '',
    },
  );
  bool _isBusy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _fill(int value) => setState(() => _amount.text = formatNumber(value));

  Future<void> _save(Customer customer, int amount) async {
    final fixing = widget.args.fixing;
    final at = fixing?.errorCode == 'OCCURRED_AT_TOO_OLD' ? null : fixing?.at;
    // Saldo di HP sudah menunjukkan kelebihan bayar, jadi ditanyakan dulu.
    var entry = paymentEntry(customer, amount, at: at);
    if (amount > customer.balance) {
      final next = await _askOverpay(entry, customer, customer.balance, at);
      if (next == null || !mounted) return;
      entry = next;
    }
    setState(() => _isBusy = true);
    final saved = await saveRecord(
      context,
      ref,
      entry,
      message: S.savedPayment(customer.name),
      resolve: {
        'AMOUNT_EXCEEDS_DEBT': (error) => _askOverpay(
          entry,
          customer,
          error.details['debtBalance'] as int,
          at,
        ),
      },
    );
    if (saved != null && fixing != null) {
      await ref.read(recordServiceProvider).discard(fixing.id);
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved != null) context.pop();
  }

  /// "Lunasi pas" atau "Simpan sebagai titipan".
  Future<OutboxEntry?> _askOverpay(
    OutboxEntry entry,
    Customer customer,
    int balance,
    DateTime? at,
  ) async {
    final canSettle = balance > 0;
    final extra = formatRupiah(entry.amount - (canSettle ? balance : 0));
    final chosen = await showFormSheet<OutboxEntry>(
      context,
      title: S.overpaid(extra),
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.sm,
          children: [
            if (canSettle)
              PrimaryButton(
                label: S.settleExactly(formatRupiah(balance)),
                onPressed: () => Navigator.pop(
                  sheet,
                  paymentEntry(customer, balance, at: at),
                ),
              ),
            OutlinedButton(
              onPressed: () =>
                  Navigator.pop(sheet, entry.allowing('allowOverpay')),
              child: const Text(S.keepAsDeposit),
            ),
          ],
        ),
      ),
    );
    return chosen;
  }

  @override
  Widget build(BuildContext context) {
    final customer = ref.watch(customerProvider(widget.id));
    if (customer == null) {
      return const AppPage(
        title: '',
        children: [EmptyState(S.noCustomerFound)],
      );
    }
    final paid = parseRupiah(_amount.text) ?? 0;
    final left = customer.balance - paid;
    return AppPage(
      title: S.recordDebtPayment,
      bottom: PrimaryButton(
        label: S.save,
        isBusy: _isBusy,
        onPressed: paid <= 0 ? null : () => _save(customer, paid),
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(customer.name, style: context.text.titleMedium),
              ValueRow(
                label: S.debtLeft,
                value: formatRupiah(customer.balance),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        LabeledField(
          label: S.payAmount,
          controller: _amount,
          isMoney: true,
          onChanged: (_) => setState(() {}),
        ),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          children: [
            if (customer.balance > 0)
              ActionChip(
                label: Text(S.payAll(formatRupiah(customer.balance))),
                onPressed: () => _fill(customer.balance),
              ),
            for (final value in const [20000, 50000, 100000])
              ActionChip(
                label: Text(formatNumber(value)),
                onPressed: () => _fill(value),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        if (paid > 0 && left >= 0)
          ValueRow(label: S.left, value: formatRupiah(left), isStrong: true),
        if (paid > 0 && left < 0)
          Notice(
            text: S.overpaid(formatRupiah(customer.balance > 0 ? -left : paid)),
          ),
      ],
    );
  }
}
