import '../../../shared/ui.dart';
import '../../auth/domain/credentials.dart';
import '../data/suppliers_provider.dart';

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  void _open(BuildContext context, [Supplier? supplier]) => showFormSheet<void>(
    context,
    title: supplier == null ? S.newSupplier : S.editSupplier,
    child: _SupplierForm(supplier),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppliers = ref.watch(suppliersProvider);
    return AppPage(
      title: S.suppliersTitle,
      isRefreshing: suppliers.value?.isRefreshing ?? false,
      fab: FloatingActionButton.extended(
        onPressed: () => _open(context),
        icon: const Icon(Icons.add),
        label: const Text(S.suppliersTitle),
      ),
      children: [
        LoadedView(
          value: suppliers,
          onRetry: () => ref.invalidate(suppliersProvider),
          builder: (items) => items.isEmpty
              ? const EmptyState(S.noSuppliers)
              : AppCard.rows(
                  rows: [
                    for (final supplier in items)
                      ListTile(
                        title: Text(supplier.name),
                        subtitle: Muted(
                          [
                            if (supplier.isArchived) S.archived,
                            ?supplier.phone,
                            ?supplier.note,
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: () => _open(context, supplier),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SupplierForm extends ConsumerStatefulWidget {
  const _SupplierForm(this.supplier);

  final Supplier? supplier;

  @override
  ConsumerState<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends ConsumerState<_SupplierForm> {
  late String _name = widget.supplier?.name ?? '';
  late String _phone = widget.supplier?.phone ?? '';
  late String _note = widget.supplier?.note ?? '';
  Map<String, String> _errors = const {};
  bool _isBusy = false;

  Future<void> _send(Map<String, dynamic> changes) async {
    setState(() => _isBusy = true);
    try {
      await ref.read(saveSupplierProvider)(widget.supplier?.id, changes);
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

  Future<void> _save() async {
    final phone = _phone.trim().isEmpty ? null : normalizePhone(_phone);
    setState(
      () => _errors = {
        if (_name.trim().length < 2) 'name': S.errSupplierName,
        if (_phone.trim().isNotEmpty && phone == null) 'phone': S.errPhone,
      },
    );
    if (_errors.isNotEmpty) return;
    await _send({
      'name': _name.trim(),
      'phone': phone,
      'note': _note.trim().isEmpty ? null : _note.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final supplier = widget.supplier;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: S.supplierName,
          hint: S.supplierHint,
          maxLength: 100,
          initialValue: _name,
          errorText: _errors['name'],
          onChanged: (value) => _name = value,
        ),
        LabeledField(
          label: S.phoneOptional,
          keyboardType: TextInputType.phone,
          initialValue: _phone,
          errorText: _errors['phone'],
          onChanged: (value) => _phone = value,
        ),
        LabeledField(
          label: S.noteOptional,
          maxLength: 255,
          initialValue: _note,
          errorText: _errors['note'],
          onChanged: (value) => _note = value,
        ),
        PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
        if (supplier != null)
          TextButton(
            onPressed: _isBusy
                ? null
                : () => _send({'archived': !supplier.isArchived}),
            child: Text(supplier.isArchived ? S.restore : S.archive),
          ),
      ],
    );
  }
}
