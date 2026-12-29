import '../../../shared/ui.dart';
import '../../debts/data/customers_provider.dart';
import '../../debts/domain/customer.dart';

/// Mengembalikan pesan sukses, atau `null` jika dibatalkan.
Future<String?> showDebtSheet(BuildContext context, int total) =>
    showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _DebtSheet(total),
    );

class _DebtSheet extends ConsumerStatefulWidget {
  const _DebtSheet(this.total);

  final int total;

  @override
  ConsumerState<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends ConsumerState<_DebtSheet> {
  String _query = '';
  int _paid = 0;
  Customer? _customer;

  @override
  Widget build(BuildContext context) {
    final customers = ref
        .watch(customersProvider)
        .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    final customer = _customer;
    final tooMuch = _paid > widget.total;
    final after = (customer?.balance ?? 0) + widget.total - _paid;
    final limit = customer?.limit;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(S.debtsTitle, style: context.text.titleLarge),
              ),
              Text(formatRupiah(widget.total), style: context.text.titleLarge),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          SearchField(
            hint: S.searchOrTypeName,
            onChanged: (value) => setState(() => _query = value.trim()),
          ),
          const SectionTitle(S.oftenInDebt),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              for (final c in customers)
                ChoiceChip(
                  label: Text(c.name),
                  selected: c.id == customer?.id,
                  onSelected: (_) => setState(() => _customer = c),
                ),
              if (customers.isEmpty)
                ActionChip(
                  avatar: const Icon(Icons.person_add_alt),
                  label: Text(S.addNamed(_query)),
                  onPressed: () => setState(
                    () => _customer = Customer(
                      id: 'baru',
                      name: _query,
                      balance: 0,
                      lines: const [],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          if (customer == null)
            const Muted(S.chooseDebtor)
          else ...[
            Text(
              [customer.name, ?customer.note].join(' · '),
              style: context.text.titleMedium,
            ),
            ValueRow(label: S.debtNow, value: formatRupiah(customer.balance)),
            const SizedBox(height: AppSpace.sm),
            LabeledField(
              label: S.paidNow,
              isMoney: true,
              hint: '0',
              errorText: tooMuch ? S.paidTooMuch : null,
              onChanged: (value) =>
                  setState(() => _paid = parseRupiah(value) ?? 0),
            ),
            ValueRow(
              label: S.becomes,
              value: formatRupiah(after),
              isStrong: true,
            ),
            if (limit != null && after > limit) ...[
              const SizedBox(height: AppSpace.sm),
              Notice(
                text: S.overLimit(
                  customer.name,
                  formatRupiah(after),
                  formatRupiah(limit),
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpace.lg),
          PrimaryButton(
            label: S.saveDebt,
            onPressed: customer == null || tooMuch
                ? null
                : () => Navigator.pop(
                    context,
                    S.savedDebt(
                      formatRupiah(widget.total - _paid),
                      customer.name,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
