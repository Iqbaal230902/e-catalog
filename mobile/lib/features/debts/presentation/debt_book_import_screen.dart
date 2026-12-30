import '../../../shared/ui.dart';
import '../data/customers_provider.dart';

/// Pindahkan utang dari buku tulis: satu baris per orang, sekali simpan.
class DebtBookImportScreen extends ConsumerStatefulWidget {
  const DebtBookImportScreen({super.key});

  @override
  ConsumerState<DebtBookImportScreen> createState() =>
      _DebtBookImportScreenState();
}

/// Id dibuat sekali, supaya mencoba ulang tidak membuat pelanggan atau utang ganda.
class _Row {
  final OutboxEntry Function(String name) customer = _once();
  final String clientRef = newRef();
  final DateTime at = recordTime();
  String name = '';
  int? amount;
  String? error;

  bool get isEmpty => name.trim().isEmpty && amount == null;

  static OutboxEntry Function(String) _once() {
    OutboxEntry? made;
    return (name) =>
        made?.body['name'] == name ? made! : made = customerEntry(name: name);
  }
}

class _DebtBookImportScreenState extends ConsumerState<DebtBookImportScreen> {
  List<_Row> _rows = List.generate(3, (_) => _Row());
  bool _isBusy = false;

  Future<void> _save() async {
    final rows = _rows.where((row) => !row.isEmpty).toList();
    setState(() {
      for (final row in rows) {
        row.error = row.name.trim().length < 2
            ? S.errCustomerName
            : (row.amount ?? 0) <= 0
            ? S.errDebtAmount
            : null;
      }
    });
    if (rows.isEmpty || rows.any((row) => row.error != null)) return;
    setState(() => _isBusy = true);
    final repository = ref.read(customersRepositoryProvider);
    var saved = 0;
    for (final row in rows) {
      try {
        final customer = row.customer(row.name.trim());
        await repository.create(customer.body);
        await repository.adjust(
          customer.id,
          clientRef: row.clientRef,
          at: row.at,
          isWriteOff: false,
          amount: row.amount!,
        );
        saved++;
        _rows.remove(row);
      } on ApiException catch (error) {
        row.error = errorText(error);
      }
      if (!mounted) return;
      setState(() {});
    }
    setState(() {
      _isBusy = false;
      if (_rows.isEmpty) _rows = [_Row()];
    });
    showMessage(context, S.importedCustomers(saved));
    if (saved == rows.length) context.pop();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: S.importBook,
    bottom: PrimaryButton(
      label: S.save,
      isBusy: _isBusy,
      onPressed: _rows.every((row) => row.isEmpty) ? null : _save,
    ),
    children: [
      const Muted(S.importHint),
      const SizedBox(height: AppSpace.lg),
      for (final row in _rows)
        Row(
          key: ObjectKey(row),
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.md,
          children: [
            Expanded(
              child: LabeledField(
                label: S.customerName,
                maxLength: 80,
                errorText: row.error,
                onChanged: (value) => setState(() => row.name = value),
              ),
            ),
            Expanded(
              child: LabeledField(
                label: S.debtAmount,
                isMoney: true,
                onChanged: (value) =>
                    setState(() => row.amount = parseRupiah(value)),
              ),
            ),
          ],
        ),
      TextButton.icon(
        onPressed: _isBusy ? null : () => setState(() => _rows.add(_Row())),
        icon: const Icon(Icons.add),
        label: const Text(S.addRow),
      ),
    ],
  );
}
