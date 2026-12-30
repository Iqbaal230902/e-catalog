import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/network/session_vault.dart';
import 'core/sync/background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Plus Jakarta Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Foto barang umum',
    ], await rootBundle.loadString('assets/products/CREDITS.txt'));
  });
  final vault = SessionVault(const SecureSessionStorage());
  await vault.load();
  startBackgroundSync().ignore();
  runApp(
    ProviderScope(
      overrides: [sessionVaultProvider.overrideWithValue(vault)],
      // Percobaan ulang diatur sendiri: tombol "Coba lagi" dan sinkronisasi.
      retry: (_, _) => null,
      child: const StokWarungApp(),
    ),
  );
}
