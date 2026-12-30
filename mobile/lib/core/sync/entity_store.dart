import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';

/// Pengguna yang sedang masuk, dibaca dari sesi supaya selalu yang terbaru.
extension CurrentUser on ApiClient {
  String? get userId =>
      (vault.current?.account['user'] as Json?)?['id'] as String?;
}

/// Salinan lokal satu jenis objek server (barang atau pelanggan).
class EntityStore {
  EntityStore(this._db, this._api, this._table, this._path, this._syncedAt);

  final AppDatabase _db;
  final ApiClient _api;
  final TableInfo<EntityTable, EntityRow> _table;
  final String _path;
  final String _syncedAt;

  /// Jeda jam dan transaksi yang belum selesai saat `serverTime` dicatat.
  static const _overlap = Duration(seconds: 60);

  Stream<List<Json>> watch() => _db
      .select(_table)
      .watch()
      .map((rows) => [for (final row in rows) jsonDecode(row.payload) as Json]);

  Future<bool> get hasSynced async => await _db.readValue(_syncedAt) != null;

  /// Langkah di api-contract.md bagian 5, `GET /products`.
  Future<void> pull() async {
    final userId = _api.userId;
    final last = await _db.readValue(_syncedAt);
    final since = last == null
        ? null
        : DateTime.parse(last).subtract(_overlap).toUtc().toIso8601String();
    String? serverTime;
    String? cursor;
    do {
      final response = await _api.get(
        _path,
        query: {
          'limit': 200,
          'cursor': ?cursor,
          'updatedAfter': ?since,
          if (since != null) 'includeArchived': 'true',
        },
      );
      final meta = response['meta'] as Json;
      serverTime ??= meta['serverTime'] as String;
      cursor = meta['nextCursor'] as String?;
      final items = (response['data'] as List).cast<Json>();
      await write(userId, () async => _put(await _newerThanLocal(items)));
    } while (cursor != null);
    // Baru dicatat setelah semua halaman masuk, supaya yang terputus diulang.
    await write(userId, () => _db.writeValue(_syncedAt, serverTime!));
  }

  /// Jawaban yang datang setelah pengguna keluar tidak boleh mengisi data lagi.
  Future<void> write(String? userId, Future<void> Function() action) =>
      _db.transaction(() async {
        if (userId == null || userId != _api.userId) {
          throw const ApiException('SESSION_EXPIRED');
        }
        await action();
      });

  /// Layar langsung berubah tanpa menunggu sinkronisasi berikutnya.
  Future<void> save(Json item) => write(_api.userId, () => _put([item]));

  /// Mengubah sebagian isi, misalnya stok dari `meta.stock`.
  Future<void> patch(String id, Json changes) async {
    final row = await (_db.select(
      _table,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await _put([
      {...jsonDecode(row.payload) as Json, ...changes},
    ]);
  }

  /// Halaman yang diambil sebelum pengguna menyimpan perubahan tidak boleh menimpanya.
  Future<List<Json>> _newerThanLocal(List<Json> items) async {
    final ids = [for (final item in items) item['id'] as String];
    final rows = await (_db.select(_table)..where((t) => t.id.isIn(ids))).get();
    final local = {
      for (final row in rows)
        row.id: (jsonDecode(row.payload) as Json)['updatedAt'] as String,
    };
    return [
      for (final item in items)
        if ((item['updatedAt'] as String).compareTo(local[item['id']] ?? '') >=
            0)
          item,
    ];
  }

  Future<void> _put(List<Json> items) => _db.batch(
    (batch) => batch.insertAllOnConflictUpdate(_table, [
      for (final item in items)
        RawValuesInsertable<EntityRow>({
          'id': Variable(item['id'] as String),
          'payload': Variable(jsonEncode(item)),
        }),
    ]),
  );
}
