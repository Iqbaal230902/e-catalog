import '../../../shared/ui.dart';
import 'auth_scene.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AuthScene(
    showsSky: true,
    children: [
      const SizedBox(height: AppSpace.sm),
      Text(
        S.welcome,
        textAlign: TextAlign.center,
        style: context.text.displaySmall,
      ),
      const SizedBox(height: AppSpace.sm),
      const Muted(S.welcomeTagline, textAlign: TextAlign.center),
      const SizedBox(height: AppSpace.xl),
      PrimaryButton(
        label: S.registerWarung,
        onPressed: () => context.push(Routes.register),
      ),
      const SizedBox(height: AppSpace.md),
      OutlinedButton(
        onPressed: () => context.push(Routes.login),
        child: const Text(S.login),
      ),
    ],
  );
}
