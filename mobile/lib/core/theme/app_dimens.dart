/// Jarak, radius, dan ukuran sentuh dari prd-frontend.md bagian 1 dan 2.3.
abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;

  /// Jarak isi ke tepi layar.
  static const screen = lg;
}

abstract final class AppRadius {
  static const button = 14.0;
  static const card = 16.0;
  static const sheet = 24.0;
}

abstract final class AppSize {
  static const minTouch = 48.0;
  static const primaryButton = 56.0;
}
