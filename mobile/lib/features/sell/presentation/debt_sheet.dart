import '../../../shared/ui.dart';
import '../../debts/data/customers_provider.dart';
import '../../debts/domain/customer.dart';

/// Siapa yang kasbon dan berapa yang dibayar sekarang.
class DebtChoice {
  const DebtChoice({
    required this.customer,
    required this.paid,
    required this.allowOverLimit,
    this.newCustomer,
  });

  final Customer customer;
  final int paid;

  /// Sudah memilih "Tetap kasbon" di lembar ini.
  final bool allowOverLimit;

  /// Terisi jika pelanggannya baru dibuat di lembar ini.
  final OutboxEntry? newCustomer;
}

Future<DebtChoice?> showDebtSheet(BuildContext context, int total) =>
    showModalBottomSheet<DebtChoice>(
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
  /// Cukup untuk dipilih sekali ketuk tanpa menggulir jauh.
  static const _maxShown = 12;

  String _query = '';
  int _paid = 0;
  Customer? _customer;
  OutboxEntry? _newCustomer;

  void _choose(Customer customer, [OutboxEntry? created]) => setState(() {
    _customer = customer;
    _newCustomer = created;
  });

  void _create() {
    final entry = customerEntry(name: _query);
    _choose(Customer(id: entry.id, name: _query), entry);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(customersProvider);
    final query = _query.toLowerCase();
    // Yang sedang berutang dan paling baru bertransaksi lebih dulu.
    final found = [
      for (final c in all)
        if (c.name.toLowerCase().contains(query)) c,
    ]..sort((a, b) => b.balance.compareTo(a.balance));
    final similar = [
      for (final c in all)
        if (query.length >= 3 &&
            !found.contains(c) &&
            isSimilarName(c.name, _query))
          c,
    ];
    final isExact = found.any((c) => c.name.toLowerCase() == query);
    final customer = _customer;
    final tooMuch = _paid > widget.total;
    final after = (customer?.balance ?? 0) + widget.total - _paid;
    final limit = customer?.limit;
    final isOver = limit != null && after > limit && _paid < widget.total;

    Widget chip(Customer c, String label) => ChoiceChip(
      label: Text(label),
      selected: c.id == customer?.id,
      onSelected: (_) => _choose(c),
    );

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
          if (found.isNotEmpty) const SectionTitle(S.oftenInDebt),
          if (found.isEmpty) const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              for (final c in found.take(_maxShown)) chip(c, c.name),
              for (final c in similar)
                chip(c, S.didYouMean([c.name, ?c.note].join(' · '))),
              if (_query.length >= 2 && !isExact)
                ActionChip(
                  avatar: const Icon(Icons.person_add_alt),
                  label: Text(S.addNamed(_query)),
                  onPressed: _create,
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
            if (isOver) ...[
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
            label: isOver ? S.owesAnyway : S.saveDebt,
            onPressed: customer == null || tooMuch
                ? null
                : () => Navigator.pop(
                    context,
                    DebtChoice(
                      customer: customer,
                      paid: _paid,
                      allowOverLimit: isOver,
                      newCustomer: _newCustomer,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
