import 'package:material_ui/material_ui.dart';

/// Token warna dari prd-frontend.md bagian 2.1. Widget fitur tidak memakai kelas ini
/// langsung: pakai `Theme.of(context).colorScheme` atau [StatusColors].
abstract final class AppColors {
  static const primary = Color(0xFF087A38);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFE3F5E9);
  static const background = Color(0xFFF6F9F7);
  static const surface = Color(0xFFFFFFFF);
  static const outline = Color(0xFFE3E9E5);
  static const field = Color(0xFFEDF2EF);
  static const text = Color(0xFF14201A);
  static const textMuted = Color(0xFF56625B);
  static const warning = Color(0xFF8A5200);
  static const warningBg = Color(0xFFFDEFD0);
  static const danger = Color(0xFFB3261E);
  static const dangerBg = Color(0xFFFBE4E1);
  static const info = Color(0xFF1D5FBF);
  static const infoBg = Color(0xFFE6F0FD);
  static const accent = Color(0xFF6B3FC4);
  static const accentBg = Color(0xFFF0EAFD);

  /// Ujung gelap gradasi kartu penjualan. Ujung lainnya [primary].
  static const primaryDark = Color(0xFF05592A);
}

/// Warna status dan aksen yang tidak punya tempat di [ColorScheme].
/// Untuk bahaya, pakai `colorScheme.error` dan `errorContainer`.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.warning,
    required this.warningBg,
    required this.info,
    required this.infoBg,
    required this.accent,
    required this.accentBg,
    required this.hero,
  });

  final Color warning;
  final Color warningBg;
  final Color info;
  final Color infoBg;
  final Color accent;
  final Color accentBg;

  /// Gradasi kartu penjualan di Beranda.
  final Gradient hero;

  @override
  StatusColors copyWith({
    Color? warning,
    Color? warningBg,
    Color? info,
    Color? infoBg,
    Color? accent,
    Color? accentBg,
    Gradient? hero,
  }) => StatusColors(
    warning: warning ?? this.warning,
    warningBg: warningBg ?? this.warningBg,
    info: info ?? this.info,
    infoBg: infoBg ?? this.infoBg,
    accent: accent ?? this.accent,
    accentBg: accentBg ?? this.accentBg,
    hero: hero ?? this.hero,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) => other == null
      ? this
      : StatusColors(
          warning: Color.lerp(warning, other.warning, t)!,
          warningBg: Color.lerp(warningBg, other.warningBg, t)!,
          info: Color.lerp(info, other.info, t)!,
          infoBg: Color.lerp(infoBg, other.infoBg, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
          accentBg: Color.lerp(accentBg, other.accentBg, t)!,
          hero: Gradient.lerp(hero, other.hero, t)!,
        );
}
