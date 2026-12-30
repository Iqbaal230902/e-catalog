import '../../../core/network/api_client.dart';
import '../../../core/sync/reminders.dart';
import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../products/data/products_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _maxAlertDays = 90;

  late final Account? _account = ref.read(accountProvider);
  late String _name = _account?.warungName ?? '';
  late String _address = _account?.address ?? '';
  late bool _canPurchase = _account?.staffCanPurchase ?? false;
  late bool _canChangePrice = _account?.staffCanChangePrice ?? false;
  late bool _canGiveCredit = _account?.staffCanGiveCredit ?? false;
  late int _alertDays = _account?.expiryAlertDays ?? 7;
  ReminderTime? _reminder = Reminders.defaultTime;
  Map<String, String> _errors = const {};
  bool _isBusy = false;

  Reminders get _reminders => ref.read(remindersProvider);

  @override
  void initState() {
    super.initState();
    _reminders.readTime().then((time) {
      if (mounted) setState(() => _reminder = time);
    });
  }

  Future<void> _save() async {
    if (_name.trim().length < 2) {
      setState(() => _errors = {'name': S.errWarungName});
      return;
    }
    setState(() {
      _errors = const {};
      _isBusy = true;
    });
    try {
      await ref.read(apiClientProvider).patch('/warung', {
        'name': _name.trim(),
        'address': _address.trim().isEmpty ? null : _address.trim(),
        'staffCanPurchase': _canPurchase,
        'staffCanChangePrice': _canChangePrice,
        'staffCanGiveCredit': _canGiveCredit,
        'expiryAlertDays': _alertDays,
      });
      await ref.read(sessionProvider.notifier).reload();
      ref.read(serverVersionProvider.notifier).bump();
      if (mounted) showMessage(context, S.saved);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _errors = error.fields);
      showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Hanya berlaku di HP ini, jadi langsung disimpan tanpa tombol Simpan.
  Future<void> _setReminder(ReminderTime? time) async {
    setState(() => _reminder = time);
    await _reminders.writeTime(time);
    if (time != null) await _reminders.askPermission();
    if (!mounted) return;
    await _reminders.schedule(ref.read(productsProvider));
  }

  Future<void> _pickTime() async {
    final now = _reminder ?? Reminders.defaultTime;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: now.hour, minute: now.minute),
    );
    if (time != null) {
      await _setReminder((hour: time.hour, minute: time.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminder = _reminder;
    return AppPage(
      title: S.settingsTitle,
      bottom: PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _save),
      children: [
        LabeledField(
          label: S.warungName,
          maxLength: 100,
          initialValue: _name,
          errorText: _errors['name'],
          onChanged: (value) => _name = value,
        ),
        LabeledField(
          label: S.address,
          maxLength: 255,
          initialValue: _address,
          errorText: _errors['address'],
          onChanged: (value) => _address = value,
        ),
        const SectionTitle(S.staffPermissions),
        AppCard.rows(
          rows: [
            SwitchListTile(
              title: const Text(S.staffCanPurchase),
              value: _canPurchase,
              onChanged: (on) => setState(() => _canPurchase = on),
            ),
            SwitchListTile(
              title: const Text(S.staffCanChangePrice),
              value: _canChangePrice,
              onChanged: (on) => setState(() => _canChangePrice = on),
            ),
            SwitchListTile(
              title: const Text(S.staffCanGiveCredit),
              value: _canGiveCredit,
              onChanged: (on) => setState(() => _canGiveCredit = on),
            ),
          ],
        ),
        const SectionTitle(S.alerts),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(S.expiryAlert),
              const SizedBox(height: AppSpace.sm),
              QtyStepper(
                value: S.days(_alertDays),
                onMinus: _alertDays > 1
                    ? () => setState(() => _alertDays--)
                    : null,
                onPlus: _alertDays < _maxAlertDays
                    ? () => setState(() => _alertDays++)
                    : null,
              ),
            ],
          ),
        ),
        const SectionTitle(S.onThisPhone),
        AppCard.rows(
          rows: [
            SwitchListTile(
              title: const Text(S.dawnReminder),
              subtitle: const Muted(S.dawnReminderHint),
              value: reminder != null,
              onChanged: (on) =>
                  _setReminder(on ? Reminders.defaultTime : null),
            ),
            if (reminder != null)
              ListTile(
                title: const Text(S.reminderClock),
                trailing: Text(
                  formatClock(
                    DateTime(2026, 1, 1, reminder.hour, reminder.minute),
                  ),
                  style: context.text.titleMedium,
                ),
                onTap: _pickTime,
              ),
          ],
        ),
      ],
    );
  }
}
