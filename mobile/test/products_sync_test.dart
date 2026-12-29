import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/network/api_exception.dart';
import 'package:stokwarung/features/auth/data/session.dart';
import 'package:stokwarung/features/products/data/products_repository.dart';
import 'package:stokwarung/features/products/domain/product.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

void main() {
  late FakeServer server;
  late Harness harness;
  late ProductsRepository repository;

  setUp(() async {
    server = warungServer();
    harness = Harness(server, session: sessionJson());
    await harness.start();
    repository = harness.container.read(productsRepositoryProvider);
  });
  tearDown(() => harness.dispose());

  Future<List<Product>> local() => repository.watchProducts().first;

  Reply page(List<Object> items, {String? next, String time = '02:00:00'}) =>
      ok(
        items,
        meta: {'nextCursor': next, 'serverTime': '2026-12-28T$time.000Z'},
      );

  test('mengambil semua halaman, lalu hanya perubahan', () async {
    server.on(
      'GET /products',
      (r) => r.query['cursor'] == null
          ? page([productJson('p1', 'Tomat')], next: 'c2')
          : page([productJson('p2', 'Bayam')], time: '02:05:00'),
    );
    await repository.sync();
    expect((await local()).map((p) => p.name), ['Bayam', 'Tomat']);

    server.on(
      'GET /products',
      (_) => page([
        productJson(
          'p1',
          'Tomat',
          archived: true,
          updatedAt: '2026-12-28T03:00:00.000Z',
        ),
      ]),
    );
    await repository.sync();
    final query = server.to('GET /products').last.query;
    // serverTime halaman pertama dikurangi 60 detik.
    expect(query['updatedAfter'], '2026-12-28T01:59:00.000Z');
    expect(query['includeArchived'], 'true');
    expect((await local()).firstWhere((p) => p.id == 'p1').isArchived, isTrue);
  });

  test('terputus di tengah: berikutnya mengulang dari awal', () async {
    server.on(
      'GET /products',
      (r) => r.query['cursor'] == null
          ? page([productJson('p1', 'Tomat')], next: 'c2')
          : failure(500, 'INTERNAL_ERROR'),
    );
    await expectLater(repository.sync(), throwsA(isA<ApiException>()));
    expect(await repository.hasSynced, isFalse);
    server.on('GET /products', (_) => page([]));
    await repository.sync();
    expect(
      server.to('GET /products').last.query,
      isNot(contains('updatedAfter')),
    );
  });

  test('halaman lama tidak menimpa perubahan yang baru disimpan', () async {
    await repository.sync();
    server.on(
      'PATCH /products/p1/units/p1-dasar',
      (_) => ok(
        productJson(
          'p1',
          'Cabai Rawit',
          price: 65000,
          updatedAt: '2026-12-28T05:00:00.000Z',
        ),
      ),
    );
    final product = (await local()).firstWhere((p) => p.id == 'p1');
    await repository.update(
      product,
      ProductDraft(
        name: product.name,
        isFresh: true,
        freshDays: 4,
        categoryId: 'k1',
        minStock: Decimal.one,
        unitName: 'kg',
        price: 65000,
        barcode: null,
      ),
    );
    expect(server.to('PATCH /products/p1'), isEmpty);
    await repository.sync();
    expect((await local()).firstWhere((p) => p.id == 'p1').base.price, 65000);
  });

  test('keluar saat sinkronisasi: data tidak terisi lagi', () async {
    final gate = Completer<void>();
    server
      ..on('POST /auth/logout', (_) => (status: 204, body: null, headers: {}))
      ..onAsync('GET /products', (_) async {
        await gate.future;
        return page([productJson('p1', 'Tomat')]);
      });
    final syncing = expectLater(
      repository.sync(),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await harness.container.read(sessionProvider.notifier).logout();
    gate.complete();
    await syncing;
    expect(await local(), isEmpty);
  });

  test('pengguna lain masuk: data lama dihapus, yang sama tetap ada', () async {
    await harness.database.claimFor('u1');
    await repository.sync();
    await harness.database.claimFor('u1');
    expect(await local(), isNotEmpty);
    await harness.database.claimFor('u2');
    expect(await local(), isEmpty);
  });
}
