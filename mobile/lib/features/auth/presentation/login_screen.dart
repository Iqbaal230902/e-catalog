import '../../../shared/ui.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: S.login,
      bottom: PrimaryButton(
        label: S.login,
        onPressed: () => context.go(Routes.home),
      ),
      children: [
        const LabeledField(
          label: S.phone,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
        ),
        const LabeledField(label: S.pin, isPin: true),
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
      ],
    );
  }
}
