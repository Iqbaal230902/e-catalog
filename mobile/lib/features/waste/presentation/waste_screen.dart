import 'package:material_ui/material_ui.dart';

import '../../../core/strings.dart';

class WasteScreen extends StatelessWidget {
  const WasteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text(S.recordWaste)));
  }
}
