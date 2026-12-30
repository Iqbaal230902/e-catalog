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
                        const _Shelf(),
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

/// Rak berisi foto barang umum.
class _Shelf extends StatelessWidget {
  const _Shelf();

  static const _photos = [
    'tomat',
    'minyak-goreng',
    'telur',
    'bawang-putih',
    'kopi',
    'pisang',
  ];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.status.hero,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.md,
          alignment: WrapAlignment.center,
          children: [
            for (final photo in _photos)
              Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(AppSpace.sm),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Image.asset(
                  'assets/products/$photo.webp',
                  cacheWidth: 216,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
