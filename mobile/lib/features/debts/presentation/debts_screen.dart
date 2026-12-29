import 'package:material_ui/material_ui.dart';

import '../../../core/strings.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text(S.debtsTitle)));
  }
}
