import '../../../shared/ui.dart';

/// Pemandangan warung satu layar penuh, dengan isi di dalam kartu yang
/// mengambang di bagian bawah. Kartu bergulir di atas latar yang diam, supaya
/// kolom isian tidak tertutup keyboard.
class AuthScene extends StatelessWidget {
  const AuthScene({required this.children, this.showsSky = false, super.key});

  final List<Widget> children;

  /// `true` untuk kartu pendek: langit dan pohonnya ikut terlihat.
  final bool showsSky;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Stack(
      children: [
        // Di luar Scaffold, jadi ukurannya tetap saat keyboard terbuka.
        Positioned.fill(child: _Scenery(showsSky: showsSky)),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Papan nama warung selalu terlihat saat layar dibuka.
                          SizedBox(height: screen.height * 0.26),
                          _Card(children: children),
                        ],
                      ),
                    ),
                  ),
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
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpace.lg),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Material(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

/// Gambarnya dipotong tiga: warung menempel di atas, daun menempel di bawah,
/// dan jalan di antaranya mulur mengikuti tinggi layar.
class _Scenery extends StatelessWidget {
  const _Scenery({required this.showsSky});

  final bool showsSky;

  static const _width = 852;
  static const _topHeight = 1560;

  /// Bagian langit yang dilewati supaya warungnya tidak tertutup kartu.
  static const _skippedSky = 640;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = size.width / _width;
    final offset = showsSky ? 0.0 : _skippedSky * scale;
    Widget image(String name, {BoxFit fit = BoxFit.fitWidth}) => Image.asset(
      'assets/images/$name.webp',
      width: size.width,
      fit: fit,
      excludeFromSemantics: true,
    );
    return ClipRect(
      child: Stack(
        children: [
          Positioned(
            top: _topHeight * scale - offset - 1,
            bottom: 0,
            left: 0,
            right: 0,
            child: image('latar_jalan', fit: BoxFit.fill),
          ),
          Positioned(bottom: 0, left: 0, right: 0, child: image('latar_bawah')),
          Positioned(
            top: -offset,
            left: 0,
            right: 0,
            child: image('latar_atas'),
          ),
        ],
      ),
    );
  }
}
