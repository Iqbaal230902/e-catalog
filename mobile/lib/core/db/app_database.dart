import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'app_database.g.dart';

/// Objek dari server yang disimpan utuh. Pencarian dilakukan di memori.
class EntityRow {
  const EntityRow({required this.id, required this.payload});

  final String id;
  final String payload;
}

abstract class EntityTable extends Table {
  TextColumn get id => text()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(EntityRow)
class ProductRows extends EntityTable {}

@UseRowClass(EntityRow)
class CustomerRows extends EntityTable {}

/// Catatan yang belum sampai ke server. Terikat pada pembuatnya, jadi tetap
/// aman kalau orang lain masuk di HP yang sama.
@DataClassName('OutboxRow')
class OutboxRows extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// `clientRef`, atau id pelanggan baru.
  TextColumn get id => text().unique()();
  TextColumn get userId => text()();
  TextColumn get status => text()();
  TextColumn get payload => text()();
}

@DataClassName('CategoryRow')
class CategoryRows extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SyncValue')
class SyncValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Salinan data server di HP, supaya aplikasi tetap bisa dibuka tanpa sinyal.
@DriftDatabase(
  tables: [ProductRows, CustomerRows, CategoryRows, SyncValues, OutboxRows],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'stokwarung',
              // Pengiriman di latar belakang memakai isolate lain.
              native: const DriftNativeOptions(shareAcrossIsolates: true),
            ),
      );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(customerRows);
        await m.createTable(outboxRows);
      }
    },
  );

  static const _ownerKey = 'userId';

  /// Pengaturan HP, misalnya jam buka. Tidak ikut terhapus saat keluar.
  static const phonePrefix = 'phone.';

  Future<String?> readValue(String key) async {
    final row = await (select(
      syncValues,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchValue(String key) =>
      (select(syncValues)..where((t) => t.key.equals(key)))
          .watchSingleOrNull()
          .map((row) => row?.value)
          .distinct();

  Future<void> writeValue(String key, String value) =>
      into(syncValues)
          .insertOnConflictUpdate(SyncValue(key: key, value: value));

  Future<void> removeValue(String key) =>
      (delete(syncValues)..where((t) => t.key.equals(key))).go();

  /// Data lokal terikat pada satu pengguna. Pengguna lain mulai dari kosong,
  /// tetapi antrean pengguna sebelumnya tidak ikut dihapus.
  Future<void> claimFor(String userId) => transaction(() async {
    if (await readValue(_ownerKey) == userId) return;
    await _clearCopies();
    await writeValue(_ownerKey, userId);
  });

  /// Saat keluar: salinan data dan antrean milik pengguna itu.
  Future<void> clear() => transaction(() async {
    final userId = await readValue(_ownerKey);
    if (userId != null) {
      await (delete(outboxRows)..where((t) => t.userId.equals(userId))).go();
    }
    await _clearCopies();
  });

  Future<void> _clearCopies() async {
    for (final table in allTables) {
      if (table != outboxRows && table != syncValues) await delete(table).go();
    }
    await (delete(
      syncValues,
    )..where((t) => t.key.like('$phonePrefix%').not())).go();
  }
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
