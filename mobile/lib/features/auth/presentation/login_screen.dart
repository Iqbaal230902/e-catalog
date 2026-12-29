import '../../../shared/ui.dart';
import '../data/session.dart';
import '../domain/credentials.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  String _phone = '';
  String _pin = '';
  bool _isBusy = false;
  Map<String, String> _errors = const {};
  ApiException? _failure;

  Future<void> _submit() async {
    final phone = normalizePhone(_phone);
    final errors = {
      if (phone == null) 'phone': S.errPhone,
      if (!isPin(_pin)) 'pin': S.errPinLength,
    };
    setState(() {
      _errors = errors;
      _failure = null;
      _isBusy = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;
    try {
      // Berhasil: router membuka Beranda atau Ganti PIN.
      await ref.read(sessionProvider.notifier).login(phone: phone!, pin: _pin);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errors = error.fields;
        _failure = error;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure ?? ref.watch(sessionProvider).endedBy;
    return AppPage(
      title: S.login,
      bottom: PrimaryButton(
        label: S.login,
        isBusy: _isBusy,
        onPressed: _submit,
      ),
      children: [
        if (failure != null) ...[
          Notice(text: errorText(failure), tone: Tone.danger),
          const SizedBox(height: AppSpace.lg),
        ],
        LabeledField(
          label: S.phone,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
          errorText: _errors['phone'],
          onChanged: (value) => _phone = value,
        ),
        LabeledField(
          label: S.pin,
          isPin: true,
          errorText: _errors['pin'],
          onChanged: (value) => _pin = value,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text(S.forgotPin),
                content: const Text(S.forgotPinHelp),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(S.close),
                  ),
                ],
              ),
            ),
            child: const Text(S.forgotPin),
          ),
        ),
        // Dibuka langsung setelah sesi berakhir, jadi tidak ada tombol kembali.
        if (!context.canPop())
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push(Routes.register),
              child: const Text(S.registerWarung),
            ),
          ),
      ],
    );
  }
}
