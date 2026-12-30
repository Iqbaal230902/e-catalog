import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/network/api_client.dart';
import 'package:stokwarung/core/network/api_exception.dart';
import 'package:stokwarung/core/sync/outbox_entry.dart';
import 'package:stokwarung/core/sync/outbox_repository.dart';
import 'package:stokwarung/core/sync/sync_provider.dart';
import 'package:stokwarung/features/debts/data/customers_provider.dart';
import 'package:stokwarung/features/debts/domain/customer.dart';
import 'package:stokwarung/features/products/data/products_provider.dart';
import 'package:stokwarung/features/products/domain/product.dart';
import 'package:stokwarung/features/sell/data/cart.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

void main() {
  late FakeServer server;
  late Harness harness;

  /// Yang benar-benar tercatat di server, menurut `clientRef`.
  late Map<String, Json> recorded;

  RecordService service() => harness.container.read(recordServiceProvider);
  SyncNotifier sync() => harness.container.read(syncProvider.notifier);
  Future<List<OutboxEntry>> queue() =>
      harness.container.read(outboxRepositoryProvider).all();
  Future<void> settle() => pumpEventQueue(times: 50);

  Reply record(Request request) {
    final body = request.json;
    final ref = body['clientRef'] as String;
    final isReplay = recorded.containsKey(ref);
    recorded[ref] = body;
    return ok(
      {'id': 'srv-$ref'},
      status: isReplay ? 200 : 201,
      meta: {
        'replayed': isReplay,
        'stock': [
          {'productId': 'p2', 'stockQty': '70.000', 'stockStatus': 'OK'},
        ],
        'customer': null,
      },
    );
  }

  Future<Harness> open({Harness? previous, Json? session}) async {
    harness = Harness(
      server,
      session: session ?? sessionJson(),
      database: previous?.database,
    );
    await harness.start();
    harness.container
      ..listen(productsProvider, (_, _) {})
      ..listen(customersProvider, (_, _) {})
      ..listen(failedProvider, (_, _) {});
    await sync().run();
    await settle();
    return harness;
  }

  setUp(() async {
    recorded = {};
    server = warungServer()..on('POST /transactions/sales', record);
    await open();
  });
  tearDown(() => harness.dispose());

  Product product(String id) =>
      harness.container.read(productsProvider).firstWhere((p) => p.id == id);

  Future<OutboxEntry> sale({String qty = '1', Customer? customer}) async {
    final cart = harness.container.read(cartProvider.notifier);
    await cart.clear();
    final mi = product('p2');
    cart.add(CartLine(product: mi, unit: mi.base, qty: Decimal.parse(qty)));
    return cart.toEntry(customer: customer, paid: customer == null ? null : 0);
  }

  test(
    '10 penjualan tanpa sinyal, aplikasi ditutup, terkirim tepat sekali',
    () async {
      server.isOffline = true;
      final refs = <String>[];
      for (var i = 0; i < 10; i++) {
        final entry = await sale();
        refs.add(entry.id);
        expect((await service().submit(entry)).serverId, isNull);
      }
      await settle();
      expect(product('p2').stock, Decimal.fromInt(70));

      final old = harness;
      await old.dispose(keepsDatabase: true);
      server.isOffline = false;
      await open(previous: old);

      final sent = server.to('POST /transactions/sales').toList();
      expect(sent.map((r) => r.json['clientRef']), refs);
      expect(sent.every((r) => r.json['allowNegative'] == true), isTrue);
      expect(await queue(), isEmpty);
      await sync().run();
      expect(server.to('POST /transactions/sales'), hasLength(10));
    },
  );

  test('jawaban hilang: dikirim ulang dengan isi yang sama', () async {
    server.losesReplies = true;
    final entry = await sale();
    expect((await service().submit(entry)).serverId, isNull);
    expect(recorded, hasLength(1));
    server.losesReplies = false;
    await sync().run();
    expect(recorded, hasLength(1));
    final [first, second] = server.to('POST /transactions/sales').toList();
    expect(second.json, {
      ...first.json,
      'allowNegative': true,
      'allowOverLimit': true,
    });
    expect(await queue(), isEmpty);
  });

  test('stok memakai angka server setelah terkirim', () async {
    await service().submit(await sale(qty: '10'));
    await settle();
    expect(product('p2').stock, Decimal.fromInt(70));
  });

  test('pelanggan baru dikirim sebelum kasbonnya', () async {
    server
      ..isOffline = true
      ..on(
        'POST /customers',
        (r) => ok(
          customerJson(r.json['id'] as String, 'Bu Tini', balance: 0),
          status: 201,
        ),
      );
    final created = customerEntry(name: 'Bu Tini');
    await service().submit(
      await sale(
        customer: Customer(id: created.id, name: 'Bu Tini'),
      ),
      before: created,
    );
    await settle();
    final shown = harness.container
        .read(customersProvider)
        .firstWhere((c) => c.id == created.id);
    expect(shown.balance, 3500);
    expect(shown.debtSince, isNotNull);

    server.isOffline = false;
    await sync().run();
    final posts = server.requests.where((r) => r.method == 'POST');
    expect(posts.map((r) => r.path), ['/customers', '/transactions/sales']);
    expect(posts.last.json['customerId'], created.id);
  });

  test('catatan yang ditolak tidak menahan yang lain', () async {
    server.isOffline = true;
    final bad = await sale();
    await service().submit(bad);
    final good = await sale();
    await service().submit(good);
    server
      ..isOffline = false
      ..on(
        'POST /transactions/sales',
        (r) => r.json['clientRef'] == bad.id
            ? failure(422, 'PRODUCT_ARCHIVED', {'productName': 'Mi'})
            : record(r),
      );
    await sync().run();
    await settle();
    expect(recorded.keys, [good.id]);
    final [failed] = harness.container.read(failedProvider);
    expect((failed.id, failed.errorCode), (bad.id, 'PRODUCT_ARCHIVED'));
    // Yang ditolak tidak lagi mengurangi stok, dan tidak dikirim lagi.
    expect(product('p2').stock, Decimal.fromInt(80));
    await sync().run();
    expect(server.to('POST /transactions/sales'), hasLength(2));
  });

  test('gangguan server pada pelanggan baru hanya menahan kasbonnya', () async {
    server.isOffline = true;
    final created = customerEntry(name: 'Bu Tini');
    await service().submit(
      await sale(
        customer: Customer(id: created.id, name: 'Bu Tini'),
      ),
      before: created,
    );
    final other = await sale();
    await service().submit(other);
    server
      ..isOffline = false
      ..on('POST /customers', (_) => failure(500, 'INTERNAL_ERROR'));
    await sync().run();
    expect(recorded.keys, [other.id]);
    expect(await queue(), hasLength(2));
  });

  test('stok kurang: ditarik dari antrean, lalu "Tetap catat"', () async {
    server.on(
      'POST /transactions/sales',
      (r) => r.json['allowNegative'] == true
          ? record(r)
          : failure(409, 'INSUFFICIENT_STOCK', {'items': <Object>[]}),
    );
    final entry = await sale();
    await expectLater(
      service().submit(entry, draftKey: CartNotifier.draftKey),
      throwsA(isA<ApiException>()),
    );
    expect(await queue(), isEmpty);
    // Keranjangnya kembali, jadi tidak hilang kalau aplikasi ditutup sekarang.
    expect(await harness.database.readValue(CartNotifier.draftKey), isNotNull);
    await service().submit(entry.allowing('allowNegative'));
    expect(recorded.keys, [entry.id]);
  });

  group('Batalkan', () {
    setUp(() {
      server.on(
        'POST /transactions/srv/void',
        (_) => ok({'id': 'srv'}, meta: {'stock': <Object>[]}),
      );
    });

    test('belum terkirim: cukup dihapus dari antrean', () async {
      server.isOffline = true;
      final saved = await service().submit(await sale());
      await service().undo(saved);
      await settle();
      expect(await queue(), isEmpty);
      expect(product('p2').stock, Decimal.fromInt(80));
      server.isOffline = false;
      await sync().run();
      expect(recorded, isEmpty);
    });

    test('sudah terkirim: dibatalkan di server', () async {
      final entry = await sale();
      server.on(
        'POST /transactions/srv-${entry.id}/void',
        (_) => ok({'id': 'srv'}, meta: {'stock': <Object>[]}),
      );
      await service().undo(await service().submit(entry));
      final [request] = server
          .to('POST /transactions/srv-${entry.id}/void')
          .toList();
      expect(request.json, {'reason': 'Salah input'});
    });

    test('jawabannya hilang: dikirim ulang lalu dibatalkan', () async {
      server.losesReplies = true;
      final entry = await sale();
      final saved = await service().submit(entry);
      await service().undo(saved);
      await settle();
      expect((await queue()).single.status, OutboxStatus.cancelling);
      expect(product('p2').stock, Decimal.fromInt(80));

      server
        ..losesReplies = false
        ..on(
          'POST /transactions/srv-${entry.id}/void',
          (_) => ok({'id': 'srv'}, meta: {'stock': <Object>[]}),
        );
      await sync().run();
      expect(
        server.to('POST /transactions/srv-${entry.id}/void'),
        hasLength(1),
      );
      expect(await queue(), isEmpty);
    });
  });

  test('antrean orang lain tetap ada, tetapi tidak dikirim', () async {
    server.isOffline = true;
    await service().submit(await sale());
    final old = harness;
    await old.dispose(keepsDatabase: true);
    server.isOffline = false;
    await open(
      previous: old,
      session: sessionJson(id: 'u2'),
    );
    expect(await queue(), isEmpty);
    expect(recorded, isEmpty);

    final second = harness;
    await second.dispose(keepsDatabase: true);
    await open(previous: second);
    expect(recorded, hasLength(1));
  });

  test('sesi berakhir: antrean tidak dihapus', () async {
    server.isOffline = true;
    await service().submit(await sale());
    server
      ..isOffline = false
      ..on('POST /transactions/sales', (_) => failure(401, 'SESSION_EXPIRED'));
    await sync().run();
    final rows = await harness.database
        .select(harness.database.outboxRows)
        .get();
    expect(rows.single.status, 'pending');
  });

  test('keranjang tersimpan sebagai draf dan bisa dibuka lagi', () async {
    final cabai = product('p1');
    harness.container.read(cartProvider.notifier)
      ..add(
        CartLine(
          product: cabai,
          unit: cabai.base,
          qty: qtyFromNominal(5000, 60000),
          nominal: 5000,
        ),
      )
      ..addOne(product('p2'))
      ..addOne(product('p2'));
    await settle();
    final old = harness;
    await old.dispose(keepsDatabase: true);
    await open(previous: old);
    await harness.container
        .read(cartProvider.notifier)
        .restore(harness.container.read(allProductsProvider));
    final [first, second] = harness.container.read(cartProvider);
    expect((first.subtotal, first.qty.toString()), (5000, '0.083'));
    expect((second.subtotal, second.qty.toString()), (7000, '2'));
  });

  test('nama mirip', () {
    expect(isSimilarName('Bu Tini', 'Ibu Tinni'), isTrue);
    expect(isSimilarName('Bu Tini', 'tini'), isTrue);
    expect(isSimilarName('Bu Tini', 'Bu Tina'), isTrue);
    expect(isSimilarName('Bu Tini', 'Bu Ani'), isFalse);
    expect(isSimilarName('Bu', 'Pak'), isFalse);
  });
}
