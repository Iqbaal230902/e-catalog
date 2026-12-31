import '../../../core/network/api_client.dart';
import '../../../core/sync/opening_hours.dart';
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
  ReminderSettings _phone = const ReminderSettings();

  /// Dianggap sudah diizinkan sampai diperiksa, supaya barisnya tidak berkedip.
  bool _isOnTime = true;
  Map<String, String> _errors = const {};
  bool _isBusy = false;

  Reminders get _reminders => ref.read(remindersProvider);

  @override
  void initState() {
    super.initState();
    _reminders.read().then((settings) {
      if (mounted) setState(() => _phone = settings);
    });
    _checkOnTime();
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
  Future<void> _setPhone(ReminderSettings settings, {bool asks = false}) async {
    setState(() => _phone = settings);
    await _reminders.write(settings);
    if (asks) await _reminders.askPermission();
    if (!mounted) return;
    await _reminders.schedule(
      ref.read(productsProvider),
      isOwner: ref.read(isOwnerProvider),
    );
  }

  Future<void> _checkOnTime() async {
    final isOnTime = await _reminders.isOnTime();
    if (mounted) setState(() => _isOnTime = isOnTime);
  }

  Future<void> _allowOnTime() async {
    await _reminders.askOnTime();
    await _checkOnTime();
    // Jadwal yang sudah ada ikut menjadi tepat waktu.
    if (_isOnTime) await _setPhone(_phone);
  }

  void _setHours(OpeningHours hours) {
    if (hours.isValid) {
      _setPhone(_phone.copyWith(hours: hours));
    } else {
      showMessage(context, hours.days.isEmpty ? S.errOpenDays : S.errHours);
    }
  }

  Future<ClockTime?> _pick(ClockTime now) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: now.hour, minute: now.minute),
    );
    if (time == null || !mounted) return null;
    return (hour: time.hour, minute: time.minute);
  }

  Widget _clockRow(
    String label,
    ClockTime time,
    ValueChanged<ClockTime> onPicked,
  ) => ListTile(
    title: Text(label),
    trailing: Text(_clock(time), style: context.text.titleMedium),
    onTap: () async {
      if (await _pick(time) case final picked?) onPicked(picked);
    },
  );

  static String _clock(ClockTime time) =>
      formatClock(DateTime(2026, 1, 1, time.hour, time.minute));

  @override
  Widget build(BuildContext context) {
    final ReminderSettings(:dawn, :hours) = _phone;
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
        const SectionTitle(S.openingHours),
        AppCard.rows(
          rows: [
            _clockRow(
              S.opensAt,
              hours.open,
              (time) => _setHours(hours.copyWith(open: time)),
            ),
            _clockRow(
              S.closesAt,
              hours.close,
              (time) => _setHours(hours.copyWith(close: time)),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.sm,
                children: [
                  const Text(S.openDays),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.xs,
                    children: [
                      for (final (i, name) in S.shortDays.indexed)
                        _DayChip(
                          name: name,
                          isOpen: hours.days.contains(i + 1),
                          onChanged: (isOpen) => _setHours(
                            hours.copyWith(
                              days: isOpen
                                  ? {...hours.days, i + 1}
                                  : hours.days.difference({i + 1}),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SectionTitle(S.notifications),
        AppCard.rows(
          rows: [
            SwitchListTile(
              title: const Text(S.attentionAlert),
              subtitle: const Muted(S.attentionHint),
              value: _phone.warnsAttention,
              onChanged: (on) =>
                  _setPhone(_phone.copyWith(warnsAttention: on), asks: on),
            ),
            SwitchListTile(
              title: const Text(S.closingSummary),
              subtitle: Muted(S.closingHint(_clock(hours.close))),
              value: _phone.sumsUpAtClose,
              onChanged: (on) =>
                  _setPhone(_phone.copyWith(sumsUpAtClose: on), asks: on),
            ),
            if (_phone.sumsUpAtClose && !_isOnTime)
              ListTile(
                title: const Text(S.allowOnTime),
                subtitle: const Muted(S.allowOnTimeHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: _allowOnTime,
              ),
            SwitchListTile(
              title: const Text(S.dawnReminder),
              subtitle: const Muted(S.dawnReminderHint),
              value: dawn != null,
              onChanged: (on) => _setPhone(
                _phone.copyWith(
                  dawn: () => on ? ReminderSettings.defaultDawn : null,
                ),
                asks: on,
              ),
            ),
            if (dawn != null)
              _clockRow(
                S.reminderClock,
                dawn,
                (time) => _setPhone(_phone.copyWith(dawn: () => time)),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        const Muted(S.onThisPhoneOnly),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.name,
    required this.isOpen,
    required this.onChanged,
  });

  final String name;
  final bool isOpen;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Text(name),
    labelStyle: isOpen ? ChipTheme.of(context).secondaryLabelStyle : null,
    showCheckmark: false,
    selected: isOpen,
    onSelected: onChanged,
  );
}
