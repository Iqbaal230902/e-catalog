import '../../../shared/ui.dart';
import '../../home/data/home_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final Map<String, bool> _switches = {
    S.staffCanPurchase: false,
    S.staffCanChangePrice: true,
    S.staffCanGiveCredit: true,
  };
  bool _reminder = true;
  int _alertDays = 7;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      isSample: true,
      title: S.settingsTitle,
      bottom: PrimaryButton(
        label: S.save,
        onPressed: () => showSaved(context, S.saved),
      ),
      children: [
        LabeledField(
          label: S.warungName,
          initialValue: ref.read(warungNameProvider),
        ),
        const LabeledField(label: S.address),
        const SectionTitle(S.staffPermissions),
        AppCard.rows(
          rows: [
            for (final MapEntry(key: label, :value) in _switches.entries)
              SwitchListTile(
                title: Text(label),
                value: value,
                onChanged: (on) => setState(() => _switches[label] = on),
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
                onPlus: () => setState(() => _alertDays++),
              ),
              const Divider(height: AppSpace.xl),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(S.dawnReminder),
                subtitle: const Muted(S.dawnReminderTime),
                value: _reminder,
                onChanged: (on) => setState(() => _reminder = on),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
