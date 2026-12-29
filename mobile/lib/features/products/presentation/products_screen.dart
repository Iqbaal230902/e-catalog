import 'package:material_ui/material_ui.dart';

import '../../../core/strings.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text(S.navProducts)));
  }
}
