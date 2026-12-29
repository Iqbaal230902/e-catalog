import '../../../shared/ui.dart';

/// Bingkai pemindai. Kamera sungguhan (mobile_scanner) menyusul bersama F02.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: S.scanBarcode,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.onSurface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Center(
              child: FractionallySizedBox(
                widthFactor: 0.75,
                heightFactor: 0.4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.colors.surface, width: 3),
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.qr_code_scanner,
                      size: 48,
                      color: context.colors.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        const Muted(S.scanHint, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.lg),
        const LabeledField(label: S.typeBarcode),
      ],
    );
  }
}
