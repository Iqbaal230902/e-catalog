import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/products/data/products_repository.dart';
import '../db/app_database.dart';
import '../network/api_exception.dart';
import '../network/session_vault.dart';
import 'outbox_repository.dart';
import 'reminders.dart';

const _task = 'kirim-antrean';
const _openPort = 'stokwarung.terbuka';

/// Mengirim antrean di latar belakang saat ada sinyal, kira-kira tiap 15 menit.
Future<void> startBackgroundSync() async {
  await Workmanager().initialize(backgroundMain);
  await Workmanager().registerPeriodicTask(
    _task,
    _task,
    frequency: const Duration(minutes: 15),
    // Tidak langsung berjalan, supaya HP murah tidak berat saat dibuka.
    initialDelay: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// Menandai aplikasi sedang terbuka. Token hanya boleh diperbarui dari satu
/// tempat, jadi pekerjaan latar belakang mengalah.
class OpenMarker {
  ReceivePort? _port;

  void show() {
    if (_port != null) return;
    final port = _port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_openPort);
    IsolateNameServer.registerPortWithName(port.sendPort, _openPort);
  }

  void hide() {
    if (_port == null) return;
    IsolateNameServer.removePortNameMapping(_openPort);
    _port?.close();
    _port = null;
  }
}

@pragma('vm:entry-point')
void backgroundMain() => Workmanager().executeTask((_, _) async {
  if (IsolateNameServer.lookupPortByName(_openPort) != null) return true;
  final vault = SessionVault(const SecureSessionStorage());
  await vault.load();
  if (vault.current == null) return true;
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [sessionVaultProvider.overrideWithValue(vault)],
  );
  try {
    final result = await container.read(outboxRepositoryProvider).flush();
    if (result.stoppedBy == null) {
      final products = container.read(productsRepositoryProvider);
      await products.sync();
      await container
          .read(remindersProvider)
          .schedule(await products.watchProducts().first);
    }
  } on ApiException {
    // Dicoba lagi pada jadwal berikutnya.
  } finally {
    await container.read(databaseProvider).close();
    container.dispose();
  }
  return true;
});
