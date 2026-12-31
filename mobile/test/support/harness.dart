import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/format/format.dart';
import 'package:stokwarung/app.dart';
import 'package:stokwarung/core/db/app_database.dart';
import 'package:stokwarung/core/network/api_client.dart';
import 'package:stokwarung/core/network/session_vault.dart';
import 'package:stokwarung/core/router/app_router.dart';
import 'package:stokwarung/core/sync/reminders.dart';
import 'package:stokwarung/features/products/domain/product.dart';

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
  'warung': {
    'id': 'w1',
    'name': 'Warung Bu Sri',
    'address': null,
    'timezone': 'Asia/Jakarta',
    'staffCanPurchase': false,
    'staffCanChangePrice': false,
    'staffCanGiveCredit': true,
    'expiryAlertDays': 7,
  },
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

Json customerJson(
  String id,
  String name, {
  int balance = 135000,
  int? limit,
  String? note,
}) => {
  'id': id,
  'name': name,
  'phone': '+6281298765432',
  'note': note,
  'debtLimit': limit,
  'debtBalance': balance,
  'debtSince': balance > 0 ? '2026-12-20T02:10:00.000Z' : null,
  'lastPaymentAt': '2026-12-24T03:00:00.000Z',
  'archived': false,
  'updatedAt': '2026-12-28T03:00:00.800Z',
};

const _sri = {'id': 'u1', 'name': 'Sri'};

Json transactionJson(
  String id, {
  String type = 'SALE',
  String status = 'POSTED',
  int amount = 14000,
  int debt = 10000,
  bool canVoid = true,
}) => {
  'id': id,
  'type': type,
  'status': status,
  'occurredAt': '2026-12-28T01:15:00.000Z',
  'createdBy': _sri,
  'supplier': null,
  'customer': debt > 0 ? {'id': 'c1', 'name': 'Bu Ani'} : null,
  'totalAmount': amount,
  'paidAmount': amount - debt,
  'debtAmount': debt,
  'totalCost': null,
  'note': null,
  'canVoid': canVoid,
  'void': status == 'VOIDED'
      ? {'at': '2026-12-28T02:00:00.000Z', 'by': _sri, 'reason': 'Salah input'}
      : null,
  'summary': 'Cabai Rawit',
  'itemCount': 1,
  'items': [
    {
      'productName': 'Cabai Rawit',
      'unitName': 'kg',
      'qty': '0.083',
      'subtotal': amount,
      'wasteReason': type == 'WASTE' ? 'ROTTEN' : null,
    },
  ],
};

Json debtRecordJson(String id, {String type = 'PAYMENT', int amount = 50000}) =>
    {
      'id': id,
      'type': type,
      'status': 'POSTED',
      'customer': {'id': 'c1', 'name': 'Bu Ani'},
      'amount': amount,
      'occurredAt': '2026-12-28T03:00:00.000Z',
      'note': null,
      'createdBy': _sri,
      'canVoid': true,
      'void': null,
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
      'GET /customers',
      (_) => ok(
        [
          customerJson('c1', 'Bu Ani', note: 'Rumah cat hijau'),
          customerJson('c2', 'Pak Joko', balance: 310000, limit: 200000),
          customerJson('c3', 'Mbak Rini', balance: -5000),
        ],
        meta: {'nextCursor': null, 'serverTime': '2026-12-28T02:00:00.000Z'},
      ),
    )
    ..on(
      'GET /customers/c1/entries',
      (_) => ok(
        [
          {
            'kind': 'PAYMENT',
            'sourceId': 'd1',
            'isReversal': false,
            'amount': -50000,
            'balanceAfter': 135000,
            'occurredAt': '2026-12-28T03:00:00.000Z',
            'note': null,
            'createdByName': 'Dewi',
            'canVoid': true,
          },
          {
            'kind': 'SALE',
            'sourceId': 't1',
            'isReversal': false,
            'amount': 185000,
            'balanceAfter': 185000,
            'occurredAt': '2026-12-20T01:15:00.000Z',
            'note': null,
            'createdByName': 'Sri',
            'canVoid': false,
          },
        ],
        meta: {'nextCursor': null},
      ),
    )
    ..on(
      'GET /dashboard',
      (_) => ok(
        {
          'date': '2026-12-28',
          'sales': {
            'amount': 412000,
            'count': 37,
            'yesterdayAmount': 389000,
            'creditAmount': 62000,
          },
          'cashIn': 425000,
          'debt': role == 'OWNER'
              ? {'total': 1240000, 'customerCount': 14}
              : null,
          'grossProfit': role == 'OWNER' ? 98500 : null,
          'wasteCost': role == 'OWNER' ? 12000 : null,
          'stockValue': role == 'OWNER' ? 6350000 : null,
          'counts': {'out': 2, 'low': 5, 'expiring': 3, 'expired': 1},
        },
        meta: {'serverTime': '2026-12-28T09:00:00.000Z'},
      ),
    )
    ..on(
      'GET /transactions',
      (_) => ok(
        [
          transactionJson('t1'),
          transactionJson('t2', type: 'WASTE', amount: 0, debt: 0),
          transactionJson('t3', status: 'VOIDED', debt: 0),
        ],
        meta: {'nextCursor': null},
      ),
    )
    ..on('GET /transactions/t1', (_) => ok(transactionJson('t1')))
    ..on(
      'GET /debt-records',
      (_) => ok([debtRecordJson('d1')], meta: {'nextCursor': null}),
    )
    ..on(
      'GET /expiring',
      (_) => ok([
        for (final (id, days) in [('p1', -1), ('p2', 0), ('p3', 5)])
          {
            'productId': id,
            'productName': 'Kangkung Segar Seikat Besar',
            'batchId': 'b$id',
            'qtyRemaining': '4.000',
            'baseUnit': 'ikat',
            'receivedAt': '2026-12-26T01:00:00.000Z',
            'expiresOn': '2026-12-29',
            'daysLeft': days,
          },
      ]),
    )
    ..on(
      'GET /restock-suggestions',
      (_) => ok([
        for (final (id, name, reason) in [
          ('p3', 'Sawi Hijau', 'OUT'),
          ('p1', 'Cabai Rawit', 'LOW'),
        ])
          {
            'productId': id,
            'productName': name,
            'kind': 'FRESH',
            'baseUnit': 'kg',
            'stockQty': '0.400',
            'minStock': '1.000',
            'avgDailySales': '1.850',
            'suggestedQty': '4.000',
            'reason': reason,
          },
      ]),
    )
    ..on(
      'GET /suppliers',
      (_) => ok([
        {
          'id': 's1',
          'name': 'Pak Hadi Sayur',
          'phone': null,
          'note': 'Pasar Induk',
          'archived': false,
        },
      ]),
    )
    ..on(
      'GET /staff',
      (_) => ok([
        {
          'id': 'u1',
          'name': 'Sri',
          'phone': '+6281234567890',
          'role': 'OWNER',
          'isActive': true,
        },
        {
          'id': 'u2',
          'name': 'Dewi',
          'phone': '+6281298765432',
          'role': 'STAFF',
          'isActive': true,
        },
      ]),
    )
    ..on('GET /opnames', (_) => ok([_opnameJson], meta: {'nextCursor': null}))
    ..on(
      'GET /opnames/o1',
      (_) => ok({
        ..._opnameJson,
        'note': null,
        'transactionId': null,
        'items': [opnameItemJson('p1', 'Cabai Rawit', '3.250', '3.000')],
      }),
    )
    ..on(
      'GET /reports/summary',
      (r) => ok({
        'from': r.query['from'],
        'to': r.query['to'],
        'salesAmount': 2740000,
        'salesCount': 251,
        'cogs': 2070000,
        // Rentang pembanding lebih rendah, supaya terlihat naik.
        'grossProfit': r.query['to'] == isoDate(DateTime.now())
            ? 670000
            : 550000,
        'wasteCost': 86000,
        'adjustmentCost': 15000,
        'writeOffAmount': 20000,
        'netAfterLoss': 549000,
        'creditSales': 310000,
        'cashSales': 2430000,
        'debtCollected': 265000,
        'cashIn': 2695000,
        'purchaseAmount': 1950000,
        'wasteByReason': [
          {'reason': 'ROTTEN', 'cost': 71000},
          {'reason': 'SHRINKAGE', 'cost': 15000},
        ],
        'daily': [
          for (var day = 22; day <= 28; day++)
            {
              'date': '2026-12-$day',
              'salesAmount': day * 10000,
              'grossProfit': day * 2000,
              'wasteCost': 0,
            },
        ],
      }),
    )
    ..on(
      'GET /reports/products',
      (_) => ok(
        [
          {
            'productId': 'p1',
            'productName': 'Cabai Rawit',
            'baseUnit': 'kg',
            'qtySold': '30.000',
            'salesAmount': 1800000,
            'grossProfit': 450000,
            'wasteQty': '1.000',
            'wasteCost': 45000,
          },
        ],
        meta: {'nextCursor': null},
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

const _opnameJson = {
  'id': 'o1',
  'status': 'DRAFT',
  'createdAt': '2026-12-28T13:00:00.000Z',
  'completedAt': null,
  'createdBy': _sri,
  'itemCount': 1,
  'diffCount': 1,
  'diffValue': -11250,
};

Json opnameItemJson(String id, String name, String system, String counted) => {
  'productId': id,
  'productName': name,
  'baseUnit': 'kg',
  'systemQty': system,
  'countedQty': counted,
  'diff': '0',
  'countedAt': '2026-12-28T13:02:00.000Z',
};

/// Tanpa notifikasi sungguhan, yang memerlukan Android.
class SilentReminders extends Reminders {
  SilentReminders(super.db);

  List<Product> latest = const [];
  ReminderSettings? written;
  int cancelled = 0;

  @override
  Future<void> askPermission() async {}

  @override
  Future<bool> isOnTime() async => false;

  @override
  Future<void> write(ReminderSettings settings) async => written = settings;

  @override
  Future<void> schedule(
    Iterable<Product> products, {
    required bool isOwner,
  }) async => latest = products.toList();

  @override
  Future<void> cancel() async => cancelled++;
}

class Harness {
  Harness(this.server, {Json? session, AppDatabase? database})
    : storage = MemoryStorage(),
      database =
          database ??
          AppDatabase(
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
        databaseProvider.overrideWithValue(this.database),
        remindersProvider.overrideWithValue(SilentReminders(this.database)),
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
    if (_session == null) return;
    final session = StoredSession.fromJson(_session);
    await database.claimFor((session.account['user'] as Json)['id'] as String);
    await vault.save(session);
  }

  Future<void> dispose({bool keepsDatabase = false}) async {
    container.dispose();
    if (!keepsDatabase) await database.close();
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
