import '../../../shared/ui.dart';
import '../../auth/domain/credentials.dart';
import '../data/staff_provider.dart';

class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  void _open(BuildContext context, {StaffMember? resetting}) =>
      showFormSheet<void>(
        context,
        title: resetting == null
            ? S.addStaff
            : '${S.resetPin} ${resetting.name}',
        child: _StaffForm(resetting),
      );

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    StaffMember person,
  ) async {
    if (person.isActive) {
      final sure = await confirm(
        context,
        title: '${S.deactivate} ${person.name}?',
        message: S.deactivateMessage,
        action: S.deactivate,
      );
      if (!sure) return;
    }
    try {
      await ref
          .read(staffRepositoryProvider)
          .setActive(person.id, isActive: !person.isActive);
      if (context.mounted) showMessage(context, S.saved);
    } on ApiException catch (error) {
      if (context.mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(staffProvider);
    void refresh() => ref.invalidate(staffProvider);
    return AppPage(
      title: S.staffTitle,
      isRefreshing: staff.isLoading && staff.hasValue,
      fab: FloatingActionButton.extended(
        onPressed: () => _open(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text(S.addStaff),
      ),
      children: [
        AsyncView(
          value: staff,
          onRetry: refresh,
          builder: (people) => AppCard.rows(
            rows: [
              for (final person in people)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: context.colors.primaryContainer,
                    foregroundColor: context.colors.primary,
                    child: Text(person.name.characters.first.toUpperCase()),
                  ),
                  title: Text(person.name, style: context.text.titleMedium),
                  subtitle: Muted(
                    [
                      person.isOwner ? S.owner : S.staffMember,
                      person.phone,
                      if (!person.isActive) S.inactive,
                    ].join(' · '),
                  ),
                  trailing: person.isOwner
                      ? null
                      : PopupMenuButton<void>(
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              onTap: () => _open(context, resetting: person),
                              child: const Text(S.resetPin),
                            ),
                            PopupMenuItem(
                              onTap: () => _toggle(context, ref, person),
                              child: Text(
                                person.isActive ? S.deactivate : S.activate,
                              ),
                            ),
                          ],
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Penjaga baru, atau PIN sementara baru untuk yang lupa.
class _StaffForm extends ConsumerStatefulWidget {
  const _StaffForm(this.resetting);

  final StaffMember? resetting;

  @override
  ConsumerState<_StaffForm> createState() => _StaffFormState();
}

class _StaffFormState extends ConsumerState<_StaffForm> {
  String _name = '';
  late String _phone = widget.resetting?.phone ?? '';
  String _pin = '';
  Map<String, String> _errors = const {};
  bool _isBusy = false;

  bool get _isNew => widget.resetting == null;

  Future<void> _save() async {
    final name = _name.trim();
    final phone = normalizePhone(_phone);
    setState(
      () => _errors = {
        if (_isNew && name.length < 2) 'name': S.errStaffName,
        if (_isNew && phone == null) 'phone': S.errPhone,
        if (!isPin(_pin))
          'pin': S.errPinLength
        else if (isWeakPin(_pin, phone ?? ''))
          'pin': S.errPinWeak,
      },
    );
    if (_errors.isNotEmpty) return;
    setState(() => _isBusy = true);
    final repository = ref.read(staffRepositoryProvider);
    try {
      if (widget.resetting case final person?) {
        await repository.resetPin(person.id, _pin);
      } else {
        await repository.add(name: name, phone: phone!, pin: _pin);
      }
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, S.temporaryPinSaved);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _errors = switch (error.code) {
          'PHONE_TAKEN' => {'phone': S.staffPhoneTaken},
          _ when error.fields.isNotEmpty => error.fields,
          _ => {'pin': errorText(error)},
        },
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_isNew) ...[
        LabeledField(
          label: S.staffName,
          maxLength: 80,
          errorText: _errors['name'],
          onChanged: (value) => _name = value,
        ),
        LabeledField(
          label: S.phone,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
          errorText: _errors['phone'],
          onChanged: (value) => _phone = value,
        ),
      ],
      LabeledField(
        label: S.temporaryPin,
        isPin: true,
        errorText: _errors['pin'],
        onChanged: (value) => _pin = value,
      ),
      const Muted(S.temporaryPinHint),
      const SizedBox(height: AppSpace.lg),
      PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
    ],
  );
}
