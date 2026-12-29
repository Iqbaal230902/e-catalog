import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/app.dart';
import 'package:stokwarung/core/router/app_router.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/strings.dart';
import 'package:stokwarung/features/auth/data/session.dart';

final _routes = [
  Routes.welcome,
  Routes.login,
  Routes.register,
  Routes.changePin,
  Routes.home,
  Routes.products,
  Routes.history,
  Routes.more,
  Routes.product('cabai'),
  Routes.product('telur'),
  Routes.newProduct,
  Routes.editProduct('telur'),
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
  setUpAll(() async {
    final font = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await font.load();
  });

  Future<ProviderContainer> open(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const StokWarungApp(),
      ),
    );
    container.read(routerProvider).go(route);
    await tester.pumpAndSettle();
    return container;
  }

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
    final container = await open(tester, Routes.home);
    container.read(roleProvider.notifier).toggle();
    for (final route in _routes) {
      container.read(routerProvider).go(route);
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
