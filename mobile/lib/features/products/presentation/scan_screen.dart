import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../shared/ui.dart';

/// Mengembalikan barcode yang terbaca atau diketik.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  String _typed = '';
  bool _isDone = false;

  /// Kamera bisa membaca barcode yang sama berkali-kali sebelum layar tertutup.
  void _finish(String code) {
    if (_isDone || code.isEmpty) return;
    _isDone = true;
    context.pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: S.scanBarcode,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: MobileScanner(
              onDetect: (capture) =>
                  _finish(capture.barcodes.firstOrNull?.rawValue?.trim() ?? ''),
              errorBuilder: (context, _) => ColoredBox(
                color: context.colors.outline,
                child: const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpace.lg),
                    child: Text(S.scanDenied, textAlign: TextAlign.center),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        const Muted(S.scanHint, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.lg),
        LabeledField(
          label: S.typeBarcode,
          maxLength: 32,
          onChanged: (value) => setState(() => _typed = value.trim()),
        ),
        PrimaryButton(
          label: S.use,
          onPressed: _typed.isEmpty ? null : () => _finish(_typed),
        ),
      ],
    );
  }
}
