import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import 'entity_store.dart';
import 'outbox_entry.dart';

final productStoreProvider = Provider<EntityStore>((ref) {
  final db = ref.watch(databaseProvider);
  return EntityStore(
    db,
    ref.watch(apiClientProvider),
    db.productRows,
    '/products',
    'products.serverTime',
  );
});

final customerStoreProvider = Provider<EntityStore>((ref) {
  final db = ref.watch(databaseProvider);
  return EntityStore(
    db,
    ref.watch(apiClientProvider),
    db.customerRows,
    '/customers',
    'customers.serverTime',
  );
});

/// Hasil satu putaran pengiriman antrean.
class FlushResult {
  const FlushResult({this.sent = 0, this.stoppedBy});

  final int sent;

  /// Alasan berhenti sebelum antrean habis.
  final ApiException? stoppedBy;
}

/// Menyimpan dan mengirim catatan. Lihat prd-frontend.md bagian 5.
class OutboxRepository {
  OutboxRepository(this._db, this._api, this._products, this._customers);

  final AppDatabase _db;
  final ApiClient _api;
  final EntityStore _products;
  final EntityStore _customers;

  /// Pengguna sedang menunggu di depan pembeli.
  static const _patience = Duration(seconds: 5);

  Stream<List<OutboxEntry>> watch(String userId) =>
      _mine(userId).watch().map((rows) => rows.map(_toEntry).toList());

  Future<List<OutboxEntry>> all() async {
    final userId = _api.userId;
    if (userId == null) return const [];
    return (await _mine(userId).get()).map(_toEntry).toList();
  }

  SimpleSelectStatement<$OutboxRowsTable, OutboxRow> _mine(String userId) =>
      _db.select(_db.outboxRows)
        ..where((t) => t.userId.equals(userId))
        ..orderBy([(t) => OrderingTerm(expression: t.seq)]);

  OutboxEntry _toEntry(OutboxRow row) => OutboxEntry.fromJson(
    jsonDecode(row.payload) as Json,
    OutboxStatus.values.byName(row.status),
  );

  Future<void> _insert(OutboxEntry entry, String userId) => _db
      .into(_db.outboxRows)
      .insert(
        OutboxRowsCompanion.insert(
          id: entry.id,
          userId: userId,
          status: entry.status.name,
          payload: jsonEncode(entry.toJson()),
        ),
        mode: InsertMode.insertOrReplace,
      );

  Future<void> _update(OutboxEntry entry) =>
      (_db.update(_db.outboxRows)..where((t) => t.id.equals(entry.id))).write(
        OutboxRowsCompanion(
          status: Value(entry.status.name),
          payload: Value(jsonEncode(entry.toJson())),
        ),
      );

  Future<void> remove(String id) =>
      (_db.delete(_db.outboxRows)..where((t) => t.id.equals(id))).go();

  Future<OutboxEntry?> _find(String id) async {
    final row = await (_db.select(
      _db.outboxRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toEntry(row);
  }

  /// Menyimpan di HP dulu, lalu mencoba mengirim. Mengembalikan jawaban server,
  /// atau `null` jika menunggu sinyal. Penolakan server dilempar, dan catatannya
  /// ditarik lagi dari antrean supaya pengguna bisa memperbaikinya.
  ///
  /// [before] adalah pelanggan baru yang dipakai catatan ini. [draftKey] adalah
  /// draf yang selesai begitu catatannya tersimpan.
  Future<Json?> submit(
    OutboxEntry entry, {
    OutboxEntry? before,
    String? draftKey,
  }) async {
    final userId = _api.userId;
    if (userId == null) throw const ApiException('SESSION_EXPIRED');
    final draft = draftKey == null ? null : await _db.readValue(draftKey);
    await _db.transaction(() async {
      if (before != null) await _insert(before, userId);
      await _insert(entry, userId);
      if (draftKey != null) await _db.removeValue(draftKey);
    });
    try {
      final customer = entry.customerId == null
          ? null
          : await _find(entry.customerId!);
      if (customer != null) await _send(customer, customer.body);
      return await _send(entry, entry.body);
    } on ApiException catch (error) {
      if (_shouldWait(error)) return null;
      await _db.transaction(() async {
        await remove(entry.id);
        if (before != null) await remove(before.id);
        if (draft != null) await _db.writeValue(draftKey!, draft);
      });
      rethrow;
    }
  }

  Future<Json> _send(OutboxEntry entry, Json body) async {
    // Dicatat sebelum berangkat, supaya pembatalan di tengah jalan atau aplikasi
    // yang ditutup paksa tidak menganggapnya pasti belum sampai.
    await _setMayHaveArrived(entry.id, true);
    final Json response;
    try {
      response = await _api.post(entry.path, body).timeout(_patience);
    } on TimeoutException {
      throw ApiException.noReply;
    } on ApiException catch (error) {
      if (!error.mayHaveArrived && !entry.mayHaveArrived) {
        await _setMayHaveArrived(entry.id, false);
      }
      rethrow;
    }
    await _products.write(_api.userId, () async {
      await applyMeta(response['meta'] as Json?);
      if (entry.kind == OutboxKind.customer) {
        await _customers.save(response['data'] as Json);
      }
      // Yang dibatalkan tetap di antrean sampai pembatalannya juga sampai.
      final current = await _find(entry.id);
      if (current?.status != OutboxStatus.cancelling) await remove(entry.id);
    });
    return response;
  }

  Future<void> _setMayHaveArrived(String id, bool value) async {
    final current = await _find(id);
    if (current != null && current.mayHaveArrived != value) {
      await _update(current.copyWith(mayHaveArrived: value));
    }
  }

  /// Stok dan saldo terbaru yang ikut di setiap jawaban.
  Future<void> applyMeta(Json? meta) async {
    if (meta?['stock'] case final List<dynamic> stock) {
      for (final item in stock.cast<Json>()) {
        await _products.patch(item['productId'] as String, {
          'stockQty': item['stockQty'],
          'stockStatus': item['stockStatus'],
        });
      }
    }
    if (meta?['customer'] case final Json customer) {
      await _customers.patch(customer['id'] as String, {
        'debtBalance': customer['debtBalance'],
        'debtSince': customer['debtSince'],
      });
    }
  }

  Future<FlushResult>? _flushing;

  /// Mengirim antrean dari yang paling lama, satu per satu.
  Future<FlushResult> flush() =>
      _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<FlushResult> _flush() async {
    var sent = 0;
    final waiting = <String>{};
    for (final queued in await all()) {
      // Bisa dibatalkan atau sudah terkirim selama putaran ini berjalan.
      final entry = await _find(queued.id);
      if (entry == null || entry.status == OutboxStatus.failed) continue;
      if (waiting.contains(entry.customerId)) continue;
      try {
        final response = await _send(entry, entry.offlineBody);
        sent++;
        if ((await _find(entry.id))?.status == OutboxStatus.cancelling) {
          final id = (response['data'] as Json)['id'] as String;
          await voidRecord(entry.kind, id);
          await remove(entry.id);
        }
      } on ApiException catch (error) {
        if (error.code == 'INTERNAL_ERROR') {
          // Gangguan pada satu catatan tidak menahan yang lain, kecuali yang
          // memakai pelanggan ini.
          if (entry.kind == OutboxKind.customer) waiting.add(entry.id);
          continue;
        }
        if (_shouldWait(error)) {
          return FlushResult(sent: sent, stoppedBy: error);
        }
        if (entry.status == OutboxStatus.cancelling) {
          // Tidak pernah tercatat, atau sudah tidak bisa dibatalkan lagi.
          await remove(entry.id);
          continue;
        }
        await _update(
          entry.copyWith(
            status: OutboxStatus.failed,
            errorCode: error.code,
            errorDetails: error.details,
          ),
        );
      }
    }
    return FlushResult(sent: sent);
  }

  /// Membatalkan catatan yang belum terkirim.
  Future<void> cancel(String id) => _db.transaction(() async {
    final entry = await _find(id);
    if (entry == null) return;
    if (entry.status == OutboxStatus.failed || !entry.mayHaveArrived) {
      await remove(id);
    } else {
      await _update(entry.copyWith(status: OutboxStatus.cancelling));
    }
  });

  Future<Json> voidRecord(
    OutboxKind kind,
    String id, {
    String reason = 'Salah input',
  }) async {
    final path = kind == OutboxKind.payment ? '/debt-records' : '/transactions';
    final userId = _api.userId;
    final response = await _api.post('$path/$id/void', {'reason': reason});
    await _products.write(userId, () => applyMeta(response['meta'] as Json?));
    return response;
  }

  /// Gangguan sementara: catatan tetap di antrean.
  static bool _shouldWait(ApiException error) =>
      error.isOffline ||
      error.endsSession ||
      const {
        'INTERNAL_ERROR',
        'RATE_LIMITED',
        'PIN_CHANGE_REQUIRED',
        'APP_OUTDATED',
        'TOKEN_EXPIRED',
      }.contains(error.code);
}

final outboxRepositoryProvider = Provider<OutboxRepository>(
  (ref) => OutboxRepository(
    ref.watch(databaseProvider),
    ref.watch(apiClientProvider),
    ref.watch(productStoreProvider),
    ref.watch(customerStoreProvider),
  ),
);
