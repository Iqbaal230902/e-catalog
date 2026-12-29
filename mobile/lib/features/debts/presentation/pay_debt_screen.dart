import '../../../shared/ui.dart';
import '../data/customers_provider.dart';

class PayDebtScreen extends ConsumerStatefulWidget {
  const PayDebtScreen({required this.id, super.key});

  final String id;

  @override
  ConsumerState<PayDebtScreen> createState() => _PayDebtScreenState();
}

class _PayDebtScreenState extends ConsumerState<PayDebtScreen> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _fill(int value) => setState(() => _amount.text = formatNumber(value));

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
      isSample: true,
      title: S.recordDebtPayment,
      bottom: PrimaryButton(
        label: S.save,
        onPressed: paid <= 0
            ? null
            : () {
                showSaved(context, S.savedAmount(formatRupiah(paid)));
                context.pop();
              },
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
        if (paid > 0 && left < 0) Notice(text: S.overpaid(formatRupiah(-left))),
      ],
    );
  }
}
