import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import '../theme/app_dimens.dart';
import 'routes.dart';

/// Lembar "Catat": jalan pintas ke semua pencatatan.
Future<void> showRecordSheet(
  BuildContext context, {
  required bool canPurchase,
}) async {
  final route = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => _RecordSheet(canPurchase),
  );
  if (route != null && context.mounted) await context.push(route);
}

class _RecordSheet extends StatelessWidget {
  const _RecordSheet(this.canPurchase);

  /// Penjaga hanya melihat Barang Masuk jika diizinkan pemilik.
  final bool canPurchase;

  static const _items = [
    (Icons.point_of_sale, S.recordSell, Routes.sell),
    (Icons.move_to_inbox, S.recordPurchase, Routes.purchase),
    (Icons.delete_outline, S.recordWaste, Routes.waste),
    // Pelanggan dipilih dulu di daftar kasbon, lalu ke /debts/:id/pay.
    (Icons.payments_outlined, S.recordDebtPayment, Routes.debts),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                0,
                AppSpace.screen,
                AppSpace.sm,
              ),
              child: Text(S.recordTitle, style: theme.textTheme.titleLarge),
            ),
            for (final (icon, label, route) in _items)
              if (canPurchase || route != Routes.purchase)
                ListTile(
                  minTileHeight: AppSize.primaryButton + AppSpace.sm,
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.primary,
                    child: Icon(icon),
                  ),
                  title: Text(label, style: theme.textTheme.titleMedium),
                  onTap: () => Navigator.pop(context, route),
                ),
          ],
        ),
      ),
    );
  }
}
