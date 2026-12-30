import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_dimens.dart';
import '../theme/theme_context.dart';

typedef _Tab = ({IconData icon, IconData selected, String label});

/// Navigasi bawah yang melayang, dengan tombol Catat menonjol di lekukan tengah.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    required this.current,
    required this.onTab,
    required this.onRecord,
    super.key,
  });

  final int current;
  final ValueChanged<int> onTab;
  final VoidCallback onRecord;

  static const _barHeight = 68.0;
  static const _buttonSize = 60.0;

  /// Bagian tombol yang keluar dari atas bilah.
  static const _rise = 24.0;

  static const List<_Tab> _tabs = [
    (icon: Icons.home_outlined, selected: Icons.home, label: S.navHome),
    (
      icon: Icons.inventory_2_outlined,
      selected: Icons.inventory_2,
      label: S.navProducts,
    ),
    (
      icon: Icons.receipt_long_outlined,
      selected: Icons.receipt_long,
      label: S.navHistory,
    ),
    (icon: Icons.menu, selected: Icons.menu, label: S.navMore),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = [
      for (final (i, tab) in _tabs.indexed)
        Expanded(
          child: _TabButton(
            tab: tab,
            isSelected: i == current,
            onTap: () => onTab(i),
          ),
        ),
    ];
    final bar = SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        // Lima label tidak muat di 360 dp kalau ikut membesar penuh.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: SizedBox(
            height: _barHeight + _rise,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned.fill(
                  top: _rise,
                  child: CustomPaint(
                    painter: _BarPainter(
                      color: context.colors.surface,
                      shadow: context.colors.shadow,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.sm,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...tabs.take(2),
                            const SizedBox(width: _buttonSize + AppSpace.xs),
                            ...tabs.skip(2),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _RecordButton(onTap: onRecord),
              ],
            ),
          ),
        ),
      ),
    );
    final background = Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        // Isi layar memudar di belakang bilah, dan tetap bisa disentuh.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.2, 0.7],
                  colors: [background.withValues(alpha: 0), background],
                ),
              ),
            ),
          ),
        ),
        // Selebar layar, bukan selebar tombol tengah.
        SizedBox(width: double.infinity, child: bar),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.isSelected,
    required this.onTap,
  });

  final _Tab tab;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.colors.primary
        : context.colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSelected ? tab.selected : tab.icon, color: color),
            _Label(tab.label, color, isBold: isSelected),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.color, {this.isBold = false});

  final String text;
  final Color color;
  final bool isBold;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: context.text.labelMedium?.copyWith(
        color: color,
        fontWeight: isBold ? FontWeight.w600 : null,
      ),
    ),
  );
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: AppNavBar._buttonSize + AppSpace.xs,
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: context.status.hero,
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.primary.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: SizedBox.square(
                      dimension: AppNavBar._buttonSize,
                      child: Icon(
                        Icons.add,
                        size: 32,
                        color: context.colors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: _Label(
                    S.navRecord,
                    context.colors.primary,
                    isBold: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Bilah membulat yang tepi atasnya turun mengikuti tombol tengah.
class _BarPainter extends CustomPainter {
  const _BarPainter({required this.color, required this.shadow});

  final Color color;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(AppRadius.sheet + AppSpace.xs);
    const dip = 24.0;
    final center = size.width / 2;
    final path = Path()
      ..moveTo(radius.x, 0)
      ..lineTo(center - 74, 0)
      ..cubicTo(center - 46, 0, center - 46, dip, center - 22, dip)
      ..lineTo(center + 22, dip)
      ..cubicTo(center + 46, dip, center + 46, 0, center + 74, 0)
      ..lineTo(size.width - radius.x, 0)
      ..arcToPoint(Offset(size.width, radius.y), radius: radius)
      ..lineTo(size.width, size.height - radius.y)
      ..arcToPoint(Offset(size.width - radius.x, size.height), radius: radius)
      ..lineTo(radius.x, size.height)
      ..arcToPoint(Offset(0, size.height - radius.y), radius: radius)
      ..lineTo(0, radius.y)
      ..arcToPoint(Offset(radius.x, 0), radius: radius)
      ..close();
    canvas
      ..drawShadow(path, shadow.withValues(alpha: 0.5), 6, false)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.color != color || old.shadow != shadow;
}
