import 'package:material_ui/material_ui.dart';

/// Token warna dari prd-frontend.md bagian 2.1. Widget fitur tidak memakai kelas ini
/// langsung: pakai `Theme.of(context).colorScheme` atau [StatusColors].
abstract final class AppColors {
  static const primary = Color(0xFF1F6B45);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFDCEFE2);
  static const background = Color(0xFFFAF8F3);
  static const surface = Color(0xFFFFFFFF);
  static const outline = Color(0xFFDDD8CC);
  static const text = Color(0xFF1E2420);
  static const textMuted = Color(0xFF5C655F);
  static const warning = Color(0xFF8A5200);
  static const warningBg = Color(0xFFFDEFD0);
  static const danger = Color(0xFFB3261E);
  static const dangerBg = Color(0xFFFBE4E1);
}

/// Warna status yang tidak punya tempat di [ColorScheme].
/// Untuk bahaya, pakai `colorScheme.error` dan `errorContainer`.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.warning, required this.warningBg});

  final Color warning;
  final Color warningBg;

  @override
  StatusColors copyWith({Color? warning, Color? warningBg}) => StatusColors(
    warning: warning ?? this.warning,
    warningBg: warningBg ?? this.warningBg,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) => other == null
      ? this
      : StatusColors(
          warning: Color.lerp(warning, other.warning, t)!,
          warningBg: Color.lerp(warningBg, other.warningBg, t)!,
        );
}
