import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/data/session.dart';
import '../../features/products/data/products_provider.dart';
import '../network/session_vault.dart';
import '../sync/background.dart';
import '../sync/reminders.dart';
import 'app_nav_bar.dart';
import 'record_sheet.dart';

/// Kerangka dengan navigasi bawah. "Catat" di tengah membuka lembar, bukan halaman.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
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
    return Scaffold(
      // Isi layar terlihat di sekitar bilah yang melayang.
      extendBody: true,
      // Tombol melayang di tiap tab dihitung dari viewPadding, yang tidak ikut
      // bertambah oleh extendBody.
      body: Builder(
        builder: (context) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              viewPadding: media.viewPadding.copyWith(
                bottom: media.padding.bottom,
              ),
            ),
            child: shell,
          );
        },
      ),
      bottomNavigationBar: AppNavBar(
        current: shell.currentIndex,
        // Ketuk tab yang sedang aktif untuk kembali ke awal tab itu.
        onTab: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
        onRecord: () => showRecordSheet(
          context,
          canPurchase: ref.read(accountProvider)?.canPurchase ?? false,
        ),
      ),
    );
  }
}
