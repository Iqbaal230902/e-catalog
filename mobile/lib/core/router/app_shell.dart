import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/data/session.dart';
import '../../features/products/data/products_provider.dart';
import '../network/session_vault.dart';
import '../strings.dart';
import '../sync/background.dart';
import '../sync/reminders.dart';
import '../theme/app_dimens.dart';
import 'record_sheet.dart';

/// Kerangka dengan navigasi bawah. "Catat" di tengah membuka lembar, bukan halaman.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _recordIndex = 2;

  late final AppLifecycleListener _lifecycle;

  StatefulNavigationShell get shell => widget.shell;

  final _open = OpenMarker();
  late final Timer _ticker;

  /// Data disegarkan saat aplikasi dibuka dan setiap kembali dari latar belakang.
  @override
  void initState() {
    super.initState();
    _open.show();
    _lifecycle = AppLifecycleListener(onResume: _resume, onPause: _open.hide);
    // Jeda antar percobaan diatur di SyncNotifier.
    _ticker = Timer.periodic(
      const Duration(seconds: 5),
      (_) => ref.read(syncProvider.notifier).tick(),
    );
    ref.listenManual(syncProvider, (before, now) {
      if ((before?.isRunning ?? false) && !now.isRunning) _remind();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _resume() async {
    _open.show();
    // Token bisa sudah diperbarui oleh pengiriman di latar belakang.
    await ref.read(sessionVaultProvider).load();
    _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    ref.read(sessionProvider.notifier).reload();
    ref.read(syncProvider.notifier).run();
  }

  void _remind() =>
      ref.read(remindersProvider).schedule(ref.read(productsProvider)).ignore();

  @override
  void dispose() {
    _ticker.cancel();
    _open.hide();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branch = shell.currentIndex;
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        // Lima label tidak muat di 360 dp kalau ikut membesar penuh.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: NavigationBar(
            selectedIndex: branch < _recordIndex ? branch : branch + 1,
            onDestinationSelected: (index) => _onSelected(context, index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: S.navHome,
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: S.navProducts,
              ),
              NavigationDestination(icon: _RecordIcon(), label: S.navRecord),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: S.navHistory,
              ),
              NavigationDestination(icon: Icon(Icons.menu), label: S.navMore),
            ],
          ),
        ),
      ),
    );
  }

  void _onSelected(BuildContext context, int index) {
    if (index == _recordIndex) {
      showRecordSheet(
        context,
        canPurchase: ref.read(accountProvider)?.canPurchase ?? false,
      );
      return;
    }
    final branch = index < _recordIndex ? index : index - 1;
    // Ketuk tab yang sedang aktif untuk kembali ke awal tab itu.
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
  }
}

class _RecordIcon extends StatelessWidget {
  const _RecordIcon();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.primary,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.xs,
        ),
        child: Icon(Icons.add, color: scheme.onPrimary),
      ),
    );
  }
}
