import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

extension ThemeContext on BuildContext {
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
  StatusColors get status => Theme.of(this).extension<StatusColors>()!;
}
