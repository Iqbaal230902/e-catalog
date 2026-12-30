import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../auth/domain/credentials.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';

/// Menambah pelanggan bisa tanpa sinyal, mengubahnya tidak.
Future<void> showCustomerForm(BuildContext context, {Customer? customer}) =>
    showFormSheet<void>(
      context,
      title: customer == null ? S.newCustomer : S.editData,
      child: _CustomerForm(customer),
    );

class _CustomerForm extends ConsumerStatefulWidget {
  const _CustomerForm(this.customer);

  final Customer? customer;

  @override
  ConsumerState<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends ConsumerState<_CustomerForm> {
  late String _name = widget.customer?.name ?? '';
  late String _phone = widget.customer?.phone ?? '';
  late String _note = widget.customer?.note ?? '';
  late int? _limit = widget.customer?.limit;
  Map<String, String> _errors = const {};
  bool _isBusy = false;

  Future<void> _save() async {
    final name = _name.trim();
    final note = _note.trim();
    final phone = _phone.trim().isEmpty ? null : normalizePhone(_phone);
    setState(
      () => _errors = {
        if (name.length < 2) 'name': S.errCustomerName,
        if (_phone.trim().isNotEmpty && phone == null) 'phone': S.errPhone,
      },
    );
    if (_errors.isNotEmpty) return;
    setState(() => _isBusy = true);
    final customer = widget.customer;
    try {
      if (customer == null) {
        final saved = await saveRecord(
          context,
          ref,
          customerEntry(
            name: name,
            phone: phone,
            note: note.isEmpty ? null : note,
            limit: _limit,
          ),
          message: S.savedCustomer(name),
          canUndo: false,
        );
        if (saved == null) return;
      } else {
        await ref.read(customersRepositoryProvider).update(customer.id, {
          'name': name,
          'phone': phone,
          'note': note.isEmpty ? null : note,
          'debtLimit': _limit,
        });
      }
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _errors = error.fields.isEmpty
              ? {'name': errorText(error)}
              : error.fields,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final similar = widget.customer != null
        ? const <Customer>[]
        : [
            for (final c in ref.watch(customersProvider))
              if (isSimilarName(c.name, _name)) c,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: S.customerName,
          maxLength: 80,
          initialValue: _name,
          errorText: _errors['name'],
          onChanged: (value) => setState(() => _name = value),
        ),
        LabeledField(
          label: S.phoneOptional,
          keyboardType: TextInputType.phone,
          initialValue: _phone,
          errorText: _errors['phone'],
          onChanged: (value) => _phone = value,
        ),
        LabeledField(
          label: S.customerNote,
          hint: S.customerNoteHint,
          maxLength: 255,
          initialValue: _note,
          errorText: _errors['note'],
          onChanged: (value) => _note = value,
        ),
        if (ref.watch(isOwnerProvider))
          LabeledField(
            label: S.debtLimit,
            isMoney: true,
            hint: S.debtLimitHint,
            initialValue: _limit == null ? null : formatNumber(_limit!),
            errorText: _errors['debtLimit'],
            onChanged: (value) => _limit = parseRupiah(value),
          ),
        if (similar.isNotEmpty) ...[
          Notice(
            text: S.similarExists(
              similar
                  .map((c) => [c.name, ?c.note].join(' · '))
                  .take(3)
                  .join(', '),
            ),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
      ],
    );
  }
}

/// Utang lama dari buku tulis, atau utang yang dihapus.
Future<void> showAdjustForm(
  BuildContext context,
  Customer customer, {
  required bool isWriteOff,
}) => showFormSheet<void>(
  context,
  title: isWriteOff ? S.writeOff : S.addOldDebt,
  child: _AdjustForm(customer: customer, isWriteOff: isWriteOff),
);

class _AdjustForm extends ConsumerStatefulWidget {
  const _AdjustForm({required this.customer, required this.isWriteOff});

  final Customer customer;
  final bool isWriteOff;

  @override
  ConsumerState<_AdjustForm> createState() => _AdjustFormState();
}

class _AdjustFormState extends ConsumerState<_AdjustForm> {
  late int? _amount = widget.isWriteOff ? widget.customer.balance : null;
  String _note = '';
  String _ref = newRef();
  DateTime _at = recordTime();
  bool _isBusy = false;
  bool _showErrors = false;
  String? _error;

  /// Isi yang berbeda adalah catatan yang berbeda.
  void _changed(VoidCallback change) => setState(() {
    change();
    _ref = newRef();
    _at = recordTime();
  });

  bool get _isNoteMissing => widget.isWriteOff && _note.trim().isEmpty;

  Future<void> _save() async {
    setState(() {
      _showErrors = true;
      _error = null;
    });
    final amount = _amount ?? 0;
    if (amount <= 0 || _isNoteMissing) return;
    if (widget.isWriteOff) {
      final sure = await confirm(
        context,
        title: S.writeOff,
        message: S.writeOffConfirm(formatRupiah(amount)),
        action: S.writeOff,
      );
      if (!sure) return;
    }
    setState(() => _isBusy = true);
    try {
      await ref
          .read(customersRepositoryProvider)
          .adjust(
            widget.customer.id,
            clientRef: _ref,
            at: _at,
            isWriteOff: widget.isWriteOff,
            amount: amount,
            note: _note.trim().isEmpty ? null : _note.trim(),
          );
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LabeledField(
        label: S.debtAmount,
        isMoney: true,
        initialValue: _amount == null ? null : formatNumber(_amount!),
        errorText: _showErrors && (_amount ?? 0) <= 0
            ? S.errDebtAmount
            : _error,
        onChanged: (value) => _changed(() => _amount = parseRupiah(value)),
      ),
      LabeledField(
        label: widget.isWriteOff ? S.writeOffReason : S.noteOptional,
        maxLength: 255,
        errorText: _showErrors && _isNoteMissing ? S.errWriteOffReason : null,
        onChanged: (value) => _changed(() => _note = value),
      ),
      PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
    ],
  );
}
