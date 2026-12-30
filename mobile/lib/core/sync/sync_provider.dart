import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/session.dart';
import '../../features/products/data/products_repository.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import 'cached_api.dart';
import 'outbox_entry.dart';
import 'outbox_repository.dart';

/// Antrean milik pengguna yang sedang masuk, dari yang paling lama.
final outboxProvider = StreamProvider<List<OutboxEntry>>((ref) {
  final userId = ref.watch(accountProvider.select((a) => a?.userId));
  if (userId == null) return Stream.value(const []);
  return ref.watch(outboxRepositoryProvider).watch(userId);
});

/// Yang masih ikut dihitung di stok dan saldo.
final pendingProvider = Provider<List<OutboxEntry>>(
  (ref) => [
    for (final entry
        in ref.watch(outboxProvider).value ?? const <OutboxEntry>[])
      if (entry.status == OutboxStatus.pending) entry,
  ],
);

final failedProvider = Provider<List<OutboxEntry>>(
  (ref) => [
    for (final entry
        in ref.watch(outboxProvider).value ?? const <OutboxEntry>[])
      if (entry.status == OutboxStatus.failed) entry,
  ],
);

class SyncState {
  const SyncState({this.isRunning = false, this.hasData = false, this.error});

  final bool isRunning;

  /// Sinkronisasi pernah selesai, jadi daftar kosong berarti memang kosong.
  final bool hasData;
  final ApiException? error;
}

/// Mengirim antrean, lalu mengambil perubahan barang dan pelanggan.
class SyncNotifier extends Notifier<SyncState> {
  Future<void>? _running;
  bool _again = false;
  int _failures = 0;
  DateTime? _notBefore;

  static const _delays = [5, 15, 60, 300, 900];

  @override
  SyncState build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    _running = null;
    _again = false;
    _failures = 0;
    _notBefore = null;
    return const SyncState();
  }

  Future<void> run() {
    // Catatan yang terkirim selama sinkronisasi berjalan bisa terlewat olehnya.
    _again = _running != null;
    return _running ??= _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _run();
    } while (_again && ref.mounted && state.error == null);
  }

  Future<void> _run() async {
    final account = ref.read(accountProvider);
    if (account == null || account.mustChangePin) return;
    final products = ref.read(productsRepositoryProvider);
    final hadData = await products.hasSynced;
    if (!_isStill(account)) return;
    state = SyncState(isRunning: true, hasData: hadData);
    try {
      await flush();
      await products.sync();
      await ref.read(customerStoreProvider).pull();
      if (_isStill(account)) state = const SyncState(hasData: true);
    } on ApiException catch (error) {
      if (_isStill(account)) state = SyncState(hasData: hadData, error: error);
    }
  }

  Future<void> flush() async {
    if (ref.read(accountProvider)?.mustChangePin ?? true) return;
    final result = await ref.read(outboxRepositoryProvider).flush();
    if (!ref.mounted) return;
    if (result.sent > 0) ref.read(serverVersionProvider.notifier).bump();
    final error = result.stoppedBy;
    if (error == null) {
      _failures = 0;
      _notBefore = null;
      return;
    }
    final delay = _delays[_failures.clamp(0, _delays.length - 1)];
    _failures++;
    _notBefore = DateTime.now().add(
      Duration(seconds: error.retryAfterSeconds ?? delay),
    );
  }

  /// Dipanggil berkala selama aplikasi terbuka.
  Future<void> tick() async {
    if (ref.read(pendingProvider).isEmpty || _running != null) return;
    final wait = _notBefore;
    if (wait != null && DateTime.now().isBefore(wait)) return;
    await run();
  }

  bool _isStill(Account account) =>
      ref.mounted && ref.read(accountProvider)?.userId == account.userId;
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(
  SyncNotifier.new,
);

/// Catatan yang baru disimpan, untuk tombol "Batalkan".
class SavedRecord {
  const SavedRecord(this.entry, this.serverId);

  final OutboxEntry entry;

  /// `null` jika masih menunggu sinyal.
  final String? serverId;
}

/// Pintu layar untuk menyimpan dan membatalkan catatan.
class RecordService {
  RecordService(this._ref);

  final Ref _ref;

  OutboxRepository get _outbox => _ref.read(outboxRepositoryProvider);

  Future<SavedRecord> submit(
    OutboxEntry entry, {
    OutboxEntry? before,
    String? draftKey,
  }) async {
    final response = await _outbox.submit(
      entry,
      before: before,
      draftKey: draftKey,
    );
    if (response == null) return SavedRecord(entry, null);
    // Penjualan sudah membawa stok barunya. Yang lain juga mengubah modal,
    // tanggal kedaluwarsa, atau tanggal bayar.
    _changed(pull: entry.kind != OutboxKind.sale);
    return SavedRecord(entry, (response['data'] as Json)['id'] as String);
  }

  Future<void> undo(SavedRecord record) async {
    final id = record.serverId;
    if (id == null) {
      await _outbox.cancel(record.entry.id);
    } else {
      await _outbox.voidRecord(record.entry.kind, id);
      _changed();
    }
  }

  /// Membatalkan catatan yang sudah di server.
  Future<void> voidRecord(
    OutboxKind kind,
    String id, {
    required String reason,
  }) async {
    await _outbox.voidRecord(kind, id, reason: reason);
    _changed();
  }

  Future<void> discard(String id) => _outbox.cancel(id);

  void _changed({bool pull = true}) {
    _ref.read(serverVersionProvider.notifier).bump();
    if (pull) unawaited(_ref.read(syncProvider.notifier).run());
  }
}

final recordServiceProvider = Provider<RecordService>(RecordService.new);
