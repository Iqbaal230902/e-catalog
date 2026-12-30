import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/strings.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

void main() {
  setUpAll(loadAppFont);

  late FakeServer server;

  Reply created(Request request) => ok(
    {'id': 'srv-1'},
    status: 201,
    meta: {'replayed': false, 'stock': <Object>[], 'customer': null},
  );

  setUp(() => server = warungServer());

  Future<Harness> open(WidgetTester tester, String route, {String? role}) =>
      openApp(
        tester,
        server,
        session: sessionJson(role: role ?? 'OWNER'),
        route: route,
      );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(EditableText),
  );

  Finder primary(String label) => find.widgetWithText(FilledButton, label);

  Future<void> addCabai(WidgetTester tester) async {
    await tap(tester, find.text('Cabai Rawit'));
    await tap(tester, find.widgetWithText(ActionChip, '5.000'));
    expect(find.text('= 0,083 kg'), findsOneWidget);
    await tap(tester, primary(S.add));
  }

  testWidgets('jual cabai lima ribu, lalu Batalkan', (tester) async {
    server
      ..on('POST /transactions/sales', created)
      ..on('POST /transactions/srv-1/void', (_) => ok({'id': 'srv-1'}));
    await open(tester, Routes.sell);
    await addCabai(tester);
    await tap(tester, primary(S.save));
    final body = server.to('POST /transactions/sales').single.json;
    expect(body['items'], [
      {
        'productId': 'p1',
        'productUnitId': 'p1-dasar',
        'priceMode': 'NOMINAL',
        'nominal': 5000,
        'unitPrice': 60000,
      },
    ]);
    expect(body, isNot(contains('paidAmount')));
    expect(find.text(S.cartEmpty), findsOneWidget);
    expect(find.text('Tersimpan Rp5.000'), findsOneWidget);
    await tap(tester, find.text(S.undo));
    expect(server.to('POST /transactions/srv-1/void'), hasLength(1));
    expect(find.text(S.voided), findsOneWidget);
  });

  testWidgets('kasbon ke Bu Ani dengan bayar sebagian', (tester) async {
    server.on('POST /transactions/sales', created);
    await open(tester, Routes.sell);
    await addCabai(tester);
    await tap(tester, find.widgetWithText(OutlinedButton, S.debtsTitle));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Bu Ani'));
    await tester.enterText(field(S.paidNow), '1000');
    await tester.pumpAndSettle();
    expect(find.text('Rp139.000'), findsOneWidget);
    await tap(tester, find.text(S.saveDebt));
    final body = server.to('POST /transactions/sales').single.json;
    expect((body['customerId'], body['paidAmount']), ('c1', 1000));
    expect(find.text('Tersimpan. Kasbon Rp4.000 · Bu Ani'), findsOneWidget);
  });

  testWidgets('stok kurang: "Tetap catat" memakai ref yang sama', (
    tester,
  ) async {
    server.on(
      'POST /transactions/sales',
      (r) => r.json['allowNegative'] == true
          ? created(r)
          : failure(409, 'INSUFFICIENT_STOCK', {
              'items': [
                {
                  'productName': 'Cabai Rawit',
                  'available': '0.050',
                  'requested': '0.083',
                  'baseUnit': 'kg',
                },
              ],
            }),
    );
    await open(tester, Routes.sell);
    await addCabai(tester);
    // Tombolnya berputar selama pertanyaan terbuka, jadi tidak pernah "settle".
    await tester.tap(primary(S.save));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Cabai Rawit: tercatat 0,05 kg, dicatat 0,083 kg'),
      findsOneWidget,
    );
    await tester.tap(primary(S.recordAnyway));
    await tester.pumpAndSettle();
    final refs = server
        .to('POST /transactions/sales')
        .map((r) => r.json['clientRef'])
        .toList();
    expect(refs, hasLength(2));
    expect(refs.toSet(), hasLength(1));
    expect(find.text(S.cartEmpty), findsOneWidget);
  });

  testWidgets('tanpa sinyal: tersimpan di HP, tampil di Beranda', (
    tester,
  ) async {
    await open(tester, Routes.home);
    server.isOffline = true;
    await tap(tester, find.text(S.navRecord));
    await tap(tester, find.text(S.recordSell).last);
    await addCabai(tester);
    await tap(tester, primary(S.save));
    expect(find.text('Tersimpan Rp5.000 · di HP'), findsOneWidget);
    // Kartu barang langsung menunjukkan stok yang berkurang.
    expect(find.text('3,167 kg'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text(S.pendingRecords(1)), findsOneWidget);
  });

  testWidgets('penjaga tanpa izin tidak melihat Kasbon dan Barang Masuk', (
    tester,
  ) async {
    final account = sessionJson(role: 'STAFF');
    (account['warung'] as Map)['staffCanGiveCredit'] = false;
    server.on(
      'GET /me',
      (_) => ok({'user': account['user'], 'warung': account['warung']}),
    );
    await openApp(tester, server, session: account, route: Routes.home);
    await tap(tester, find.text(S.navRecord));
    expect(find.text(S.recordPurchase), findsNothing);
    await tap(tester, find.text(S.recordSell).last);
    expect(find.text(S.save), findsOneWidget);
    expect(find.text(S.debtsTitle), findsNothing);
  });

  testWidgets('barang masuk: modal naik menawarkan harga baru', (tester) async {
    server.on('POST /transactions/purchases', created);
    await open(tester, Routes.product('p1'));
    await tap(tester, find.text(S.recordPurchase));
    await tap(tester, primary(S.save));
    expect(find.text(S.errQty), findsOneWidget);
    await tester.enterText(field(S.quantity), '5');
    await tester.enterText(field(S.totalBuyPrice), '300000');
    await tester.pumpAndSettle();
    expect(
      find.text('= Rp60.000/kg, modal sebelumnya Rp45.000'),
      findsOneWidget,
    );
    await tap(tester, primary(S.save));
    expect(server.to('POST /transactions/purchases').single.json['items'], [
      {
        'productId': 'p1',
        'productUnitId': 'p1-dasar',
        'qty': '5',
        'subtotal': 300000,
      },
    ]);
    await tap(tester, primary(S.updatePrices));
    expect(find.text(S.pricesTitle), findsOneWidget);
    expect(find.text('Cabai Rawit'), findsOneWidget);
    expect(find.text('Sawi Hijau'), findsNothing);
  });

  testWidgets('buang dari Segera Jual sudah terisi', (tester) async {
    server.on('POST /transactions/wastes', created);
    await open(tester, Routes.expiring);
    await tap(tester, find.text(S.discard).first);
    await tap(tester, primary(S.save));
    expect(server.to('POST /transactions/wastes').single.json['items'], [
      {
        'productId': 'p1',
        'productUnitId': 'p1-dasar',
        'qty': '4',
        'reason': 'ROTTEN',
      },
    ]);
  });

  testWidgets('bayar lebih: lunasi pas', (tester) async {
    server.on('POST /customers/c1/payments', created);
    await open(tester, Routes.home);
    await tap(tester, find.text(S.navRecord));
    await tap(tester, find.text(S.recordDebtPayment));
    await tap(tester, find.text('Bu Ani'));
    await tester.enterText(field(S.payAmount), '150000');
    await tester.pumpAndSettle();
    await tap(tester, primary(S.save));
    await tap(tester, find.text(S.settleExactly('Rp135.000')));
    final body = server.to('POST /customers/c1/payments').single.json;
    expect(body['amount'], 135000);
    expect(body, isNot(contains('allowOverpay')));
  });

  testWidgets('harga hari ini mengirim yang berubah saja', (tester) async {
    server.on('PATCH /prices', (_) => ok({'updated': 1}));
    await open(tester, Routes.prices);
    await tap(tester, find.byTooltip(S.increase).first);
    await tap(tester, primary(S.saveChanges(1)));
    expect(server.to('PATCH /prices').single.json, {
      'items': [
        {'productUnitId': 'p1-dasar', 'sellPrice': 61000},
      ],
    });
  });

  testWidgets('belanja selesai membawa yang dicentang', (tester) async {
    await open(tester, Routes.restock);
    await tap(tester, find.byType(Checkbox).first);
    await tap(tester, find.byTooltip(S.increase).last);
    await tap(tester, primary(S.shoppingDone));
    expect(find.text('Sawi Hijau'), findsNothing);
    expect(find.text('Cabai Rawit'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('opname: hitung, periksa, selesai', (tester) async {
    server
      ..on('GET /opnames', (_) => ok(<Object>[], meta: {'nextCursor': null}))
      ..on(
        'POST /opnames',
        (_) => ok({
          'id': 'o1',
          'status': 'DRAFT',
          'createdAt': '2026-12-28T13:00:00.000Z',
          'diffCount': 0,
          'diffValue': 0,
          'items': <Object>[],
        }, status: 201),
      )
      ..on(
        'PUT /opnames/o1/items/p1',
        (r) => ok(
          opnameItemJson(
            'p1',
            'Cabai Rawit',
            '3.250',
            r.json['countedQty'] as String,
          ),
        ),
      )
      ..on(
        'POST /opnames/o1/complete',
        (_) => ok({'id': 'o1'}, meta: {'stock': <Object>[]}),
      );
    await open(tester, Routes.opname);
    await tap(tester, primary(S.startOpname));
    expect(find.text(S.countFirst), findsOneWidget);
    expect(find.textContaining('3,25'), findsNothing);
    await tester.enterText(field(S.countedQty('kg')), '2,75');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Tercatat 3,25 · kurang 0,5 kg'), findsOneWidget);
    await tap(tester, primary(S.review));
    await tap(tester, primary(S.finish));
    await tap(tester, find.widgetWithText(TextButton, S.finish));
    expect(server.to('POST /opnames/o1/complete'), hasLength(1));
    expect(find.text(S.startOpname), findsOneWidget);
  });

  testWidgets('keluar saat antrean belum kosong diperingatkan', (tester) async {
    server.on('POST /transactions/sales', created);
    await open(tester, Routes.home);
    server.isOffline = true;
    await tap(tester, find.text(S.navRecord));
    await tap(tester, find.text(S.recordSell).last);
    await addCabai(tester);
    await tap(tester, primary(S.save));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // Menunggu pesan Tersimpan hilang; ia menutupi tombol Keluar.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tap(tester, find.text(S.navMore));
    await tap(tester, find.text(S.logout));
    expect(find.text(S.unsentOnLogout(1)), findsOneWidget);
    await tap(tester, find.text(S.sendNow));
    expect(find.text(S.outboxTitle), findsOneWidget);
    server.isOffline = false;
    await tap(tester, primary(S.sendNow));
    expect(find.text(S.outboxEmpty), findsOneWidget);
    expect(server.to('POST /transactions/sales'), hasLength(1));
  });
}
