import '../../../shared/ui.dart';
import '../data/session.dart';
import '../domain/credentials.dart';
import 'auth_scene.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  int _step = 1;
  String _zone = guessTimezone();
  String _warungName = '';
  String _name = '';
  String _phone = '';
  String _pin = '';
  String _repeat = '';
  bool _isBusy = false;
  Map<String, String> _errors = const {};
  ApiException? _failure;

  Map<String, String> _checkFirst() => {
    if (_warungName.trim().length < 2) 'warungName': S.errWarungName,
    if (_name.trim().length < 2) 'name': S.errName,
  };

  Map<String, String> _checkSecond(String? phone) => {
    if (phone == null) 'phone': S.errPhone,
    if (!isPin(_pin))
      'pin': S.errPinLength
    else if (isWeakPin(_pin, phone ?? ''))
      'pin': S.errPinWeak,
    if (_repeat != _pin) 'repeat': S.errPinRepeat,
  };

  void _next() {
    final errors = _checkFirst();
    setState(() {
      _errors = errors;
      if (errors.isEmpty) _step = 2;
    });
  }

  Future<void> _submit() async {
    final phone = normalizePhone(_phone);
    final errors = _checkSecond(phone);
    setState(() {
      _errors = errors;
      _failure = null;
      _isBusy = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            warungName: _warungName.trim(),
            name: _name.trim(),
            phone: phone!,
            pin: _pin,
            timezone: timezones[_zone]!,
          );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errors = error.fields;
        _failure = error;
        if (_errors.containsKey('warungName') || _errors.containsKey('name')) {
          _step = 1;
        }
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFirst = _step == 1;
    final failure = _failure;
    return PopScope(
      canPop: isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isBusy) setState(() => _step = 1);
      },
      child: AuthScene(
        key: ValueKey(_step),
        children: [
          Text(
            S.registerWarung,
            textAlign: TextAlign.center,
            style: context.text.titleLarge,
          ),
          Muted(S.registerStep(_step), textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.sm),
          LinearProgressIndicator(value: _step / 2),
          const SizedBox(height: AppSpace.xl),
          if (failure != null) ...[
            Notice(text: errorText(failure), tone: Tone.danger),
            if (failure.code == 'PHONE_TAKEN')
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.pushReplacement(Routes.login),
                  child: const Text(S.login),
                ),
              ),
            const SizedBox(height: AppSpace.lg),
          ],
          if (isFirst) ...[
            LabeledField(
              label: S.warungName,
              hint: S.warungNameHint,
              maxLength: 100,
              initialValue: _warungName,
              errorText: _errors['warungName'],
              onChanged: (value) => _warungName = value,
            ),
            LabeledField(
              label: S.ownerName,
              maxLength: 80,
              initialValue: _name,
              errorText: _errors['name'],
              onChanged: (value) => _name = value,
            ),
            Text(S.timezone, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            ChoiceChips(
              options: timezones.keys.toList(),
              selected: _zone,
              wrap: true,
              onSelected: (zone) => setState(() => _zone = zone),
            ),
            const SizedBox(height: AppSpace.sm),
          ] else ...[
            LabeledField(
              label: S.phone,
              hint: S.phoneHint,
              keyboardType: TextInputType.phone,
              initialValue: _phone,
              errorText: _errors['phone'],
              onChanged: (value) => _phone = value,
            ),
            const Notice(text: S.checkPhone),
            const SizedBox(height: AppSpace.lg),
            LabeledField(
              label: S.createPin,
              isPin: true,
              initialValue: _pin,
              errorText: _errors['pin'],
              onChanged: (value) => _pin = value,
            ),
            LabeledField(
              label: S.repeatPin,
              isPin: true,
              initialValue: _repeat,
              errorText: _errors['repeat'],
              onChanged: (value) => _repeat = value,
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          PrimaryButton(
            label: isFirst ? S.next : S.finishRegister,
            isBusy: _isBusy,
            onPressed: isFirst ? _next : _submit,
          ),
        ],
      ),
    );
  }
}
