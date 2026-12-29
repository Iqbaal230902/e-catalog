import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'app_database.g.dart';

/// Barang disimpan utuh seperti dari server. Pencarian dilakukan di memori.
@DataClassName('ProductRow')
class ProductRows extends Table {
  TextColumn get id => text()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {id};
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
@DriftDatabase(tables: [ProductRows, CategoryRows, SyncValues])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'stokwarung'));

  @override
  int get schemaVersion => 1;

  static const _ownerKey = 'userId';

  Future<String?> readValue(String key) async {
    final row = await (select(
      syncValues,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeValue(String key, String value) =>
      into(syncValues)
          .insertOnConflictUpdate(SyncValue(key: key, value: value));

  /// Data lokal terikat pada satu pengguna. Pengguna lain mulai dari kosong.
  Future<void> claimFor(String userId) => transaction(() async {
    if (await readValue(_ownerKey) == userId) return;
    await clear();
    await writeValue(_ownerKey, userId);
  });

  Future<void> clear() => transaction(() async {
    for (final table in allTables) {
      await delete(table).go();
    }
  });
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
