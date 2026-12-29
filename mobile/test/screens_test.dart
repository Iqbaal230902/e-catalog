import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/core/router/app_router.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/strings.dart';

import 'support/harness.dart';

const _public = {Routes.welcome, Routes.login, Routes.register};

final _routes = [
  Routes.welcome,
  Routes.login,
  Routes.register,
  Routes.changePin,
  Routes.home,
  Routes.products,
  Routes.history,
  Routes.more,
  Routes.product('p1'),
  Routes.product('p2'),
  Routes.newProduct,
  Routes.editProduct('p2'),
  Routes.scan,
  Routes.prices,
  Routes.sell,
  Routes.purchase,
  Routes.waste,
  Routes.wasteFor('bayam'),
  Routes.record('r2'),
  Routes.record('r7'),
  Routes.debts,
  Routes.customer('joko'),
  Routes.customer('budi'),
  Routes.payDebt('ani'),
  Routes.restock,
  Routes.expiring,
  Routes.opname,
  Routes.reports,
  Routes.outbox,
  Routes.settings,
  Routes.staff,
  Routes.categories,
  Routes.suppliers,
];

void main() {
  setUpAll(loadAppFont);

  Future<Harness> open(
    WidgetTester tester,
    String route, {
    String role = 'OWNER',
  }) => openApp(
    tester,
    warungServer(role: role),
    session: _public.contains(route) ? null : sessionJson(role: role),
    route: route,
  );

  Future<void> scrollToEnd(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -400),
        warnIfMissed: false,
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  // Overflow dilaporkan Flutter sebagai error, jadi tes ini gagal kalau ada.
  for (final route in _routes) {
    testWidgets('$route muat di 360 dp dengan font 130%', (tester) async {
      await open(tester, route);
      await scrollToEnd(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('penjaga tidak melihat modal atau laba di layar mana pun', (
    tester,
  ) async {
    final app = await open(tester, Routes.home, role: 'STAFF');
    for (final route in _routes) {
      app.container.read(routerProvider).go(route);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp('modal|laba', caseSensitive: false)),
        findsNothing,
        reason: route,
      );
    }
  });

  testWidgets('jual cabai lima ribu lalu dikasbon ke Bu Ani', (tester) async {
    await open(tester, Routes.sell);
    await tester.tap(find.text('Cabai Rawit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, '5.000'));
    await tester.pumpAndSettle();
    expect(find.text('= 0,083 kg'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(FilledButton, S.add));
    await tester.tap(find.widgetWithText(FilledButton, S.add));
    await tester.pumpAndSettle();
    expect(find.text('Rp5.000'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, S.debtsTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bu Ani'));
    await tester.pumpAndSettle();
    expect(find.text('Rp140.000'), findsOneWidget);
    await tester.ensureVisible(find.text(S.saveDebt));
    await tester.tap(find.text(S.saveDebt));
    await tester.pumpAndSettle();
    expect(find.text('Tersimpan. Kasbon Rp5.000 · Bu Ani'), findsOneWidget);
    expect(find.text(S.cartEmpty), findsOneWidget);
  });
}
