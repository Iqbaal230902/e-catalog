import 'package:material_ui/material_ui.dart';

import '../../../core/strings.dart';

class PurchaseScreen extends StatelessWidget {
  const PurchaseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text(S.recordPurchase)));
  }
}
