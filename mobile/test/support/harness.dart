import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/app.dart';
import 'package:stokwarung/core/db/app_database.dart';
import 'package:stokwarung/core/network/api_client.dart';
import 'package:stokwarung/core/network/session_vault.dart';
import 'package:stokwarung/core/router/app_router.dart';

import 'fake_server.dart';

class MemoryStorage implements SessionStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> delete() async => value = null;
}

Json accountJson({
  String role = 'OWNER',
  String id = 'u1',
  bool mustChangePin = false,
}) => {
  'user': {
    'id': id,
    'name': 'Sri',
    'phone': '+6281234567890',
    'role': role,
    'mustChangePin': mustChangePin,
  },
  'warung': {'id': 'w1', 'name': 'Warung Bu Sri'},
};

Json sessionJson({String role = 'OWNER', String id = 'u1'}) => {
  'accessToken': 'akses-1',
  'refreshToken': 'segar-1',
  ...accountJson(role: role, id: id),
};

Json productJson(
  String id,
  String name, {
  String kind = 'FRESH',
  String stock = '3.250',
  String? cost = '45000.0000',
  String unit = 'kg',
  int price = 60000,
  String? barcode,
  String? categoryId,
  bool archived = false,
  String updatedAt = '2026-12-28T01:15:00.000Z',
}) => {
  'id': id,
  'name': name,
  'kind': kind,
  'categoryId': categoryId,
  'freshDays': kind == 'FRESH' ? 4 : null,
  'minStock': '1.000',
  'stockQty': stock,
  'stockStatus': 'OK',
  'nearestExpiry': null,
  'avgCost': cost,
  'imageUrl': null,
  'archived': archived,
  'updatedAt': updatedAt,
  'units': [
    {
      'id': '$id-kecil',
      'name': 'ons',
      'factor': '0.1000',
      'isBase': false,
      'sellPrice': 6500,
      'barcode': null,
      'archived': false,
    },
    {
      'id': '$id-dasar',
      'name': unit,
      'factor': '1.0000',
      'isBase': true,
      'sellPrice': price,
      'barcode': barcode,
      'archived': false,
    },
  ],
};

/// Server dengan dua kategori dan tiga barang, untuk satu peran.
FakeServer warungServer({String role = 'OWNER'}) {
  final cost = role == 'OWNER' ? '45000.0000' : null;
  return FakeServer()
    ..on('GET /me', (_) => ok(accountJson(role: role)))
    ..on(
      'GET /categories',
      (_) => ok([
        {'id': 'k1', 'name': 'Bumbu Dapur', 'sortOrder': 0},
        {'id': 'k2', 'name': 'Sembako', 'sortOrder': 1},
      ]),
    )
    ..on(
      'GET /products',
      (_) => ok(
        [
          productJson('p1', 'Cabai Rawit', cost: cost, categoryId: 'k1'),
          productJson(
            'p2',
            'Mi Instan Goreng Rasa Ayam Bawang Jumbo',
            kind: 'PACKAGED',
            unit: 'pcs',
            price: 3500,
            stock: '80.000',
            cost: cost == null ? null : '2875.0000',
            barcode: '8991234567890',
            categoryId: 'k2',
          ),
          productJson('p3', 'Sawi Hijau', stock: '0.000', cost: cost),
        ],
        meta: {'nextCursor': null, 'serverTime': '2026-12-28T02:00:00.000Z'},
      ),
    )
    ..on(
      'GET /products/p1/movements',
      (_) => ok(
        [
          {
            'transactionId': 't1',
            'type': 'OPENING',
            'isReversal': false,
            'occurredAt': '2026-12-28T01:15:00.000Z',
            'qtyChange': '3.250',
            'balanceAfter': '3.250',
            'createdByName': 'Sri',
          },
        ],
        meta: {'nextCursor': null},
      ),
    );
}

class Harness {
  Harness(this.server, {Json? session})
    : storage = MemoryStorage(),
      database = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      ) {
    vault = SessionVault(storage);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sessionVaultProvider.overrideWithValue(vault),
        databaseProvider.overrideWithValue(database),
        apiClientProvider.overrideWith(
          (ref) => ApiClient(
            vault: vault,
            dio: server.dio,
            onOutdated: ref.read(appOutdatedProvider.notifier).mark,
          ),
        ),
      ],
    );
    _session = session;
  }

  final FakeServer server;
  final MemoryStorage storage;
  final AppDatabase database;
  late final SessionVault vault;
  late final ProviderContainer container;
  late final Json? _session;

  Future<void> start() async {
    if (_session != null) await vault.save(StoredSession.fromJson(_session));
  }

  Future<void> dispose() async {
    container.dispose();
    await database.close();
  }
}

Future<void> loadAppFont() async {
  final font = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
  await font.load();
}

/// Membuka aplikasi di 360 dp dengan font 130%.
Future<Harness> openApp(
  WidgetTester tester,
  FakeServer server, {
  Json? session,
  String? route,
}) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final harness = Harness(server, session: session);
  await harness.start();
  addTearDown(harness.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: const StokWarungApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (route != null) {
    harness.container.read(routerProvider).go(route);
    await tester.pumpAndSettle();
  }
  return harness;
}
