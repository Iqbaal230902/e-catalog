import '../../../shared/ui.dart';

/// Gambar warung di atas, isi di dalam kartu yang menumpang di bawahnya.
/// Semuanya ikut bergulir, supaya kolom isian tidak tertutup keyboard.
class AuthScene extends StatelessWidget {
  const AuthScene({required this.children, super.key});

  final List<Widget> children;

  static const _aspect = 1080 / 900;

  /// Bagian bawah gambar yang tertutup kartu.
  static const _overlap = 28.0;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // Di layar pendek gambarnya mengalah, supaya tombol tetap terlihat.
    final height = (screen.width / _aspect).clamp(0.0, screen.height * 0.45);
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: height - _overlap,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: height,
                    maxHeight: height,
                    child: Image.asset(
                      'assets/images/warung.webp',
                      width: screen.width,
                      height: height,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.sheet),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (context.canPop())
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Material(
                  color: context.colors.surface,
                  shape: const CircleBorder(),
                  child: const BackButton(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
