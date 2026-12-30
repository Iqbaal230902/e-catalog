import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_dimens.dart';

const _fontFamily = 'PlusJakartaSans';

ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.primary,
    secondary: AppColors.primary,
    onSecondary: AppColors.onPrimary,
    secondaryContainer: AppColors.primaryContainer,
    onSecondaryContainer: AppColors.primary,
    error: AppColors.danger,
    onError: AppColors.onPrimary,
    errorContainer: AppColors.dangerBg,
    onErrorContainer: AppColors.danger,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainerHighest: AppColors.field,
    outline: AppColors.outline,
    outlineVariant: AppColors.outline,
    surfaceTint: Colors.transparent,
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.button),
  );

  return ThemeData(
    colorScheme: scheme,
    fontFamily: _fontFamily,
    textTheme: _textTheme,
    scaffoldBackgroundColor: AppColors.background,
    extensions: const [
      StatusColors(
        warning: AppColors.warning,
        warningBg: AppColors.warningBg,
        info: AppColors.info,
        infoBg: AppColors.infoBg,
        accent: AppColors.accent,
        accentBg: AppColors.accentBg,
        hero: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: AppSpace.screen,
      titleTextStyle: _textTheme.titleLarge?.copyWith(
        color: AppColors.text,
        fontFamily: _fontFamily,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 1.5,
      shadowColor: AppColors.text.withValues(alpha: 0.35),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(AppSize.minTouch, AppSize.primaryButton),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(AppSize.minTouch, AppSize.primaryButton),
            shape: buttonShape,
            backgroundColor: AppColors.surface,
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(WidgetState.disabled)
                    ? AppColors.outline
                    : AppColors.primary,
              ),
            ),
          ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      elevation: 2,
      extendedTextStyle: TextStyle(
        fontFamily: _fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      shape: StadiumBorder(),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.field,
      hintStyle: _textTheme.bodyLarge?.copyWith(
        color: AppColors.textMuted,
        fontFamily: _fontFamily,
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      enabledBorder: _inputBorder(Colors.transparent, 1),
      focusedBorder: _inputBorder(AppColors.primary, 2),
      errorBorder: _inputBorder(AppColors.danger, 1),
      focusedErrorBorder: _inputBorder(AppColors.danger, 2),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.field,
      selectedColor: AppColors.primary,
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.sm,
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: _textTheme.bodySmall?.copyWith(
        color: AppColors.text,
        fontFamily: _fontFamily,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: _textTheme.bodySmall?.copyWith(
        color: AppColors.onPrimary,
        fontFamily: _fontFamily,
        fontWeight: FontWeight.w600,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: _textTheme.bodyMedium?.copyWith(
        color: AppColors.onPrimary,
        fontFamily: _fontFamily,
      ),
      actionTextColor: AppColors.primaryContainer,
      shape: buttonShape,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      elevation: 0,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      backgroundColor: AppColors.surface,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: _navColor(states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => _textTheme.labelMedium?.copyWith(
          color: _navColor(states),
          fontFamily: _fontFamily,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.outline,
      thickness: 1,
      space: 1,
    ),
  );
}

OutlineInputBorder _inputBorder(Color color, double width) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      borderSide: BorderSide(color: color, width: width),
    );

Color _navColor(Set<WidgetState> states) =>
    states.contains(WidgetState.selected)
    ? AppColors.primary
    : AppColors.textMuted;

/// prd-frontend.md bagian 2.2. Gaya yang tidak disebut di sana mengikuti yang terdekat,
/// supaya tidak ada teks di bawah 14.
const _textTheme = TextTheme(
  displaySmall: _bigNumber,
  headlineLarge: _bigNumber,
  headlineMedium: _screenTitle,
  headlineSmall: _screenTitle,
  titleLarge: _screenTitle,
  titleMedium: _cardTitle,
  titleSmall: _cardTitle,
  bodyLarge: _body,
  bodyMedium: _body,
  bodySmall: _caption,
  labelLarge: _cardTitle,
  labelMedium: _caption,
  labelSmall: _caption,
);

const _tabular = [FontFeature.tabularFigures()];

const _bigNumber = TextStyle(
  fontSize: 32,
  fontWeight: FontWeight.w700,
  height: 1.2,
  letterSpacing: 0,
  fontFeatures: _tabular,
);
const _screenTitle = TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.w700,
  height: 1.3,
  letterSpacing: 0,
  fontFeatures: _tabular,
);
const _cardTitle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  height: 1.4,
  letterSpacing: 0,
  fontFeatures: _tabular,
);
const _body = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w400,
  height: 1.5,
  letterSpacing: 0,
  fontFeatures: _tabular,
);
const _caption = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w400,
  height: 1.4,
  letterSpacing: 0,
  fontFeatures: _tabular,
);
