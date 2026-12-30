import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/router/app_nav_bar.dart';
import 'package:stokwarung/core/strings.dart';
import 'package:stokwarung/features/auth/domain/credentials.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

void main() {
  setUpAll(loadAppFont);

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextFormField),
  );

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder save() => find.widgetWithText(FilledButton, S.save);

  test('nomor HP dan PIN diperiksa seperti di server', () {
    expect(normalizePhone('0812-3456-7890'), '+6281234567890');
    expect(normalizePhone('+62 812 3456 7890'), '+6281234567890');
    expect(normalizePhone('0212345678'), isNull);
    expect(normalizePhone('81234567890'), isNull);
    for (final pin in ['111111', '123456', '654321', '789012', '210987']) {
      expect(isWeakPin(pin, '+6281234511223'), isTrue, reason: pin);
    }
    expect(isWeakPin('739154', '+6281234739154'), isTrue);
    expect(isWeakPin('482913', '+6281234511223'), isFalse);
    expect(guessTimezone(const Duration(hours: 8)), 'WITA');
  });

  testWidgets('daftar: validasi, lalu masuk ke Beranda', (tester) async {
    final server = warungServer()
      ..on('POST /auth/register', (_) => ok(sessionJson(), status: 201));
    final harness = await openApp(tester, server);
    await tapText(tester, S.registerWarung);
    await tapText(tester, S.next);
    expect(find.text(S.errWarungName), findsOneWidget);
    await tester.enterText(field(S.warungName), 'Warung Bu Sri');
    await tester.enterText(field(S.ownerName), 'Sri');
    await tapText(tester, S.next);

    await tester.enterText(field(S.phone), '0812-3456-7890');
    await tester.enterText(field(S.createPin), '123456');
    await tester.enterText(field(S.repeatPin), '123457');
    await tapText(tester, S.finishRegister);
    expect(find.text(S.errPinWeak), findsOneWidget);
    expect(find.text(S.errPinRepeat), findsOneWidget);
    expect(server.to('POST /auth/register'), isEmpty);

    await tester.enterText(field(S.createPin), '482913');
    await tester.enterText(field(S.repeatPin), '482913');
    await tapText(tester, S.finishRegister);
    expect(server.to('POST /auth/register').single.json, {
      'warungName': 'Warung Bu Sri',
      'name': 'Sri',
      'phone': '+6281234567890',
      'pin': '482913',
      'timezone': isIn(timezones.values),
    });
    expect(find.text(S.salesToday), findsOneWidget);
    expect(harness.storage.value, isNot(contains('482913')));
  });

  testWidgets('masuk: PIN salah dan akun terkunci dijelaskan', (tester) async {
    final server = warungServer()
      ..on('POST /auth/login', (_) => failure(401, 'INVALID_CREDENTIALS'));
    await openApp(tester, server);
    await tapText(tester, S.login);
    await tester.enterText(field(S.phone), '081234567890');
    await tester.enterText(field(S.pin), '482913');
    await tester.tap(find.widgetWithText(FilledButton, S.login));
    await tester.pumpAndSettle();
    expect(find.text(S.wrongCredentials), findsOneWidget);
    // Pesan yang disisipkan tidak boleh mengosongkan isian.
    expect(find.text('081234567890'), findsOneWidget);
    expect(find.text('482913'), findsOneWidget);

    server.on(
      'POST /auth/login',
      (_) => failure(423, 'ACCOUNT_LOCKED', {'retryAfterSeconds': 840}),
    );
    await tester.tap(find.widgetWithText(FilledButton, S.login));
    await tester.pumpAndSettle();
    expect(find.text(S.lockedFor(14)), findsOneWidget);
  });

  testWidgets('sesi diakhiri server: kembali ke layar masuk dengan alasan', (
    tester,
  ) async {
    final server = warungServer()
      ..on('GET /me', (_) => failure(403, 'ACCOUNT_INACTIVE'));
    await openApp(tester, server, session: sessionJson());
    expect(find.text(S.accountInactive), findsOneWidget);
    expect(find.text(S.phone), findsOneWidget);
  });

  testWidgets('PIN sementara wajib diganti dulu', (tester) async {
    final server = warungServer(role: 'STAFF')
      ..on('POST /me/pin', (_) => (status: 204, body: null, headers: {}));
    final session = {
      'accessToken': 'akses-1',
      'refreshToken': 'segar-1',
      ...accountJson(role: 'STAFF', mustChangePin: true),
    };
    await openApp(tester, server, session: session, route: Routes.products);
    expect(find.text(S.mustChangePin), findsOneWidget);
    expect(server.to('GET /products'), isEmpty);
    await tester.enterText(field(S.currentPin), '482913');
    await tester.enterText(field(S.newPin), '739154');
    await tester.enterText(field(S.repeatPin), '739154');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(find.text(S.mySalesToday), findsOneWidget);
  });

  testWidgets('versi lama diarahkan ke layar perbarui', (tester) async {
    final server = FakeServer();
    for (final route in ['GET /me', 'GET /categories', 'GET /products']) {
      server.on(route, (_) => failure(426, 'APP_OUTDATED'));
    }
    await openApp(tester, server, session: sessionJson());
    expect(find.text(S.updateMessage), findsOneWidget);
  });

  testWidgets('daftar barang: cari, saring, dan tanpa sinyal', (tester) async {
    final server = warungServer();
    final harness = await openApp(
      tester,
      server,
      session: sessionJson(),
      route: Routes.products,
    );
    expect(find.text('Cabai Rawit'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'SAWI');
    await tester.pumpAndSettle();
    expect(find.text('Cabai Rawit'), findsNothing);
    expect(find.text('Sawi Hijau'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tapText(tester, 'Bumbu Dapur');
    expect(find.text('Cabai Rawit'), findsOneWidget);
    expect(find.text('Sawi Hijau'), findsNothing);

    await tester.enterText(find.byType(TextField), 'cabai');
    await tester.pumpAndSettle();
    server.isOffline = true;
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text(S.offlineBar), findsOneWidget);
    // Kata kunci tetap terlihat selama daftarnya masih disaring.
    expect(find.widgetWithText(TextField, 'cabai'), findsOneWidget);
    expect(find.text('Cabai Rawit'), findsOneWidget);
    expect(harness.vault.current, isNotNull);
  });

  testWidgets('pertama kali tanpa sinyal: pesan dan coba lagi', (tester) async {
    final server = warungServer()..isOffline = true;
    await openApp(
      tester,
      server,
      session: sessionJson(),
      route: Routes.products,
    );
    expect(find.text(S.needsSignal), findsOneWidget);
    server.isOffline = false;
    await tapText(tester, S.retry);
    expect(find.text('Cabai Rawit'), findsOneWidget);
  });

  testWidgets('barang baru: validasi, kirim, lalu tampil di daftar', (
    tester,
  ) async {
    final server = warungServer()
      ..on(
        'POST /products',
        (_) => ok(productJson('p9', 'Bayam'), status: 201),
      );
    await openApp(
      tester,
      server,
      session: sessionJson(),
      route: Routes.products,
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(field(S.stockNow), '2,5');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(find.text(S.errProductName), findsOneWidget);
    expect(find.text(S.errPrice), findsOneWidget);
    expect(find.text(S.errCost), findsOneWidget);

    await tester.enterText(field(S.productName), ' Bayam ');
    await tester.enterText(field(S.pricePer('kg')), '60000');
    await tester.enterText(field(S.totalCost), '112500');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(server.to('POST /products').single.json, {
      'name': 'Bayam',
      'kind': 'FRESH',
      'categoryId': null,
      'freshDays': 3,
      'minStock': '0',
      'baseUnit': {'name': 'kg', 'sellPrice': 60000, 'barcode': null},
      'units': <Object>[],
      'opening': {'qty': '2.5', 'totalCost': 112500},
    });
    expect(find.text('Bayam'), findsOneWidget);
  });

  testWidgets('barang sudah ada tapi diarsipkan: aktifkan lagi', (
    tester,
  ) async {
    final server = warungServer()
      ..on(
        'POST /products',
        (_) => failure(409, 'DUPLICATE_PRODUCT', {
          'productId': 'p1',
          'productName': 'Cabai Rawit',
          'archived': true,
        }),
      )
      ..on(
        'POST /products/p1/restore',
        (_) => ok(productJson('p1', 'Cabai Rawit')),
      );
    await openApp(
      tester,
      server,
      session: sessionJson(),
      route: Routes.newProduct,
    );
    await tester.enterText(field(S.productName), 'Cabai Rawit');
    await tester.enterText(field(S.pricePer('kg')), '60000');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(find.text(S.productTaken), findsNWidgets(2));
    await tapText(tester, S.restore);
    expect(server.to('POST /products/p1/restore'), hasLength(1));
    expect(find.text(S.currentStock), findsOneWidget);
  });

  testWidgets('ubah barang tanpa perubahan tidak mengirim apa pun', (
    tester,
  ) async {
    final server = warungServer();
    await openApp(tester, server, session: sessionJson());
    final before = server.requests.length;
    final harness = find.byType(AppNavBar);
    expect(harness, findsOneWidget);
    await tester.tap(find.text(S.navProducts));
    await tester.pumpAndSettle();
    await tapText(tester, 'Cabai Rawit');
    await tester.tap(find.byType(PopupMenuButton<void>));
    await tester.pumpAndSettle();
    await tapText(tester, S.edit);
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(
      server.requests.skip(before).where((r) => r.method != 'GET'),
      isEmpty,
    );
  });

  testWidgets('peringatan di bawah modal tidak mengosongkan isian', (
    tester,
  ) async {
    await openApp(
      tester,
      warungServer(),
      session: sessionJson(),
      route: Routes.editProduct('p1'),
    );
    await tapText(tester, S.moreSettings);
    await tester.enterText(field(S.lowStockLimit), '7,5');
    await tester.enterText(field(S.productName), 'Cabai Merah');
    await tester.enterText(field(S.pricePer('kg')), '40000');
    await tester.pumpAndSettle();
    expect(find.text(S.belowCost('Rp45.000')), findsOneWidget);
    expect(find.text('Cabai Merah'), findsOneWidget);
    expect(find.text('40.000'), findsOneWidget);
    expect(find.text('7,5'), findsOneWidget);
  });

  testWidgets('penjaga: tanpa tombol tambah, ubah, modal, dan riwayat stok', (
    tester,
  ) async {
    final server = warungServer(role: 'STAFF');
    await openApp(
      tester,
      server,
      session: sessionJson(role: 'STAFF'),
      route: Routes.products,
    );
    expect(find.byType(FloatingActionButton), findsNothing);
    await tapText(tester, 'Cabai Rawit');
    expect(find.text(S.averageCost), findsNothing);
    expect(find.text(S.stockHistory), findsNothing);
    expect(find.byType(PopupMenuButton<void>), findsNothing);
    expect(server.to('GET /products/p1/movements'), isEmpty);
  });
}
