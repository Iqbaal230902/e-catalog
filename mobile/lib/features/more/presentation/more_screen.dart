import '../../../core/sync/outbox_repository.dart';
import '../../../shared/ui.dart';
import '../../auth/data/session.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(isOwnerProvider);
    final items = [
      (Icons.menu_book_outlined, S.debtsTitle, Routes.debts, false),
      (Icons.bar_chart, S.reportsTitle, Routes.reports, true),
      (Icons.fact_check_outlined, S.opnameTitle, Routes.opname, true),
      (Icons.category_outlined, S.categoriesTitle, Routes.categories, true),
      (Icons.local_shipping_outlined, S.suppliersTitle, Routes.suppliers, true),
      (Icons.badge_outlined, S.staffTitle, Routes.staff, true),
      (Icons.settings_outlined, S.settingsTitle, Routes.settings, true),
      (Icons.pin_outlined, S.changePin, Routes.changePin, false),
      (Icons.cloud_upload_outlined, S.outboxTitle, Routes.outbox, false),
    ];
    return AppPage(
      title: S.navMore,
      children: [
        AppCard.rows(
          rows: [
            for (final (icon, label, route, ownerOnly) in items)
              if (isOwner || !ownerOnly)
                ListTile(
                  minTileHeight: AppSize.primaryButton,
                  leading: Icon(icon, color: context.colors.primary),
                  title: Text(label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(route),
                ),
            ListTile(
              minTileHeight: AppSize.primaryButton,
              leading: Icon(Icons.help_outline, color: context.colors.primary),
              title: const Text(S.help),
              onTap: () => showDialog<void>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text(S.help),
                  content: const Text(S.forgotPinHelp),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text(S.close),
                    ),
                  ],
                ),
              ),
            ),
            ListTile(
              minTileHeight: AppSize.primaryButton,
              leading: Icon(Icons.info_outline, color: context.colors.primary),
              title: const Text(S.licenses),
              onTap: () =>
                  showLicensePage(context: context, applicationName: S.appName),
            ),
            ListTile(
              minTileHeight: AppSize.primaryButton,
              leading: Icon(Icons.logout, color: context.colors.error),
              title: const Text(S.logout),
              onTap: () => _logout(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider.notifier);
    final waiting = (await ref.read(outboxRepositoryProvider).all()).length;
    if (!context.mounted) return;
    if (waiting == 0) {
      final sure = await confirm(
        context,
        title: S.logoutTitle,
        message: S.logoutConfirm,
        action: S.logout,
      );
      if (sure) await session.logout();
      return;
    }
    final shouldSend = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text(S.logoutTitle),
        content: Text(S.unsentOnLogout(waiting)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text(S.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: dialog.colors.error),
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(S.logoutAndDelete),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(S.sendNow),
          ),
        ],
      ),
    );
    if (shouldSend == false) await session.logout();
    if (shouldSend != true) return;
    await ref.read(syncProvider.notifier).run();
    final left = (await ref.read(outboxRepositoryProvider).all()).length;
    if (!context.mounted) return;
    if (left > 0) {
      showMessage(context, S.stillUnsent(left));
      await context.push(Routes.outbox);
    } else {
      await _logout(context, ref);
    }
  }
}
