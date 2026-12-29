import '../../../shared/ui.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: context.colors.primaryContainer,
                          foregroundColor: context.colors.primary,
                          child: const Icon(Icons.storefront, size: 48),
                        ),
                        const SizedBox(height: AppSpace.xl),
                        Text(S.appName, style: context.text.displaySmall),
                        const SizedBox(height: AppSpace.sm),
                        const Muted(
                          S.welcomeTagline,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
          ),
        ),
      ),
    );
  }
}
