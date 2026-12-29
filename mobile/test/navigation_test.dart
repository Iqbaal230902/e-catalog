import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/core/dummy/dummy_data.dart';
import 'package:stokwarung/core/strings.dart';

import 'support/harness.dart';

void main() {
  setUpAll(loadAppFont);

  Future<void> pumpApp(WidgetTester tester) =>
      openApp(tester, warungServer(), session: sessionJson());

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));
  Finder nav(String text) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(text),
  );

  testWidgets('empat tab membuka layarnya', (tester) async {
    await pumpApp(tester);
    expect(title(dummyWarungName), findsOneWidget);

    for (final (tab, heading) in [
      (S.navProducts, S.navProducts),
      (S.navHistory, S.navHistory),
      (S.navMore, S.navMore),
      (S.navHome, dummyWarungName),
    ]) {
      await tester.tap(nav(tab));
      await tester.pumpAndSettle();
      expect(title(heading), findsOneWidget);
    }
  });

  testWidgets('judul layar memakai font aplikasi', (tester) async {
    await pumpApp(tester);
    final text = tester.widget<RichText>(
      find.descendant(
        of: title(dummyWarungName),
        matching: find.byType(RichText),
      ),
    );
    expect(text.text.style?.fontFamily, 'PlusJakartaSans');
  });

  testWidgets('label navigasi tidak terpotong', (tester) async {
    await pumpApp(tester);
    for (final label in [
      S.navHome,
      S.navProducts,
      S.navRecord,
      S.navHistory,
      S.navMore,
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: nav(label), matching: find.byType(RichText)),
      );
      final lines = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: label.length),
      );
      expect(lines.map((box) => box.top).toSet(), hasLength(1), reason: label);
    }
  });

  for (final (item, screen) in [
    (S.recordSell, S.recordSell),
    (S.recordPurchase, S.recordPurchase),
    (S.recordWaste, S.recordWaste),
    (S.recordDebtPayment, S.debtsTitle),
  ]) {
    testWidgets('Catat → $item, lalu kembali ke tab semula', (tester) async {
      await pumpApp(tester);
      await tester.tap(nav(S.navProducts));
      await tester.pumpAndSettle();
      await tester.tap(nav(S.navRecord));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
      expect(title(screen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(title(S.navProducts), findsOneWidget);
    });
  }
}
