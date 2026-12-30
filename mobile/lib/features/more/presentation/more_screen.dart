import '../../../core/sync/outbox_repository.dart';
import '../../../shared/ui.dart';
import '../../auth/data/session.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(isOwnerProvider);
    final account = ref.watch(accountProvider);
    final groups = [
      [
        (Icons.menu_book_outlined, Tone.warning, S.debtsTitle, Routes.debts),
        if (isOwner) ...[
          (Icons.bar_chart, Tone.info, S.reportsTitle, Routes.reports),
          (
            Icons.fact_check_outlined,
            Tone.accent,
            S.opnameTitle,
            Routes.opname,
          ),
        ],
        (Icons.cloud_upload_outlined, Tone.good, S.outboxTitle, Routes.outbox),
      ],
      [
        if (isOwner) ...[
          (
            Icons.category_outlined,
            Tone.good,
            S.categoriesTitle,
            Routes.categories,
          ),
          (
            Icons.local_shipping_outlined,
            Tone.info,
            S.suppliersTitle,
            Routes.suppliers,
          ),
          (Icons.badge_outlined, Tone.accent, S.staffTitle, Routes.staff),
          (
            Icons.settings_outlined,
            Tone.warning,
            S.settingsTitle,
            Routes.settings,
          ),
        ],
        (Icons.pin_outlined, Tone.good, S.changePin, Routes.changePin),
      ],
    ];
    return AppPage(
      title: S.navMore,
      children: [
        if (account != null)
          AppCard(
            child: Row(
              spacing: AppSpace.md,
              children: [
                PersonAvatar(account.name),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(account.name, style: context.text.titleMedium),
                      Muted(
                        '${isOwner ? S.owner : S.staffMember}'
                        ' · ${account.warungName}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        for (final group in groups) ...[
          const SizedBox(height: AppSpace.lg),
          AppCard.rows(
            rows: [
              for (final (icon, tone, label, route) in group)
                ListTile(
                  minTileHeight: 64,
                  leading: ToneIcon(icon, tone),
                  title: Text(label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(route),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.lg),
        AppCard.rows(
          rows: [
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
              onTap: () => showLicensePage(
                context: context,
                applicationName: S.appName,
                applicationIcon: Image.asset(
                  'assets/images/logo.webp',
                  width: 160,
                ),
              ),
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
