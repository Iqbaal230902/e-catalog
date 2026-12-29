import '../../../shared/ui.dart';
import '../data/session.dart';
import '../domain/credentials.dart';

class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key});

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends ConsumerState<ChangePinScreen> {
  String _current = '';
  String _new = '';
  String _repeat = '';
  bool _isBusy = false;
  Map<String, String> _errors = const {};
  ApiException? _failure;

  Future<void> _submit(Account account) async {
    final errors = {
      if (!isPin(_current)) 'currentPin': S.errPinLength,
      if (!isPin(_new))
        'newPin': S.errPinLength
      else if (_new == _current)
        'newPin': S.errPinSame
      else if (isWeakPin(_new, account.phone))
        'newPin': S.errPinWeak,
      if (_repeat != _new) 'repeat': S.errPinRepeat,
    };
    setState(() {
      _errors = errors;
      _failure = null;
      _isBusy = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;
    try {
      await ref
          .read(sessionProvider.notifier)
          .changePin(currentPin: _current, newPin: _new);
      if (!mounted) return;
      showMessage(context, S.saved);
      // PIN sementara: layar ini dibuka paksa, jadi tidak ada layar sebelumnya.
      context.canPop() ? context.pop() : context.go(Routes.home);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == 'INVALID_CREDENTIALS') {
          _errors = {'currentPin': S.wrongPin};
        } else {
          _errors = error.fields;
          _failure = error;
        }
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    final failure = _failure;
    final isForced = account?.mustChangePin ?? false;
    return AppPage(
      title: S.changePin,
      actions: [
        if (isForced)
          TextButton(
            onPressed: ref.read(sessionProvider.notifier).logout,
            child: const Text(S.logout),
          ),
      ],
      bottom: PrimaryButton(
        label: S.save,
        isBusy: _isBusy,
        onPressed: account == null ? null : () => _submit(account),
      ),
      children: [
        if (failure != null) ...[
          Notice(text: errorText(failure), tone: Tone.danger),
          const SizedBox(height: AppSpace.lg),
        ],
        LabeledField(
          label: S.currentPin,
          isPin: true,
          errorText: _errors['currentPin'],
          onChanged: (value) => _current = value,
        ),
        LabeledField(
          label: S.newPin,
          isPin: true,
          errorText: _errors['newPin'],
          onChanged: (value) => _new = value,
        ),
        LabeledField(
          label: S.repeatPin,
          isPin: true,
          errorText: _errors['repeat'],
          onChanged: (value) => _repeat = value,
        ),
        Notice(text: isForced ? S.mustChangePin : S.changePinNote),
      ],
    );
  }
}
